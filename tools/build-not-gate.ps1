# Build not_gate from advanced_smd_inductor, using a USER-EDITED reference frame.
#
# The reference frame is taken from frame 0 of the user's own edit, and every other frame reproduces it
# exactly -- same shell, same pins, same centre colours -- differing only in the centre's breathing.
#
# How this differs from the earlier approach: previously the colours were DERIVED from rules in this
# script (brown -> stainless ramp, purple -> deep blue, neutrals -> blue ramp), and when the user hand-tuned
# frame 0 those derived colours overwrote the edit. Now frame 0 is the SOURCE OF TRUTH and is read back
# rather than recomputed, so a hand edit survives.
#
# The reference is read from a snapshot, not from the pack file that this script overwrites. Reading the
# target would make a second run treat the first run's output as the reference.
#
# What frame 0 contains, measured:
#   * pins -- three graded blues on the neutral source tones:
#         (255,255,255) -> (150,225,255)  x2
#         (216,216,216) -> (92,200,255)   x5
#         (168,168,168) -> (40,96,150)    x4
#     plus two cells the user promoted FROM the brown shell INTO the pin:
#         (12,4) -> (40,96,150)   dark pin step
#         (13,5) -> (150,225,255) bright pin step
#   * centre -- layered blues and greys rather than one flat colour:
#         (150,28,191) -> (11,25,62) x11, (103,112,119) x1
#         (206,50,234) -> (124,135,143) x5, (13,28,70) x4, (103,112,119) x1
#   * shell -- a graded stainless ramp.
#
# Only the centre breathes. Those cells are the ones whose frame-0 colour is a blue with a clear blue lead
# over green, which selects exactly the layered centre blues.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-not-gate.ps1
#   ... -WhatIf     report the plan without writing
#   ... -Re snapshot "<path>"   use a different reference image

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$RefImage = '',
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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$Target  = Join-Path $ItemDir 'not_gate.png'
$Snapshot = Join-Path $PSScriptRoot '_ref_not_gate_frame0.png'

if (-not (Test-Path $Target)) { throw "target not found: $Target" }

# The reference frame. Priority: an explicit -Ref, then the in-repo snapshot.
$refPath = $RefImage
if ([string]::IsNullOrWhiteSpace($refPath)) { $refPath = $Snapshot }
if (-not (Test-Path $refPath)) {
    throw "reference frame not found: $refPath`nSave the edited frame 0 as tools/_ref_not_gate_frame0.png"
}

$FrameCount = 12
$FrameTime  = 4

# Breathing amplitude.
#
# Frame 0 is the user's reference and must stay at rest, so the cycle runs 0 -> peak -> 0 and the centre is
# only ever brightened relative to the reference (see the render loop). At 0.45 the swing measured 33 -> 47,
# which the user found too subtle; 0.95 roughly doubles the peak.
$GlowBoost = 0.95

# ---------------------------------------------------------------- read the reference

# Explicit [System.Drawing.Bitmap] cast: under Set-StrictMode, accessing .Width on the plain
# Image that FromFile returns raises "The property 'Width' cannot be found on this object".
$refImg = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $refPath).Path)
if ($refImg.Width -ne 16 -or $refImg.Height -lt 16) {
    $w = $refImg.Width; $h = $refImg.Height
    $refImg.Dispose()
    throw "reference is ${w}x${h}; expected at least 16x16 with frame 0 at the top"
}

Write-Host "reference: $refPath"
Write-Host ''

# ---------------------------------------------------------------- classify

<#
  A breathing cell is one of the DARK blue tones the user drew in the centre.

  The blue tones in the reference separate cleanly by brightness:

      centre   (11,25,62) x11, (13,28,70) x4      luminance 25 and 31
      pins     (40,96,150) x5, (92,200,255) x5,
               (150,225,255) x3                    luminance 93, 191, 207

  A blue-lead-over-green test does NOT separate them: the dark pin tone (40,96,150) has the widest
  blue-over-green margin on the whole texture (54), so it was swept into the centre along with the two
  cells the user promoted into the pin at (12,4) and (13,5). Testing on LUMINANCE instead leaves a wide gap
  between the centre (<= 31) and every pin tone (>= 93).
#>
$CentreMaxLum = 70.0

$centreCells = @{}
$pinCells = @{}
$shellCells = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $refImg.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $key = "$x,$y"
        $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        $isBlue = ($c.B -gt $c.R) -and (($c.B - $c.G) -gt 20)
        if ($isBlue -and $lum -le $CentreMaxLum) { $centreCells[$key] = $true; continue }
        $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
        $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
        if (($mx - $mn) -le 14) { $shellCells[$key] = $true; continue }
        $pinCells[$key] = $true
    }
}

Write-Host "centre cells (breathe) : $($centreCells.Count)"
Write-Host "pin cells    (static)  : $($pinCells.Count)"
Write-Host "shell cells  (static)  : $($shellCells.Count)"
Write-Host ''

$sample = @($centreCells.Keys | Sort-Object | Select-Object -First 8) -join ' '
Write-Host "centre sample: $sample"
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $refImg.Dispose()
    exit 0
}

# ---------------------------------------------------------------- render

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($f = 0; $f -lt $FrameCount; $f++) {
    # Raised cosine over the cycle, remapped so it runs 0 -> 1 -> 0.
    #
    # Frame 0 must be a byte-for-byte copy of the reference, so the breath has to be exactly zero there.
    # The earlier form ($GlowBoost * s - $DimAmount * (1 - s)) is -0.35 at frame 0, which dimmed the
    # reference frame's centre to 65% and broke the match. Applying the dim relative to the midpoint
    # instead keeps frame 0 at rest while still letting the centre dip below its reference colour on the
    # way down.
    $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
    $k = $GlowBoost * $s

    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $refImg.GetPixel($x, $y)
            if ($c.A -le 16) {
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                continue
            }

            if (-not $centreCells.ContainsKey("$x,$y")) {
                # Shell and pins: the reference colours, verbatim, in every frame.
                $bmp.SetPixel($x, $f * 16 + $y, $c)
                continue
            }

            # Centre: scale the reference colour, so the layering the user drew is preserved and only the
            # overall brightness breathes.
            $scale = 1.0 + $k
            $r = $c.R * $scale
            $g = $c.G * $scale
            $b = $c.B * $scale
            $mx = [math]::Max($r, [math]::Max($g, $b))
            if ($mx -gt 255) { $sh = 255.0 / $mx; $r *= $sh; $g *= $sh; $b *= $sh }
            if ($r -lt 0) { $r = 0 }; if ($g -lt 0) { $g = 0 }; if ($b -lt 0) { $b = 0 }
            $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
        }
    }
}
$refImg.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

$meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host "wrote not_gate.png ($FrameCount frames) + .mcmeta"
Write-Host 'Done.'
