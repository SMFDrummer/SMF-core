# Blockbench bridge: push a PNG into the running Blockbench (so it can be edited by hand) and
# pull it back out again.
#
# The DSH connector for Blockbench (stdio + `cmd`) never registers its tools, but the MCP server
# behind it is a plain streamable-HTTP endpoint on 127.0.0.1:3000, so we speak JSON-RPC to it
# directly. Blockbench 5.2.2 + plugin 1.10.1 expose `risky_eval`, which runs arbitrary JS in the
# editor: that is the only tool that can touch pixels.
#
# Round trip:
#   Send-PngToBlockbench  : decode with GDI+ -> raw RGBA -> base64 -> putImageData in a new Texture
#   Receive-BbTexture     : canvas.toDataURL() -> strip header -> bytes -> file
#
# Note: textures created here are NOT part of an undo entry (risky_eval does not open one).

param(
    [string] $Uri = 'http://127.0.0.1:3000/bb-mcp',
    [string] $Action = 'status',      # status | send | pull
    [string] $Path,                   # send: local PNG to push; pull: local PNG to write
    [string] $Name                    # texture name inside Blockbench (defaults to the file stem)
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$script:BbUri = $Uri
$script:BbSession = $null
$script:RequestId = 0

function Connect-Bb {
    $script:RequestId++
    $payload = @{
        jsonrpc = '2.0'; id = $script:RequestId; method = 'initialize'
        params  = @{ protocolVersion = '2025-03-26'; capabilities = @{}
                     clientInfo = @{ name = 'dsh-bridge'; version = '1' } }
    } | ConvertTo-Json -Depth 12 -Compress
    $response = Invoke-WebRequest -Uri $script:BbUri -Method Post -Body $payload -ContentType 'application/json' `
        -Headers @{ Accept = 'application/json, text/event-stream' } -TimeoutSec 20 -UseBasicParsing
    $script:BbSession = $response.Headers['Mcp-Session-Id']
    if (-not $script:BbSession) { throw 'Blockbench did not hand out an Mcp-Session-Id' }
    $body = $response.Content
    if ($body -match '^\s*event:') {
        $body = (($body -split "`n") | Where-Object { $_ -like 'data:*' } | ForEach-Object { $_.Substring(5) }) -join ''
    }
    return ($body | ConvertFrom-Json)
}

function Invoke-BbTool {
    param([string] $Tool, [hashtable] $Arguments = @{})
    if (-not $script:BbSession) { Connect-Bb | Out-Null }
    $script:RequestId++
    $payload = @{
        jsonrpc = '2.0'; id = $script:RequestId; method = 'tools/call'
        params  = @{ name = $Tool; arguments = $Arguments }
    } | ConvertTo-Json -Depth 20 -Compress
    $response = Invoke-WebRequest -Uri $script:BbUri -Method Post -Body $payload -ContentType 'application/json' `
        -Headers @{ Accept = 'application/json, text/event-stream'; 'Mcp-Session-Id' = $script:BbSession } `
        -TimeoutSec 60 -UseBasicParsing
    $body = $response.Content
    if ($body -match '^\s*event:') {
        $body = (($body -split "`n") | Where-Object { $_ -like 'data:*' } | ForEach-Object { $_.Substring(5) }) -join ''
    }
    $json = $body | ConvertFrom-Json
    if ($json.error) { throw "Blockbench MCP error: $($json.error.message)" }
    $text = ($json.result.content | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text }) -join "`n"
    if ($json.result.isError) { throw "Blockbench tool '$Tool' failed: $text" }
    return $text
}

function Invoke-BbEval {
    param([string] $Code)
    $text = Invoke-BbTool -Tool 'risky_eval' -Arguments @{ code = $Code }
    return $text
}

function Get-PngRgbaHex {
    # GDI+ keeps the file locked until the bitmap is disposed, so read everything up front.
    #
    # Hex, not base64: the MCP server rejects any code containing "//", and base64's alphabet
    # includes '/', so a payload could randomly contain a double slash and get refused.
    param([string] $File)
    $bitmap = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $File).Path)
    try {
        $width = $bitmap.Width; $height = $bitmap.Height
        $bytes = New-Object byte[] ($width * $height * 4)
        $index = 0
        for ($y = 0; $y -lt $height; $y++) {
            for ($x = 0; $x -lt $width; $x++) {
                $pixel = $bitmap.GetPixel($x, $y)
                $bytes[$index++] = $pixel.R
                $bytes[$index++] = $pixel.G
                $bytes[$index++] = $pixel.B
                $bytes[$index++] = $pixel.A
            }
        }
    }
    finally { $bitmap.Dispose() }
    $hex = New-Object System.Text.StringBuilder ($bytes.Length * 2)
    foreach ($byte in $bytes) { [void] $hex.Append($byte.ToString('x2')) }
    return @{ Width = $width; Height = $height; Data = $hex.ToString() }
}

