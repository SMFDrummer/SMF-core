# Build modern_industrialization:qubit from gtceu:data_orb.
#
# Requested: GregTech's shape and animation, coloured in MI's palette -- with particular care around the
# animation, because MI's original qubit carries a GRADIENT while the GregTech orb does not.
#
# The palettes, measured:
#
#   gtceu:data_orb         11 distinct tones in TWO families:
#         green   8 tones, luminance  34 .. 149   (11,50,10) .. (110,176,110)
#         yellow  3 tones, luminance 191 .. 218   (216,216,0) .. (230,255,0)
#     6 frames, 52 of 256 cells animate.
#
#   MI qubit              116 distinct tones forming ONE long gradient:
#         lum   36  (38,26,79)     dark purple
#         lum   87  (84,81,123)    grey-purple
#         lum  144  (127,133,243)  bright violet-blue
#         lum  177  (122,190,253)  pink-blue
#         lum  225  (247,208,255)  pale pink
#
# So the two do not correspond one-to-one, and the request is explicit that MI's gradient must survive. The
# mapping therefore splits BOTH sides by luminance band and maps the bands onto each other:
#
#     GT green  (lum 34 .. 149)  ->  MI's lower half, lum 36 .. 162   (dark purple through purple)
#     GT yellow (lum 191 .. 218) ->  MI's upper half, lum 162 .. 245  (bright violet through pale pink)
#
# Within each band the rank is preserved, so GT's own shading order survives inside each family, and MI's
# gradient is used across its full span rather than being collapsed to a few tones.
#
# The animation: the source's own 6 frames and its uneven timeline are reproduced exactly -- frame 0 holds
# for 50 ticks and the rest run at 2 -- because that rhythm is the GregTech orb's, and the request is to
# port the GregTech texture rather than invent a new motion.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-qubit.ps1
#   ... -WhatIf     report the plan without writing
#   ... -Ref "<path>"   use a different copy of the original MI qubit

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Ref = '',
    [switch]$WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Definition }
    $RepoRoot = Split-Path -Parent $here
}
$RepoRoot = (Resolve-Path $RepoRoot).Path

$GtItem  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item'
$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'qubit.png'
$ShapeSrc = Join-Path $GtItem 'data_orb.png'

# The ORIGINAL MI qubit. Read from the mod source rather than the pack, because the pack copy is what this
# script overwrites and a second run would otherwise map the palette onto itself.
$PaletteCache = Join-Path $PSScriptRoot '_palette_qubit.png'
$MiOriginal = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization/textures/item/qubit.png'

if (-not (Test-Path $ShapeSrc)) { throw "shape not found: $ShapeSrc" }

$FrameCount = 6

# gtceu:data_orb's exact timeline.
$Timeline = @(
    @{ Index = 0; Time = 50 },
    @{ Index = 1; Time = 2 },
    @{ Index = 2; Time = 2 },
    @{ Index = 3; Time = 2 },
    @{ Index = 4; Time = 2 },
    @{ Index = 5; Time = 2 }
)

# ---------------------------------------------------------------- palette cache

if (-not (Test-Path $PaletteCache)) {
    $src = if (-not [string]::IsNullOrWhiteSpace($Ref)) { $Ref } else { $MiOriginal }
    if (-not (Test-Path $src)) { throw "MI qubit original not found: $src" }
    Copy-Item -LiteralPath $src -Destination $PaletteCache -Force
    Write-Host "seeded palette cache from: $src"
}

# ---------------------------------------------------------------- helpers

function Get-Tones {
    param([Parameter(Mandatory)]$Bitmap)
    $seen = @{}
    # Scans the FULL image, not just the first 16 rows. This is called on the 16x96 spritesheet, and limiting
    # it to one frame collected only that frame's tones -- so the orb's yellow family, which appears in later
    # frames, was missing from the map and the render loop then hit a null lookup.
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            # Stored as a PSCustomObject, not a hashtable: the collection step below reads .R/.G/.B, and
            # under Set-StrictMode a hashtable's .R lookup raises "The property 'R' cannot be found".
            $seen["$($c.R),$($c.G),$($c.B)"] = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
        }
    }
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($k in $seen.Keys) {
        $v = $seen[$k]
        $list.Add([pscustomobject]@{ R = $v.R; G = $v.G; B = $v.B
                                     Lum = ($v.R * 0.299 + $v.G * 0.587 + $v.B * 0.114) })
    }
    return @($list | Sort-Object -Property Lum)
}

<#
  Rank-map one source ramp onto one target ramp.

  The result values are PSCustomObjects rather than hashtables: the render loop reads .R/.G/.B, and under
  Set-StrictMode a hashtable's .R lookup raises "The property 'R' cannot be found".
