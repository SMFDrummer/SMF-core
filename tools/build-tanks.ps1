<#
Rebuilds the eight Modern Industrialization tanks on GregTech's creative-tank geometry.

GregTech's creative tank is a cube whose front is a screen (frame strips + a glass pane +
an animated emissive overlay) and whose other faces come from the "max" voltage casing.
The casing side texture is animated while its top is not, which is why the tanks here are
built so that only the front animates.

Rules implemented here (they come from the request that started this):

  * creative_tank is GregTech's creative tank, face for face, texture for texture.
  * Every other tank takes the creative tank's FRONT for its front and the creative
    tank's TOP texture for its other five faces.
  * Colours come from GregTech's own material definitions. The GregTech textures are
    treated as a brightness template: their luminance is normalised and rebuilt in the
    material colour, which keeps the casing's bevel and shading while giving each tank
    its material's hue.
  * The glass pane and the animated emissive overlay are never tinted -- they are copied
    byte for byte, so the middle of the front stays exactly as GregTech draws it.

Usage:
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-tanks.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-tanks.ps1 -Name iron_tank
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-tanks.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path $PSScriptRoot -Parent
$GtTex      = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block'
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$MiAssets   = Join-Path $PackRoot 'assets/modern_industrialization'
$TexDir     = Join-Path $MiAssets 'textures/block/tank'
$ModelDir   = Join-Path $MiAssets 'models/block'
$BackupRoot = Join-Path $env:TEMP 'tanks-before/pack'

# The tanks need a facing property to rotate like GregTech machines, so the blockstate has to
# list four variants. That file lives in the mod: the blockstate for a modern_industrialization
# block can be supplied by smfcore (same trick as the coils), so a tank still rotates when the
# resource pack is not installed - it just falls back to MI's own symmetric tank model.
$ModBlockstateDir = Join-Path $RepoRoot 'src/main/resources/assets/modern_industrialization/blockstates'
$ModBackupRoot    = Join-Path $env:TEMP 'tanks-before/mod'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$SrcTop        = Join-Path $GtTex 'casings/voltage/max/top.png'
$SrcBottom     = Join-Path $GtTex 'casings/voltage/max/bottom.png'
$SrcSide       = Join-Path $GtTex 'casings/voltage/max/side.png'
$SrcScreen     = Join-Path $GtTex 'overlay/machine/overlay_screen_glass.png'
$SrcOverlay    = Join-Path $GtTex 'overlay/machine/overlay_creativecontainer_emissive.png'

# MI's own quantum machine hull is an animated five frame colour cycle
# (16 x 80, {"animation":{"interpolate":true,"frametime":20}}).  The quantum tank
# borrows that cycle instead of a single GregTech material colour.
$SrcHull       = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/block/quantum_machine_hull.png'

# Pinned so a different GregTech build cannot silently swap the template underneath us.
$SourceMd5 = [ordered]@{
    $SrcTop               = '4F3679D9BEAC90CDB4E7B3B4719EEFE2'
    $SrcBottom            = '4F3679D9BEAC90CDB4E7B3B4719EEFE2'
    $SrcSide              = '9E2E7A97D1B9B1C210E8F9EC81250DC5'
    "$SrcSide.mcmeta"     = 'FC8975BA341933192FFD1C92B847532D'
    $SrcScreen            = '4179E7AC94AA056E269D592FA2CA970F'
    $SrcOverlay           = '7F857F1ACBF7A07DD5B3B522E95EC885'
    "$SrcOverlay.mcmeta"  = 'F5D437611AEECD68B2F9EEF2ADD41374'
    $SrcHull              = '9A227C68437B9D9F15181B74FC031D17'
    "$SrcHull.mcmeta"     = '7BBAFECCADA276B15635ABABE9BB92B9'
}

