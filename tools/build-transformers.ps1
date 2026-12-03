# Rebuilds MI's eight transformers on GregTech's transformer face layout.
#
# MI paints four side faces + one top face and hides the whole per-face overlay on the IO face, so a
# transformer reads as "casing, one panel, one socket". GregTech paints all six faces: an energy ring
# on every face, one of them is the input socket, the rest are output sockets, and a small tinted core
# sits in the middle of each ring. This script ports that: side/top/bottom all get the GT output ring,
# the IO face gets the GT input ring whose core is baked in the machine's voltage colour.
#
# Two things have to happen for that to work:
#   1. the four voltage casing models (mv/hv/ev/superconductor) still point at the machine hull blocks
#      with modern_industrialization:use_block_model, and those hulls now carry a facing property plus
#      an animated red ring on their north face. A casing model must be a flat cube, so all five are
#      written here from the hull textures (lv was already flattened while porting the assembler).
#   2. MI has no tint layer, so the tinted core from GT's template is multiplied in by the script.
param([string]$Name = '', [switch]$WhatIf)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path $PSScriptRoot -Parent
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets   = Join-Path $PackRoot 'assets/modern_industrialization'
$TexRoot    = Join-Path $MiAssets 'textures/block'
$GtOverlay  = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block/overlay/machine'
$BackupRoot = Join-Path $env:TEMP 'transformers-before/pack'
$Utf8       = New-Object System.Text.UTF8Encoding($false)

$script:errors  = @()
$script:written = 0

function Add-Error { param([string]$Message) $script:errors += $Message }
function Hex-ToColour {
    param([int]$Hex)
    $r = ($Hex -shr 16) -band 0xFF
    $g = ($Hex -shr 8) -band 0xFF
    $b = $Hex -band 0xFF
    return @($r, $g, $b)
}

function Assert-Source {
    param([string]$Path, [string]$Md5, [int]$Size = 0)
    if (-not (Test-Path -LiteralPath $Path)) { Add-Error "missing GT source: $Path"; return $false }
    $got = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($got -ne $Md5) { Add-Error ("GT source changed: {0} is {1}, expected {2}" -f (Split-Path $Path -Leaf), $got, $Md5); return $false }
    if ($Size -gt 0) {
        $len = (Get-Item -LiteralPath $Path).Length
        if ($len -ne $Size) { Add-Error ("GT source size changed: {0} is {1} B, expected {2} B" -f (Split-Path $Path -Leaf), $len, $Size); return $false }
    }
    return $true
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Write-Png {
    param([System.Drawing.Bitmap]$Bitmap, [string]$OutPath, [string]$Rel)
    $dir = Split-Path $OutPath -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Backup-File -Path $OutPath -Rel $Rel
    $tmp = Join-Path $env:TEMP ("smf-tx-" + [Guid]::NewGuid().ToString('N') + ".png")
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $tmp -Destination $OutPath -Force
    $script:written++
}

# Builds one full face: GT's energy ring, then the tinted core, then the emissive layer on top. The
# ring and the emissive layer share the same pixels, so compositing the glow does not change the
# colour, it only guarantees the ring pixels are the bright ones rather than a dimmed average.
function New-RingFace {
    param([System.Drawing.Bitmap]$Ring, [System.Drawing.Bitmap]$Tint, [System.Drawing.Bitmap]$Emissive, [int]$Colour)
    $face = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rgb = Hex-ToColour $Colour
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $Ring.GetPixel($x, $y)
            if ($p.A -gt 0) { $face.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $p.R, $p.G, $p.B)) }
        }
    }
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $Tint.GetPixel($x, $y)
            if ($p.A -eq 0) { continue }
            $r = [int][Math]::Round($p.R * $rgb[0] / 255.0)
            $g = [int][Math]::Round($p.G * $rgb[1] / 255.0)
            $b = [int][Math]::Round($p.B * $rgb[2] / 255.0)
            $face.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $r, $g, $b))
        }
    }
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $Emissive.GetPixel($x, $y)
            if ($p.A -gt 0) { $face.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $p.R, $p.G, $p.B)) }
        }
    }
    return $face
}

function New-CasingModel {
    param([string]$Hull)
    $ns = 'modern_industrialization:block'
    return @"
{
  "parent": "minecraft:block/cube",
  "textures": {
    "particle": "$ns/$Hull",
    "down": "$ns/${Hull}_bottom",
    "up": "$ns/${Hull}_top",
    "north": "$ns/$Hull",
    "south": "$ns/$Hull",
    "west": "$ns/$Hull",
    "east": "$ns/$Hull"
  }
}
"@
}

function New-TransformerModel {
    param([string]$Tier)
    $ns = 'modern_industrialization:block/machines/transformer'
    return @"
{
  "casing": "$Tier",
  "default_overlays": {
    "bottom": "$ns/overlay_out",
    "output": "$ns/overlay_in_$Tier",
    "side": "$ns/overlay_out",
    "top": "$ns/overlay_out"
  },
  "loader": "modern_industrialization:machine",
  "no_overlay_on_output_side": true
}
"@
}

$Source = [ordered]@{
    'in'       = @{ File = 'overlay_energy_1a_in.png';           Md5 = '47238D8B774FFAA9A4343EC2A51344A5'; Size = 214 }
    'in_em'    = @{ File = 'overlay_energy_1a_in_emissive.png';  Md5 = 'E03870B3A6FA19F8B68D2E79420C55D6'; Size = 182 }
    'in_tint'  = @{ File = 'overlay_energy_1a_tinted.png';       Md5 = '3407D4E3F6C5F85D4B172596741514C3'; Size = 126 }
    'out'      = @{ File = 'overlay_energy_4a_out.png';          Md5 = 'E01F85632BAF3B0CD74402AC41F4B2AC'; Size = 201 }
    'out_em'   = @{ File = 'overlay_energy_4a_out_emissive.png'; Md5 = 'C97927EAC6A3015CCBD667DB021FDAC0'; Size = 177 }
    'out_tint' = @{ File = 'overlay_energy_4a_tinted.png';       Md5 = '31FFA106E931530F98A004B835DC0C6B'; Size = 0 }
}

