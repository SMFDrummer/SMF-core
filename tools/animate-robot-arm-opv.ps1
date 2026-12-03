# Build modern_industrialization:robot_arm as a 2-frame tint pulse, matching gtceu:opv_robot_arm.
#
# Requested: the same animation treatment GregTech uses for its higher-tier robot arms.
#
# What `gtceu:opv_robot_arm` actually does (decoded, not guessed):
#   * it is a 16x32 strip: TWO frames only;
#   * its .mcmeta is:
#         { "animation": { "interpolate": true, "frametime": 20, "frames": [0, 0, 1, 1] } }
#   * the two frames have an IDENTICAL silhouette -- every one of the 145 differing pixels differs
#     only in colour, so this is not a shape animation;
#   * the colour change is a per-channel MULTIPLIER applied to every tone at once. Measured across
#     all six of opv's tones the ratios are near-constant:
#
#         red   x ~0.80
#         green x ~0.86 (0.87-0.94)
#         blue  x ~1.06 (1.05-1.06)
#
#     so frame 1 is frame 0 pushed slightly cooler and darker. With `interpolate: true` Minecraft
#     blends the two, which produces the slow shimmer the higher-tier arms have.
#
# This script applies that same model to the lv arm: copy the base art as frame 0, then produce frame
# 1 by multiplying each channel, and write opv's exact .mcmeta.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-robot-arm-opv.ps1
#   ... -WhatIf     report the plan without writing

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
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

$GtSource = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/lv_robot_arm.png'
$Target   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/robot_arm.png'

if (-not (Test-Path $GtSource)) { throw "source not found: $GtSource" }
if (-not (Test-Path $Target))   { throw "target not found: $Target" }

# The tint multipliers, taken from the measured opv tone mapping.
$TintR = 0.80
$TintG = 0.86
$TintB = 1.06

$FrameCount = 2

# ---------------------------------------------------------------- build

$src = [System.Drawing.Bitmap]::FromFile($GtSource)
if ($src.Width -ne 16 -or $src.Height -ne 16) { throw "source is $($src.Width)x$($src.Height), expected 16x16" }

$bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

# Frame 0: the art unchanged.
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
    }
}

# Frame 1: the same art with every channel multiplied.
$changed = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $src.GetPixel($x, $y)
        if ($c.A -le 16) {
            $bmp.SetPixel($x, 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            continue
        }
        $r = [math]::Max(0, [math]::Min(255, [int][math]::Round($c.R * $TintR)))
        $g = [math]::Max(0, [math]::Min(255, [int][math]::Round($c.G * $TintG)))
        $b = [math]::Max(0, [math]::Min(255, [int][math]::Round($c.B * $TintB)))
        if ($r -ne $c.R -or $g -ne $c.G -or $b -ne $c.B) { $changed++ }
        $bmp.SetPixel($x, 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
    }
}

$src.Dispose()

Write-Host "source    : gtceu:lv_robot_arm.png (16x16)"
Write-Host "model     : gtceu:opv_robot_arm  (2 frames, interpolate, tint shift)"
Write-Host "tint      : R x$TintR  G x$TintG  B x$TintB"
Write-Host "frame 1   : $changed of 256 pixels recoloured"
Write-Host ""

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    $bmp.Dispose()
    exit 0
}

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force
# opv's mcmeta, reproduced exactly: interpolation on, long frame time, and the frame order [0,0,1,1]
# so each pose is held twice, which is what makes the pulse slow.
$meta = @"
{
  "animation": {
    "interpolate": true,
    "frametime": 20,
    "frames": [
      0,
      0,
      1,
      1
    ]
  }
}
"@
[System.IO.File]::WriteAllText("$Target.mcmeta", $meta)

Write-Host "wrote robot_arm.png ($FrameCount frames) + .mcmeta (opv-style)"
Write-Host 'Done.'