# Colour = GregTech's primary material colour (.color(...) in its material definitions):
#   iron            0xEEEEEE  ElementMaterials
#   bronze          0xFFC370  FirstDegreeMaterials
#   steel           0xA7A7A7  FirstDegreeMaterials
#   aluminium       0x7DB9D8  ElementMaterials
#   stainless_steel 0xEDEDFD  FirstDegreeMaterials
#   titanium        0xED8EEA  ElementMaterials
#   iridium         0x99FEDE  ElementMaterials
#
# Palette = take the colours from another MI animation instead of a material colour.
#   quantum_tank   MI's quantum machine hull cycles magenta -> orange -> teal -> blue
#                  -> violet over five frames, so the tank follows that cycle rather
#                  than GregTech's iridium green.  Each frame's tint keeps the hull's
#                  hue, scaled so its brightest channel reaches 255 -- the raw frame
#                  colours are mid-brightness and would make the tank much darker
#                  than the six material tanks next to it.
$Table = [ordered]@{
    'iron_tank'            = @{ Material = 'iron';            Colour = 'EEEEEE' }
    'bronze_tank'          = @{ Material = 'bronze';          Colour = 'FFC370' }
    'steel_tank'           = @{ Material = 'steel';           Colour = 'A7A7A7' }
    'aluminum_tank'        = @{ Material = 'aluminium';       Colour = '7DB9D8' }
    'stainless_steel_tank' = @{ Material = 'stainless_steel'; Colour = 'EDEDFD' }
    'titanium_tank'        = @{ Material = 'titanium';        Colour = 'ED8EEA' }
    'quantum_tank'         = @{ Material = 'quantum_hull';    Palette = 'hull' }
    'creative_tank'        = @{ Material = 'creative';        Colour = '' }
}

$script:Errors = New-Object System.Collections.Generic.List[string]

function Backup-File {
    param([string]$Path, [string]$Rel, [string]$Root = $BackupRoot)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path $Root $Rel
    if (Test-Path $dest) { return }
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item $Path $dest -Force
}

function Assert-Sources {
    foreach ($path in $SourceMd5.Keys) {
        if (-not (Test-Path $path)) { $script:Errors.Add("missing source: $path"); continue }
        $md5 = (Get-FileHash $path -Algorithm MD5).Hash
        if ($md5 -ne $SourceMd5[$path]) {
            $script:Errors.Add("source hash drift: $path is $md5, expected $($SourceMd5[$path])")
        }
    }
    # GregTech's max casing top and bottom are the same plate; the script relies on it
    # because every non-front face samples the top texture.
    if ((Get-FileHash $SrcTop -Algorithm MD5).Hash -ne (Get-FileHash $SrcBottom -Algorithm MD5).Hash) {
        $script:Errors.Add('GregTech max casing top.png and bottom.png are no longer identical')
    }
}

function Get-LuminanceRange {
    param([System.Drawing.Bitmap]$Bitmap)
    $lo = [double]::MaxValue
    $hi = [double]::MinValue
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
            if ($lum -lt $lo) { $lo = $lum }
            if ($lum -gt $hi) { $hi = $lum }
        }
    }
    return @{ Lo = $lo; Hi = $hi }
}

function New-Colourised {
    <#
    Treats the source as a brightness template: its luminance range is stretched onto
    40%..100% of the material colour. The casing keeps its bevel and its relative shading,
    the hue is the material's, and nothing clips to white.
    #>
    param([System.Drawing.Bitmap]$Source, [int]$Red, [int]$Green, [int]$Blue, [double]$Lo, [double]$Hi)

    $span = $Hi - $Lo
    if ($span -le 0) { $span = 1 }

    $out = New-Object System.Drawing.Bitmap($Source.Width, $Source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Source.Height; $y++) {
        for ($x = 0; $x -lt $Source.Width; $x++) {
            $c = $Source.GetPixel($x, $y)
            if ($c.A -eq 0) { $out.SetPixel($x, $y, $c); continue }
            $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
            $t = ($lum - $Lo) / $span
            if ($t -lt 0) { $t = 0 }
            if ($t -gt 1) { $t = 1 }
            $scale = 0.40 + 0.60 * $t
            $r = [int][math]::Round($Red * $scale)
            $g = [int][math]::Round($Green * $scale)
            $b = [int][math]::Round($Blue * $scale)
            if ($r -gt 255) { $r = 255 }
            if ($g -gt 255) { $g = 255 }
            if ($b -gt 255) { $b = 255 }
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        }
    }
    return $out
}

function Save-Png {
    param([System.Drawing.Bitmap]$Bitmap, [string]$Target)
    $dir = Split-Path $Target -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = Join-Path $env:TEMP ("smfcore-tank-" + [guid]::NewGuid().ToString('N') + ".png")
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item $tmp $Target -Force
}