# casing key -> machine hull texture + GregTech's voltage colour for that tier (GTValues.VC index 2/3/4/10)
$Tier = [ordered]@{
    'mv'            = @{ Hull = 'advanced_machine_hull';         Colour = 0xFF6400 }
    'hv'            = @{ Hull = 'turbo_machine_hull';            Colour = 0xFFFF1E }
    'ev'            = @{ Hull = 'highly_advanced_machine_hull';   Colour = 0x808080 }
    'superconductor' = @{ Hull = 'quantum_machine_hull';          Colour = 0x0B5CFE }
}

$Transformer = [ordered]@{
    'lv_mv_transformer'             = 'mv'
    'mv_lv_transformer'             = 'mv'
    'mv_hv_transformer'             = 'hv'
    'hv_mv_transformer'             = 'hv'
    'hv_ev_transformer'             = 'ev'
    'ev_hv_transformer'             = 'ev'
    'ev_superconductor_transformer' = 'superconductor'
    'superconductor_ev_transformer' = 'superconductor'
}

$wanted = @($Transformer.Keys)
if ($Name) {
    if (-not $Transformer.Contains($Name)) { throw "unknown transformer: $Name" }
    $wanted = @($Name)
}

Write-Host '== transformers  <-  gtceu:transformer_like_machine'
foreach ($k in $Source.Keys) {
    $s = $Source[$k]
    [void](Assert-Source -Path (Join-Path $GtOverlay $s.File) -Md5 $s.Md5 -Size $s.Size)
}

$bmp = @{}
foreach ($k in $Source.Keys) {
    $bmp[$k] = [System.Drawing.Bitmap]::FromFile((Join-Path $GtOverlay $Source[$k].File))
}

$outFace = New-RingFace -Ring $bmp['out'] -Tint $bmp['out_tint'] -Emissive $bmp['out_em'] -Colour 0xFFFFFF

try {
    # 1. flat casing cubes for every voltage tier a machine can use
    foreach ($tierKey in $Tier.Keys) {
        $rel = "assets/modern_industrialization/models/machine_casing/$tierKey.json"
        $path = Join-Path $PackRoot $rel
        $json = New-CasingModel -Hull $Tier[$tierKey].Hull
        if ($WhatIf) { Write-Host "   would write $rel" }
        else {
            $dir = Split-Path $path -Parent
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            Backup-File -Path $path -Rel "models/machine_casing/$tierKey.json"
            [System.IO.File]::WriteAllText($path, $json, $Utf8)
            $script:written++
            Write-Host ("   casing {0,-16} -> flat cube on {1}" -f $tierKey, $Tier[$tierKey].Hull)
        }
    }

    # 2. the five shared face textures
    $texDir = Join-Path $TexRoot 'machines/transformer'
    $texOut = @{ 'overlay_out.png' = $outFace }
    foreach ($tierKey in $Tier.Keys) {
        $texOut["overlay_in_$tierKey.png"] = New-RingFace -Ring $bmp['in'] -Tint $bmp['in_tint'] -Emissive $bmp['in_em'] -Colour $Tier[$tierKey].Colour
    }
    foreach ($file in $texOut.Keys) {
        $path = Join-Path $texDir $file
        if ($WhatIf) { Write-Host "   would write textures/block/machines/transformer/$file" }
        else { Write-Png -Bitmap $texOut[$file] -OutPath $path -Rel "textures/block/machines/transformer/$file" }
    }

    # 3. the eight models
    foreach ($id in $wanted) {
        $tierKey = $Transformer[$id]
        $rel = "assets/modern_industrialization/models/block/$id.json"
        $path = Join-Path $PackRoot $rel
        if ($WhatIf) { Write-Host ("   would write {0} (casing {1})" -f $rel, $tierKey) }
        else {
            $dir = Split-Path $path -Parent
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            Backup-File -Path $path -Rel "models/block/$id.json"
            [System.IO.File]::WriteAllText($path, (New-TransformerModel -Tier $tierKey), $Utf8)
            $script:written++
            Write-Host ("   model {0,-34} casing {1,-15} io face overlay_in_{1} + 5x overlay_out" -f $id, $tierKey)
        }
    }

    # 4. the old MI panels are no longer referenced by any model
    foreach ($dead in @('overlay_front.png', 'overlay_side.png', 'overlay_top.png')) {
        $path = Join-Path $texDir $dead
        if (-not (Test-Path -LiteralPath $path)) { continue }
        if ($WhatIf) { Write-Host "   would delete textures/block/machines/transformer/$dead" }
        else {
            Backup-File -Path $path -Rel "textures/block/machines/transformer/$dead"
            Remove-Item -LiteralPath $path -Force
        }
    }
}
finally {
    foreach ($k in $bmp.Keys) { $bmp[$k].Dispose() }
    $outFace.Dispose()
    foreach ($t in $texOut.Values) { if ($t -ne $null) { $t.Dispose() } }
}

$script:errors = @($script:errors | Where-Object { $_ -ne '' })
if ($WhatIf) {
    Write-Host 'TRANSFORMERS: dry run, nothing written'
} elseif ($script:errors.Count -gt 0) {
    Write-Host 'TRANSFORMERS FAILED'
    foreach ($e in $script:errors) { Write-Host ("   ! " + $e) }
} else {
    Write-Host ("TRANSFORMERS DONE: {0} file(s) written" -f $script:written)
}