function Send-PngToBlockbench {
    param([string] $File, [string] $TextureName)
    $rgba = Get-PngRgbaHex -File $File
    $code = @"
(() => {
  const name = '$TextureName';
  const stale = Texture.all.filter(t => t.name === name || t.name === name + '.png');
  stale.forEach(t => t.remove(false));
  const w = $($rgba.Width), h = $($rgba.Height);
  const tex = new Texture({ name: name, width: w, height: h }).add(false);
  const ctx = tex.canvas.getContext('2d', { willReadFrequently: true });
  const hex = '$($rgba.Data)';
  const img = ctx.createImageData(w, h);
  for (let i = 0; i < w * h * 4; i++) { img.data[i] = parseInt(hex.substr(i * 2, 2), 16); }
  ctx.putImageData(img, 0, 0);
  const url = tex.canvas.toDataURL('image/png');
  tex.source = url;
  if (tex.img) { tex.img.src = url; }
  return { name: tex.name, w: tex.width, h: tex.height, total: Texture.all.length };
})()
"@
    return (Invoke-BbEval -Code $code) | ConvertFrom-Json
}

function Receive-BbTexture {
    param([string] $TextureName, [string] $OutFile)
    $code = @"
(() => {
  const tex = Texture.all.find(t => t.name === '$TextureName');
  if (!tex) { return { found: false, names: Texture.all.map(t => t.name) }; }
  return { found: true, w: tex.width, h: tex.height, url: tex.canvas.toDataURL('image/png') };
})()
"@
    $result = (Invoke-BbEval -Code $code) | ConvertFrom-Json
    if (-not $result.found) { throw "Blockbench has no texture named '$TextureName' (it has: $($result.names -join ', '))" }
    $base64 = $result.url.Substring($result.url.IndexOf(',') + 1)
    $bytes = [Convert]::FromBase64String($base64)
    # Write beside the target and move, so a texture that is currently open in the game is replaced
    # atomically instead of being truncated in place.
    $scratch = Join-Path $env:TEMP ('bb-pull-' + [guid]::NewGuid().ToString('N') + '.png')
    [System.IO.File]::WriteAllBytes($scratch, $bytes)
    if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
    Move-Item -LiteralPath $scratch -Destination $OutFile
    return [pscustomobject]@{
        Width = $result.w; Height = $result.h; Bytes = $bytes.Length
        Md5   = (Get-FileHash -LiteralPath $OutFile -Algorithm MD5).Hash
    }
}

switch ($Action) {
    'status' {
        $info = (Invoke-BbEval -Code "(() => ({ version: Blockbench.version, project: Project ? Project.name : null, textures: Texture.all.map(t => t.name + ' ' + t.width + 'x' + t.height) }))()") | ConvertFrom-Json
        "Blockbench $($info.version)  project: $(if ($info.project) { $info.project } else { '(none open)' })"
        if ($info.textures.Count -eq 0) { '  textures: (none)' }
        else { $info.textures | ForEach-Object { '  texture : ' + $_ } }
    }
    'send' {
        if (-not $Path) { throw '-Path is required for -Action send' }
        $textureName = if ($Name) { $Name } else { [System.IO.Path]::GetFileNameWithoutExtension($Path) }
        $result = Send-PngToBlockbench -File $Path -TextureName $textureName
        "pushed '$($result.name)' ($($result.w)x$($result.h)) into Blockbench; project now holds $($result.total) texture(s)"
    }
    'pull' {
        if (-not $Path) { throw '-Path is required for -Action pull' }
        $textureName = if ($Name) { $Name } else { [System.IO.Path]::GetFileNameWithoutExtension($Path) }
        $info = Receive-BbTexture -TextureName $textureName -OutFile $Path
        "pulled '$textureName' -> $Path  $($info.Width)x$($info.Height)  $($info.Bytes) B  $($info.Md5)"
    }
    default { throw "unknown -Action '$Action' (use status | send | pull)" }
}