# Reads an MI animation strip and returns one tint per frame: the frame's most common
# colour, scaled so its brightest channel reaches 255.  Scaling matters -- the raw hull
# frames sit around luminance 95..130, and a tank tinted with those would come out far
# darker than the six material tanks beside it.
function Get-PaletteTints {
    param([string]$Path)
    $b = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Path).Path)
    try {
        if (($b.Width % 16) -ne 0 -or ($b.Height % 16) -ne 0) { throw "palette texture $Path is not a multiple of 16" }
        $frames = [int]($b.Height / 16)
        $tints  = @()
        for ($f = 0; $f -lt $frames; $f++) {
            $count = @{}
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $c = $b.GetPixel($x, $f * 16 + $y)
                    if ($c.A -eq 0) { continue }
                    $k = "$($c.R),$($c.G),$($c.B)"
                    if ($count.ContainsKey($k)) { $count[$k]++ } else { $count[$k] = 1 }
                }
            }
            if ($count.Count -eq 0) { throw "palette frame $f of $Path is empty" }
            $best = $count.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
            $p = $best.Key -split ','
            $r = [int]$p[0]; $g = [int]$p[1]; $bl = [int]$p[2]
            $max = [math]::Max($r, [math]::Max($g, $bl))
            if ($max -le 0) { throw "palette frame $f of $Path is black" }
            $k = 255.0 / $max
            $tints += @{
                R = [int][math]::Round($r  * $k)
                G = [int][math]::Round($g  * $k)
                B = [int][math]::Round($bl * $k)
            }
        }
        return ,$tints
    } finally { $b.Dispose() }
}

# Same luminance-to-tint mapping as New-Colourised, but emits one frame per tint and
# stacks them into a 16 x (16 * N) strip.  SourceFrames picks which frame of the
# template feeds each output frame, so a 10 frame template can drive a 5 frame cycle.
function New-ColourisedFrames {
    param([System.Drawing.Bitmap]$Source, [int[]]$SourceFrames, $Tints, [double]$Lo, [double]$Hi)
    $span = $Hi - $Lo
    if ($span -le 0) { $span = 1 }
    $n = $Tints.Count
    # 16 * $n has to be computed first: inside a New-Object argument list the comma
    # binds tighter than the multiply, so it would be read as an array, not a number.
    $stripHeight = 16 * $n
    $out = New-Object System.Drawing.Bitmap(16, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $n; $f++) {
        $tint = $Tints[$f]
        $srcY = $SourceFrames[$f] * 16
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $Source.GetPixel($x, $srcY + $y)
                if ($c.A -eq 0) { $out.SetPixel($x, $f * 16 + $y, $c); continue }
                $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
                $t = ($lum - $Lo) / $span
                if ($t -lt 0) { $t = 0 }
                if ($t -gt 1) { $t = 1 }
                $scale = 0.40 + 0.60 * $t
                $r = [int][math]::Round($tint.R * $scale); if ($r -gt 255) { $r = 255 }
                $g = [int][math]::Round($tint.G * $scale); if ($g -gt 255) { $g = 255 }
                $b = [int][math]::Round($tint.B * $scale); if ($b -gt 255) { $b = 255 }
                $out.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            }
        }
    }
    return $out
}

# The creative tank's container template, element for element. element0 differs between
# the two modes, so it is spliced in separately.
#
# The emissive overlay deliberately does NOT carry "neoforge_data": { block_light, sky_light }.
# GregTech's original does, but with the full-bright override those two pixel rows were left
# behind in the air after a tank was broken (they survived a chunk reload and only went away
# when a block was placed at that position again). Dropping the override keeps the animated
# front unchanged in any lit room and stops the left-over geometry.
$ElementFront = @'
        {
            "from": [  2,  2, 1 ],
            "to":   [ 14, 14, 1 ],
            "shade": false,
            "faces": {
                "north": { "uv": [2, 2, 14, 14], "texture": "#overlay_screen", "cullface": "north" }
            }
        },
        {
            "from": [ 4, 10, 1 ],
            "to":   [ 9, 12, 1 ],
            "shade": false,
            "faces": {
                "north": { "uv": [4, 4, 12, 7], "texture": "#overlay_container" }
            }
        },
        {
            "from": [  2, 0, 0 ],
            "to":   [ 14, 2, 0 ],
            "faces": {
                "north": { "uv": [2, 14, 14, 16], "texture": "#side", "cullface": "north" }
            }
        },
        {
            "from": [  2, 14, 0 ],
            "to":   [ 14, 16, 0 ],
            "faces": {
                "north": { "uv": [2, 0, 14, 2], "texture": "#side", "cullface": "north" }
            }
        },
        {
            "from": [ 14,  0, 0 ],
            "to":   [ 16, 16, 0 ],
            "faces": {
                "north": { "uv": [0, 0, 2, 16], "texture": "#side", "cullface": "north" }
            }
        },
        {
            "from": [ 0,  0, 0 ],
            "to":   [ 2, 16, 0 ],
            "faces": {
                "north": { "uv": [14, 0, 16, 16], "texture": "#side", "cullface": "north" }
            }
        },