#>
function New-BandMap {
    param($SourceRamp, $TargetRamp)
    $m = @{}
    for ($i = 0; $i -lt $SourceRamp.Count; $i++) {
        $rank = if ($SourceRamp.Count -gt 1) { $i / ($SourceRamp.Count - 1) } else { 0 }
        $ti = [int][math]::Round($rank * ($TargetRamp.Count - 1))
        if ($ti -ge $TargetRamp.Count) { $ti = $TargetRamp.Count - 1 }
        $t = $TargetRamp[$ti]
        $m["$($SourceRamp[$i].R),$($SourceRamp[$i].G),$($SourceRamp[$i].B)"] =
            [pscustomobject]@{ R = $t.R; G = $t.G; B = $t.B }
    }
    return $m
}

# ---------------------------------------------------------------- read sources

$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $ShapeSrc).Path)
if ($shape.Width -ne 16 -or $shape.Height -ne (16 * $FrameCount)) {
    $w = $shape.Width; $h = $shape.Height
    $shape.Dispose()
    throw "shape is ${w}x${h}, expected 16x$((16 * $FrameCount))"
}

$mi = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $PaletteCache).Path)
$miTones = Get-Tones -Bitmap $mi
$mi.Dispose()
if ($miTones.Count -lt 8) { $shape.Dispose(); throw "MI palette has too few tones ($($miTones.Count))" }

# Split MI's gradient into two halves at the median luminance, so the upper half covers bright violet
# through pale pink and the lower half covers dark purple through purple.
$miMid = $miTones[[int]($miTones.Count / 2)].Lum
$miLow  = @($miTones | Where-Object { $_.Lum -le $miMid })
$miHigh = @($miTones | Where-Object { $_.Lum -gt $miMid })
if ($miLow.Count -lt 2)  { $miLow  = @($miTones[0..([int]($miTones.Count / 2))]) }
if ($miHigh.Count -lt 2) { $miHigh = @($miTones[[int]($miTones.Count / 2)..($miTones.Count - 1)]) }

# Split the orb's tones into its green and yellow families.
#
# The two tests must together cover EVERY tone, with no gap and no overlap. A first attempt used
# (G > B + 20 AND |R - B| < 30) for green and (R > B + 40) for yellow, which left (141,204,105) -- a
# yellow-green transition tone -- in neither family, so it had no mapping and the render aborted.
#
# Green is now simply "not yellow": the families are complementary, which cannot leave a gap. Yellow is
# identified by red clearly leading blue, which (141,204,105) fails (R-B = 36) and so is correctly treated
# as a green.
$orbTones = Get-Tones -Bitmap $shape
$orbYellow = @($orbTones | Where-Object { $_.R -gt $_.B + 40 })
$orbGreen  = @($orbTones | Where-Object { -not ($_.R -gt $_.B + 40) })

if ($orbGreen.Count -lt 2 -or $orbYellow.Count -lt 2) {
    $shape.Dispose()
    throw "expected two orb families; found green=$($orbGreen.Count) yellow=$($orbYellow.Count)"
}

$greenMap  = New-BandMap -SourceRamp $orbGreen  -TargetRamp $miLow
$yellowMap = New-BandMap -SourceRamp $orbYellow -TargetRamp $miHigh

$toneMap = @{}
foreach ($k in $greenMap.Keys)  { $toneMap[$k] = $greenMap[$k] }
foreach ($k in $yellowMap.Keys) { $toneMap[$k] = $yellowMap[$k] }

Write-Host "shape        : gtceu:data_orb (16x$($FrameCount * 16), $FrameCount frames)"
Write-Host "palette      : MI qubit original ($($miTones.Count) tones, one gradient)"
Write-Host ''
Write-Host "orb green  ($($orbGreen.Count) tones, lum $([int]$orbGreen[0].Lum)..$([int]$orbGreen[-1].Lum)) -> MI low  ($($miLow.Count) tones, lum $([int]$miLow[0].Lum)..$([int]$miLow[-1].Lum))"
Write-Host "orb yellow ($($orbYellow.Count) tones, lum $([int]$orbYellow[0].Lum)..$([int]$orbYellow[-1].Lum)) -> MI high ($($miHigh.Count) tones, lum $([int]$miHigh[0].Lum)..$([int]$miHigh[-1].Lum))"
Write-Host ''

# Sanity: every orb tone must have a mapping.
$unmapped = @($orbTones | Where-Object { -not $toneMap.ContainsKey("$($_.R),$($_.G),$($_.B)") })
if ($unmapped.Count -gt 0) {
    $shape.Dispose()
    throw "$($unmapped.Count) orb tones have no mapping"
}

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $shape.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $f * 16 + $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }
            $t = $toneMap["$($c.R),$($c.G),$($c.B)"]
            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
        }
    }
}
$shape.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

$entries = foreach ($e in $Timeline) { "      { ""index"": $($e.Index), ""time"": $($e.Time) }" }
$meta = @"
{
    "animation": {
      "frametime": 1,
      "frames": [
$($entries -join ",`n")
      ]
    }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host "wrote qubit.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
