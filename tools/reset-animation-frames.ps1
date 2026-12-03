# Reset every frame of an animated texture strip to the untouched base art.
#
# Purpose: hand the strip over for manual frame-by-frame editing. The file keeps its animated layout
# (a vertical strip plus its .mcmeta), but every frame starts from the same clean base image, so the
# frames can be edited one at a time without any generated animation baked in.
#
# The strip being reset is `robot_arm.png`, whose base art is `gtceu:lv_robot_arm`.
#
# The .mcmeta is deliberately KEPT, so the file stays a valid animated texture throughout editing.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/reset-animation-frames.ps1
#   ... -WhatIf     report the plan without writing
#   ... -Name piston      reset a different item instead

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Name = 'robot_arm',
    [string]$GtBase = 'lv_robot_arm',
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

$Target = Join-Path $RepoRoot "run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item/$Name.png"
$Base   = Join-Path $RepoRoot ".refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item/$GtBase.png"

if (-not (Test-Path $Target)) { throw "target not found: $Target" }
if (-not (Test-Path $Base))   { throw "base art not found: $Base" }

$cur = [System.Drawing.Bitmap]::FromFile($Target)
if ($cur.Width -ne 16 -or ($cur.Height % 16) -ne 0) {
    $h = $cur.Height; $w = $cur.Width
    $cur.Dispose()
    throw "target is ${w}x${h}; expected a 16-wide vertical strip"
}
$frames = [int]($cur.Height / 16)
$cur.Dispose()

$src = [System.Drawing.Bitmap]::FromFile($Base)
if ($src.Width -ne 16 -or $src.Height -ne 16) {
    $h2 = $src.Height; $w2 = $src.Width
    $src.Dispose()
    throw "base art is ${w2}x${h2}; expected 16x16"
}

Write-Host "target   : $Name.png  ($frames frames, 16x$($frames * 16))"
Write-Host "base art : gtceu:$GtBase.png"
Write-Host "mcmeta   : $(if (Test-Path "$Target.mcmeta") { 'kept as-is' } else { 'none present' })"
Write-Host ''

if ($WhatIf) {
    Write-Host "Set -WhatIf was given; nothing was written. Would reset all $frames frames to the base art."
    $src.Dispose()
    exit 0
}

# Rebuild the strip with every frame identical to the base.
$bmp = New-Object System.Drawing.Bitmap 16, (16 * $frames), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $frames; $f++) {
    $baseY = $f * 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $src.GetPixel($x, $y)
            $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
        }
    }
}
$src.Dispose()

$tmp = "$Target.new"
$bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Move-Item -LiteralPath $tmp -Destination $Target -Force

Write-Host "reset $frames frames to the initial state (no animation baked in)"
Write-Host 'Done.'