'@

# GregTech also skins the tank's inner shell with the side texture. On a tinted tank that would
# leave five hidden faces animating, so they are repointed at the static top texture.
$ElementInnerShell = @'
        {
            "from": [ 2,  2,  0 ],
            "to":   [ 2, 14, 15 ],
            "faces": {
                "east": { "uv": [1, 2, 16, 14], "texture": "#side" }
            }
        },
        {
            "from": [  2, 14,  0 ],
            "to":   [ 14, 14, 15 ],
            "faces": {
                "down": { "uv": [14, 1, 2, 16], "texture": "#side" }
            }
        },
        {
            "from": [  2, 2,  0 ],
            "to":   [ 14, 2, 15 ],
            "faces": {
                "up": { "uv": [2, 0, 14, 15], "texture": "#side" }
            }
        },
        {
            "from": [ 14,  2,  0 ],
            "to":   [ 14, 14, 15 ],
            "faces": {
                "west": { "uv": [0, 2, 15, 14], "texture": "#side" }
            }
        },
        {
            "from": [  2,  2, 15 ],
            "to":   [ 14, 14, 15 ],
            "faces": {
                "north": { "uv": [2, 2, 14, 14], "texture": "#side" }
            }
        }
'@

# Front-animated tanks: the five non-front faces all take the (static) top texture, so the
# only animation left on the block is the one inside the front screen.
$ElementCubeTinted = @'
        {
            "from": [  0,  0,  0 ],
            "to":   [ 16, 16, 16 ],
            "faces": {
                "east":  { "texture": "#top", "cullface": "east"  },
                "south": { "texture": "#top", "cullface": "south" },
                "west":  { "texture": "#top", "cullface": "west"  },
                "up":    { "texture": "#top", "cullface": "up"    },
                "down":  { "texture": "#top", "cullface": "down"  }
            }
        },
'@

# creative_tank: GregTech's own cube face assignment, including the animated side panels.
$ElementCubeVerbatim = @'
        {
            "from": [  0,  0,  0 ],
            "to":   [ 16, 16, 16 ],
            "faces": {
                "east":  { "texture": "#side",   "cullface": "east"  },
                "south": { "texture": "#side",   "cullface": "south" },
                "west":  { "texture": "#side",   "cullface": "west"  },
                "up":    { "texture": "#top",    "cullface": "up"    },
                "down":  { "texture": "#bottom", "cullface": "down"  }
            }
        },
'@

function New-TankBlockstate {
    # The GregTech container model has its glass on the north face, and Minecraft's blockstate
    # "y" rotation turns a north-facing model towards east at 90, south at 180 and west at 270
    # (exactly like vanilla's furnace). GregTech itself uses machine blockstates for this; MI
    # tanks have no properties at all, which is why the property is added by TankFacingMixin.
    param([string]$Id)
    $m = "modern_industrialization:block/$Id"
    return @"
{
  "variants": {
    "facing=north": { "model": "$m" },
    "facing=east":  { "model": "$m", "y": 90 },
    "facing=south": { "model": "$m", "y": 180 },
    "facing=west":  { "model": "$m", "y": 270 }
  }
}
"@
}

function New-TankModel {
    param([string]$Top, [string]$Bottom, [string]$Side, [string]$Screen, [string]$Container, [bool]$Verbatim)

    $cube = if ($Verbatim) { $ElementCubeVerbatim } else { $ElementCubeTinted }
    $innerShell = if ($Verbatim) { $ElementInnerShell } else { $ElementInnerShell -replace '#side', '#top' }
    $body = $cube + $ElementFront + $innerShell
    $body = $body.TrimEnd()

    $json = @"
{
  "parent": "minecraft:block/block",
  "render_type": "minecraft:cutout_mipped",
  "textures": {
    "particle": "$Side",
    "top": "$Top",
    "bottom": "$Bottom",
    "side": "$Side",
    "overlay_screen": "$Screen",
    "overlay_container": "$Container"
  },
  "elements": [
$body
  ]
}
"@
    return $json + "`n"
}

function Write-SharedOverlays {
    $screenTarget  = Join-Path $TexDir 'overlay_screen_glass.png'
    $overlayTarget = Join-Path $TexDir 'overlay_creativecontainer_emissive.png'

    if ($WhatIf) {
        Write-Host "   [whatif] would copy the glass pane and the animated overlay into $TexDir"
        return
    }
    Backup-File -Path $screenTarget -Rel 'textures/block/tank/overlay_screen_glass.png'
    Backup-File -Path $overlayTarget -Rel 'textures/block/tank/overlay_creativecontainer_emissive.png'
    Backup-File -Path "$overlayTarget.mcmeta" -Rel 'textures/block/tank/overlay_creativecontainer_emissive.png.mcmeta'

    if (-not (Test-Path $TexDir)) { New-Item -ItemType Directory -Path $TexDir -Force | Out-Null }
    Copy-Item $SrcScreen $screenTarget -Force
    Copy-Item $SrcOverlay $overlayTarget -Force
    Copy-Item "$SrcOverlay.mcmeta" "$overlayTarget.mcmeta" -Force
}

Assert-Sources
if ($script:Errors.Count -gt 0) {
    Write-Host 'TANK BUILD FAILED:'
    foreach ($e in $script:Errors) { Write-Host "   ! $e" }
    exit 1
}

if (-not $WhatIf) { Write-SharedOverlays }

$targets = @()
foreach ($key in $Table.Keys) {
    if ($Name -and $key -ne $Name) { continue }
    $targets += $key
}
if ($targets.Count -eq 0) { throw "no entry matches -Name '$Name'" }

foreach ($id in $targets) {
    $spec      = $Table[$id]
    $verbatim  = ($spec.ContainsKey('Colour') -and $spec.Colour -eq '')
    Write-Host "== $id  ($($spec.Material))"

    $topPng    = Join-Path $TexDir "${id}_top.png"
    $sidePng   = Join-Path $TexDir "${id}_side.png"
    $sideMeta  = "$sidePng.mcmeta"
    $modelPath = Join-Path $ModelDir "$id.json"
    $oldPng    = Join-Path $MiAssets "textures/block/$id.png"
    $bsPath    = Join-Path $ModBlockstateDir "$id.json"

    if ($WhatIf) {
        Write-Host "   [whatif] would write mod blockstate $bsPath (facing x 4)"
    } else {
        Backup-File -Path $bsPath -Rel "blockstates/$id.json" -Root $ModBackupRoot
        if (-not (Test-Path $ModBlockstateDir)) { New-Item -ItemType Directory -Path $ModBlockstateDir -Force | Out-Null }
        [System.IO.File]::WriteAllText($bsPath, (New-TankBlockstate $id), $Utf8)
    }

    if ($verbatim) {
        if ($WhatIf) {
            Write-Host "   [whatif] would copy top/bottom/side + side.mcmeta verbatim"
            Write-Host "   [whatif] would write model $modelPath"
            continue
        }
        Backup-File -Path $topPng       -Rel "textures/block/tank/${id}_top.png"
        Backup-File -Path $sidePng      -Rel "textures/block/tank/${id}_side.png"
        Backup-File -Path $sideMeta     -Rel "textures/block/tank/${id}_side.png.mcmeta"
        Backup-File -Path $modelPath    -Rel "models/block/$id.json"
        Backup-File -Path $oldPng       -Rel "textures/block/$id.png"
        if (-not (Test-Path $TexDir)) { New-Item -ItemType Directory -Path $TexDir -Force | Out-Null }
        Copy-Item $SrcTop      $topPng   -Force
        Copy-Item $SrcBottom   (Join-Path $TexDir "${id}_bottom.png") -Force
        Copy-Item $SrcSide     $sidePng  -Force
        Copy-Item "$SrcSide.mcmeta" $sideMeta -Force

        $text = New-TankModel -Top "modern_industrialization:block/tank/${id}_top" `
                              -Bottom "modern_industrialization:block/tank/${id}_bottom" `
                              -Side "modern_industrialization:block/tank/${id}_side" `
                              -Screen "modern_industrialization:block/tank/overlay_screen_glass" `
                              -Container "modern_industrialization:block/tank/overlay_creativecontainer_emissive" `
                              -Verbatim $true
        [System.IO.File]::WriteAllText($modelPath, $text, (New-Object System.Text.UTF8Encoding($false)))
        if (Test-Path $oldPng) { Remove-Item $oldPng -Force }
        Write-Host "   verbatim : top $((Get-Item $topPng).Length) B, side $((Get-Item $sidePng).Length) B (+mcmeta)"
        Write-Host "   model    : $((Get-Item $modelPath).Length) B  GregTech faces kept"
        continue
    }

    # --- animated palette ---------------------------------------------------------
    if ($spec.ContainsKey('Palette')) {
        $topMeta = "$topPng.mcmeta"
        $tints   = Get-PaletteTints $SrcHull
        Write-Host ("   palette  : MI quantum_machine_hull, {0} frame(s)" -f $tints.Count)

        $bmpTop  = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SrcTop).Path)
        $bmpSide = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SrcSide).Path)
        try {
            $sideFrames = [int]($bmpSide.Height / 16)
            $topFrames  = @()
            $sidePick   = @()
            for ($i = 0; $i -lt $tints.Count; $i++) {
                $topFrames += 0
                $sidePick  += [int][math]::Floor($i * $sideFrames / $tints.Count)
            }
            $rangeTop  = Get-LuminanceRange -Bitmap $bmpTop
            $rangeSide = Get-LuminanceRange -Bitmap $bmpSide
            Write-Host ("   template : top lum {0:N0}..{1:N0}, side lum {2:N0}..{3:N0}" -f $rangeTop.Lo, $rangeTop.Hi, $rangeSide.Lo, $rangeSide.Hi)
            foreach ($t in $tints) { Write-Host ("              tint rgb({0,3},{1,3},{2,3})" -f $t.R, $t.G, $t.B) }

            if ($WhatIf) {
                Write-Host "   [whatif] would write $topPng and $sidePng as $($tints.Count) frame strips (+ hull mcmeta on both)"
                Write-Host "   [whatif] would write model $modelPath"
                continue
            }

            Backup-File -Path $topPng    -Rel "textures/block/tank/${id}_top.png"
            Backup-File -Path $topMeta   -Rel "textures/block/tank/${id}_top.png.mcmeta"
            Backup-File -Path $sidePng   -Rel "textures/block/tank/${id}_side.png"
            Backup-File -Path $sideMeta  -Rel "textures/block/tank/${id}_side.png.mcmeta"
            Backup-File -Path $modelPath -Rel "models/block/$id.json"
            Backup-File -Path $oldPng    -Rel "textures/block/$id.png"

            $outTop  = New-ColourisedFrames -Source $bmpTop  -SourceFrames $topFrames -Tints $tints -Lo $rangeTop.Lo  -Hi $rangeTop.Hi
            $outSide = New-ColourisedFrames -Source $bmpSide -SourceFrames $sidePick  -Tints $tints -Lo $rangeSide.Lo -Hi $rangeSide.Hi
            try {
                Save-Png -Bitmap $outTop  -Target $topPng
                Save-Png -Bitmap $outSide -Target $sidePng
            } finally { $outTop.Dispose(); $outSide.Dispose() }
            Copy-Item "$SrcHull.mcmeta" $topMeta  -Force
            Copy-Item "$SrcHull.mcmeta" $sideMeta -Force

            $text = New-TankModel -Top "modern_industrialization:block/tank/${id}_top" `
                                  -Bottom "modern_industrialization:block/tank/${id}_top" `
                                  -Side "modern_industrialization:block/tank/${id}_side" `
                                  -Screen "modern_industrialization:block/tank/overlay_screen_glass" `
                                  -Container "modern_industrialization:block/tank/overlay_creativecontainer_emissive" `
                                  -Verbatim $false
            [System.IO.File]::WriteAllText($modelPath, $text, (New-Object System.Text.UTF8Encoding($false)))
            if (Test-Path $oldPng) { Remove-Item $oldPng -Force }

            Write-Host ("   textures : top {0} B 16x{1}, side {2} B 16x{3} (+ hull mcmeta), model {4} B" -f `
                (Get-Item $topPng).Length, (16 * $tints.Count), (Get-Item $sidePng).Length, (16 * $tints.Count), (Get-Item $modelPath).Length)
        } finally {
            $bmpTop.Dispose()
            $bmpSide.Dispose()
        }
        continue
    }

    # --- tinted -------------------------------------------------------------------
    $hex = $spec.Colour
    $red   = [Convert]::ToInt32($hex.Substring(0, 2), 16)
    $green = [Convert]::ToInt32($hex.Substring(2, 2), 16)
    $blue  = [Convert]::ToInt32($hex.Substring(4, 2), 16)
    Write-Host ("   colour   : #{0}  = rgb({1},{2},{3})" -f $hex, $red, $green, $blue)

    $bmpTop = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SrcTop).Path)
    $bmpSide = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SrcSide).Path)
    try {
        $rangeTop  = Get-LuminanceRange -Bitmap $bmpTop
        $rangeSide = Get-LuminanceRange -Bitmap $bmpSide
        Write-Host ("   template : top lum {0:N0}..{1:N0}, side lum {2:N0}..{3:N0}" -f $rangeTop.Lo, $rangeTop.Hi, $rangeSide.Lo, $rangeSide.Hi)

        if ($WhatIf) {
            Write-Host "   [whatif] would write $topPng and $sidePng (+ side.mcmeta)"
            Write-Host "   [whatif] would write model $modelPath"
            continue
        }

        Backup-File -Path $topPng    -Rel "textures/block/tank/${id}_top.png"
        Backup-File -Path $sidePng   -Rel "textures/block/tank/${id}_side.png"
        Backup-File -Path $sideMeta  -Rel "textures/block/tank/${id}_side.png.mcmeta"
        Backup-File -Path $modelPath -Rel "models/block/$id.json"
        Backup-File -Path $oldPng    -Rel "textures/block/$id.png"

        $outTop  = New-Colourised -Source $bmpTop  -Red $red -Green $green -Blue $blue -Lo $rangeTop.Lo  -Hi $rangeTop.Hi
        $outSide = New-Colourised -Source $bmpSide -Red $red -Green $green -Blue $blue -Lo $rangeSide.Lo -Hi $rangeSide.Hi
        try {
            Save-Png -Bitmap $outTop  -Target $topPng
            Save-Png -Bitmap $outSide -Target $sidePng
        } finally { $outTop.Dispose(); $outSide.Dispose() }
        Copy-Item "$SrcSide.mcmeta" $sideMeta -Force

        $text = New-TankModel -Top "modern_industrialization:block/tank/${id}_top" `
                              -Bottom "modern_industrialization:block/tank/${id}_top" `
                              -Side "modern_industrialization:block/tank/${id}_side" `
                              -Screen "modern_industrialization:block/tank/overlay_screen_glass" `
                              -Container "modern_industrialization:block/tank/overlay_creativecontainer_emissive" `
                              -Verbatim $false
        [System.IO.File]::WriteAllText($modelPath, $text, (New-Object System.Text.UTF8Encoding($false)))
        if (Test-Path $oldPng) { Remove-Item $oldPng -Force }

        Write-Host ("   textures : top {0} B, side {1} B 16x{2} (+mcmeta), model {3} B" -f `
            (Get-Item $topPng).Length, (Get-Item $sidePng).Length, 160, (Get-Item $modelPath).Length)
    } finally {
        $bmpTop.Dispose()
        $bmpSide.Dispose()
    }
}

if ($WhatIf) { Write-Host ''; Write-Host 'WHATIF DONE (nothing written)'; exit 0 }

# --- verification ------------------------------------------------------------------
Write-Host ''
Write-Host 'verifying'
foreach ($id in $targets) {
    $spec     = $Table[$id]
    $verbatim = ($spec.ContainsKey('Colour') -and $spec.Colour -eq '')
    $modelPath = Join-Path $ModelDir "$id.json"
    $bsPath    = Join-Path $ModBlockstateDir "$id.json"
    $topPng    = Join-Path $TexDir "${id}_top.png"
    $sidePng   = Join-Path $TexDir "${id}_side.png"
    $sideMeta  = "$sidePng.mcmeta"

    if (-not (Test-Path $bsPath)) {
        $script:Errors.Add("$id : mod blockstate is missing (the facing property needs four variants)")
    } else {
        $bsRaw = Get-Content $bsPath -Raw
        foreach ($needle in @('facing=north', 'facing=east', 'facing=south', 'facing=west', '"y": 90', '"y": 180', '"y": 270')) {
            if ($bsRaw -notmatch [regex]::Escape($needle)) { $script:Errors.Add("$id : blockstate is missing $needle") }
        }
        if ($bsRaw -match 'athena|smfcore:block') { $script:Errors.Add("$id : blockstate must point at the MI model id, not a custom one") }
        if ($bsRaw -notmatch [regex]::Escape("modern_industrialization:block/$id")) {
            $script:Errors.Add("$id : blockstate does not reference modern_industrialization:block/$id") }
    }

    if (-not (Test-Path $modelPath)) { $script:Errors.Add("$id : model missing"); continue }
    $raw = Get-Content $modelPath -Raw

    if ($raw -match 'tintindex') { $script:Errors.Add("$id : model still carries a tintindex") }
    if ($raw -notmatch '"render_type":\s*"minecraft:cutout_mipped"') { $script:Errors.Add("$id : render_type is not cutout_mipped") }
    if ($raw -notmatch 'block/tank/overlay_screen_glass') { $script:Errors.Add("$id : front glass pane is not referenced") }
    if ($raw -notmatch 'block/tank/overlay_creativecontainer_emissive') { $script:Errors.Add("$id : animated overlay is not referenced") }
    if (-not (Test-Path $sideMeta)) { $script:Errors.Add("$id : side animation metadata missing") }

    try { $parsed = $raw | ConvertFrom-Json } catch { $script:Errors.Add("$id : model is not valid JSON -- $_"); continue }
    if ($parsed.elements.Count -ne 12) { $script:Errors.Add("$id : expected 12 elements, found $($parsed.elements.Count)") }

    foreach ($needle in @('top', 'side', 'overlay_screen', 'overlay_container')) {
        if (-not ($parsed.textures.PSObject.Properties.Name -contains $needle)) {
            $script:Errors.Add("$id : textures.$needle is missing") }
    }

    if (-not (Test-Path $topPng))  { $script:Errors.Add("$id : top texture missing") ; continue }
    if (-not (Test-Path $sidePng)) { $script:Errors.Add("$id : side texture missing"); continue }

    $bmpTop = [System.Drawing.Bitmap]::FromFile((Resolve-Path $topPng).Path)
    $bmpSide = [System.Drawing.Bitmap]::FromFile((Resolve-Path $sidePng).Path)
    try {
        $animated  = $spec.ContainsKey('Palette')
        $frameCount = if ($animated) { (Get-PaletteTints $SrcHull).Count } else { 10 }
        $wantTop   = if ($animated) { 16 * $frameCount } else { 16 }
        $wantSide  = if ($animated) { 16 * $frameCount } else { 160 }
        if ($bmpTop.Width -ne 16 -or $bmpTop.Height -ne $wantTop) {
            $script:Errors.Add("$id : top texture is $($bmpTop.Width)x$($bmpTop.Height), expected 16x$wantTop") }
        if ($bmpSide.Width -ne 16 -or $bmpSide.Height -ne $wantSide) {
            $script:Errors.Add("$id : side atlas is $($bmpSide.Width)x$($bmpSide.Height), expected 16x$wantSide") }
        if ($animated) {
            foreach ($meta in @($sideMeta, "$topPng.mcmeta")) {
                if (-not (Test-Path $meta)) { $script:Errors.Add("$id : $([System.IO.Path]::GetFileName($meta)) is missing") ; continue }
                if ((Get-FileHash $meta -Algorithm MD5).Hash -ne $SourceMd5["$SrcHull.mcmeta"]) {
                    $script:Errors.Add("$id : $([System.IO.Path]::GetFileName($meta)) is not MI's hull animation") }
            }
            if ((Get-FileHash $topPng -Algorithm MD5).Hash -eq $SourceMd5[$SrcTop]) {
                $script:Errors.Add("$id : top texture is still the untinted GregTech plate") }
        } elseif ($verbatim) {
            if ((Get-FileHash $topPng -Algorithm MD5).Hash -ne $SourceMd5[$SrcTop]) {
                $script:Errors.Add("$id : top texture is not a verbatim copy") }
            if ((Get-FileHash $sidePng -Algorithm MD5).Hash -ne $SourceMd5[$SrcSide]) {
                $script:Errors.Add("$id : side atlas is not a verbatim copy") }
        } else {
            # The tint must actually have happened, and the template must be gone.
            if ((Get-FileHash $topPng -Algorithm MD5).Hash -eq $SourceMd5[$SrcTop]) {
                $script:Errors.Add("$id : top texture is still the untinted GregTech plate") }
        }
    } finally { $bmpTop.Dispose(); $bmpSide.Dispose() }
}

# shared overlays must stay byte identical: the glass and the animation are never tinted
$screenTarget  = Join-Path $TexDir 'overlay_screen_glass.png'
$overlayTarget = Join-Path $TexDir 'overlay_creativecontainer_emissive.png'
foreach ($pair in @(@($screenTarget, $SourceMd5[$SrcScreen]), @($overlayTarget, $SourceMd5[$SrcOverlay]), @("$overlayTarget.mcmeta", $SourceMd5["$SrcOverlay.mcmeta"]))) {
    if (-not (Test-Path $pair[0])) { $script:Errors.Add("shared overlay missing: $($pair[0])"); continue }
    if ((Get-FileHash $pair[0] -Algorithm MD5).Hash -ne $pair[1]) {
        $script:Errors.Add("shared overlay was modified: $($pair[0])") }
}

if ($script:Errors.Count -gt 0) {
    Write-Host 'TANK BUILD FAILED:'
    foreach ($e in $script:Errors) { Write-Host "   ! $e" }
    exit 1
}
Write-Host "TANK BUILD DONE: $($targets.Count) tank(s) rebuilt on GregTech's creative-tank geometry"
