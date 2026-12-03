# Animate the four Modern Industrialization pumps from GregTech base textures.
#
# Reverse-engineered from GregTech's own animated pump (gtceu:uiv_electric_pump) rather than
# guessed. That strip animates exactly SIX pixels: two diagonal runs of three sitting on the
# pump's inlet and outlet channels.
#
#   run A: (10,3) -> (11,4) -> (12,5)     flows right-to-left  (outlet)
#   run B: ( 3,10) -> ( 4,11) -> ( 5,12)  flows left-to-right  (inlet)
#
# The motion is a travelling wave, NOT a rotation. Each run carries one pulse that
#   * enters at one end,
#   * advances one pixel per frame along the run,
#   * leaves at the other end,
#   * trails a three-step decaying tail behind it,
#   * and rests for a frame before repeating.
#
# uiv's measured pulse, as departure from the resting level of 127:
#
#   f0 : [   0    0    0]      rest
#   f1 : [   0    0  128]      head enters at pos 2
#   f2 : [   0  128   64]      head at pos 1, tail 64 behind it
#   f3 : [ 128   64   32]      head at pos 0, tail 64, 32
#   f4 : [  64   32    0]      head has left the run
#   f5 : [  32    0    0]      tail finishing
#
# Two details matter and are easy to get wrong:
#   * the decay is a halving ramp (128 -> 64 -> 32 -> 0), which is what gives the soft
#     fade-in / fade-out instead of a hard blink;
#   * the pulse crosses the run exactly ONCE per cycle. Wrapping it every (run length) frames
#     instead makes it complete two crossings in the same six frames, i.e. exactly twice too
#     fast.
#
# The lv/mv/hv/ev base pumps carry no indicator pixels at all -- GregTech only added that
# element to the higher tiers -- so the indicator is introduced here in each tier's own accent
# colour, keeping it consistent with the artwork it sits on.
#
# This script touches ONLY these four items. Nothing else in the pack is modified.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/animate-pumps.ps1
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

$ItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$GtItem  = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/item'

if (-not (Test-Path $ItemDir)) { throw "Item dir not found: $ItemDir" }
if (-not (Test-Path $GtItem))  { throw "GregTech item textures not found: $GtItem" }

# ---------------------------------------------------------------- the four targets

$Pumps = [ordered]@{
    'pump'                = 'lv_electric_pump'
    'large_pump'          = 'mv_electric_pump'
    'advanced_pump'       = 'hv_electric_pump'
    'large_advanced_pump' = 'ev_electric_pump'
}

# Indicator geometry, taken from gtceu:uiv_electric_pump. The base lv/mv/hv/ev silhouettes
# match uiv's on 242 of 256 pixels and all six positions are opaque on every target, so the
# coordinates transfer directly.
$RunA = @(@(10, 3), @(11, 4), @(12, 5))   # outlet: flows right-to-left
$RunB = @(@(3, 10), @(4, 11), @(5, 12))   # inlet:  flows left-to-right

$FrameCount = 6      # matches uiv
$FrameTime  = 2      # matches uiv; 6 frames * 2 = 12 ticks per cycle

# Pulse weights, transcribed directly from gtceu:uiv_electric_pump's measured frames.
#
# Deriving these from a formula proved error-prone -- the head, its decay tail and the rest
# frame interact in a way that is easy to get subtly wrong, and earlier attempts produced a
# cycle that ran twice as fast as uiv's. The table is only RunLength x Frames entries, so it is
# simply written down.
#
# uiv's measurements for a three-step run, as departure from the resting level of 127:
#
#     frame  index0  index1  index2
#       0       0       0       0     rest
#       1       0       0     128     head reaches the far end
#       2       0     128      64     one step in, tail behind
#       3     128      64      32     at the entry end
#       4      64      32       0     head has left the run
#       5      32       0       0     tail finishing
#
# Normalised by the head value of 128 -> 1.0:
$PulseTable = @(
    @(0.00, 0.00, 0.00),
    @(0.00, 0.00, 1.00),
    @(0.00, 1.00, 0.50),
    @(1.00, 0.50, 0.25),
    @(0.50, 0.25, 0.00),
    @(0.25, 0.00, 0.00)
)

# ---------------------------------------------------------------- helpers

<#
  Pick the indicator colour for a tier.

  uiv signals flow with pure red (255,0,0). The lv/mv/hv/ev pumps are not red-themed, so the
  strongest accent already present in the texture is used instead, which keeps the indicator
  consistent with the artwork it sits on. Falls back to the brightest pixel if a tier has no
  chromatic accent at all.
#>
function Get-IndicatorColor {
    param([Parameter(Mandatory)]$Bitmap)

    $best = $null
    $bestScore = -1
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $maxc = [math]::Max($c.R, [math]::Max($c.G, $c.B))
            $minc = [math]::Min($c.R, [math]::Min($c.G, $c.B))
            $chroma = $maxc - $minc
            if ($chroma -lt 18) { continue }
            $score = $chroma + $maxc * 0.2
            if ($score -gt $bestScore) { $bestScore = $score; $best = $c }
        }
    }
    if ($best) { return @{ R = $best.R; G = $best.G; B = $best.B } }

    $bR = 0; $bG = 0; $bB = 0; $bV = -1
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $v = ($c.R + $c.G + $c.B) / 3
            if ($v -gt $bV) { $bV = $v; $bR = $c.R; $bG = $c.G; $bB = $c.B }
        }
    }
    return @{ R = $bR; G = $bG; B = $bB }
}

function Get-RunBaseLuminance {
    <# Mean luminance of the pixels the indicator runs replace. The pulse must be brighter
       than this, or it reads as dimming instead of a flash. #>
    param([Parameter(Mandatory)]$Bitmap)

    $sum = 0.0; $n = 0
    foreach ($run in @($RunA, $RunB)) {
        foreach ($pt in $run) {
            $c = $Bitmap.GetPixel($pt[0], $pt[1])
            if ($c.A -le 16) { continue }
            $sum += $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
            $n++
        }
    }
    if ($n -eq 0) { return 170 }
    return [int]($sum / $n)
}

<#
  Strengthen a colour so the pulse reads against the casing.

  uiv's indicator is unambiguous: its head goes (127,0,0) -> (255,0,0), i.e. BRIGHTER than the
  resting pixel on every channel. A pale tier accent cannot do that -- lv's (201,150,101) is
  darker than the grey casing in G and B, so blending towards it makes those channels dip and
  the pulse reads as a dimming rather than a flash.

  So the accent's hue is kept but its luminance is pushed well above the surface it sits on.
  The result stays recognisably gold / blue / violet, while guaranteeing the head brightens.
#>
function Get-PunchyColor {
    param(
        [Parameter(Mandatory)]$Color,
        [int]$BaseLum = 170
    )

    $r = [double]$Color.R; $g = [double]$Color.G; $b = [double]$Color.B
    $maxc = [math]::Max($r, [math]::Max($g, $b))
    if ($maxc -le 0) { return @{ R = 255; G = 255; B = 255 } }

    # Normalise so the hue is preserved but the strongest channel saturates.
    $k = 255.0 / $maxc
    $nr = [math]::Min(255, $r * $k)
    $ng = [math]::Min(255, $g * $k)
    $nb = [math]::Min(255, $b * $k)

    # Lift until every channel is at least as bright as the base, and the luminance is
    # meaningfully higher. Lifting uniformly keeps the hue intact.
    $lift = $BaseLum - [math]::Min($nr, [math]::Min($ng, $nb)) + 30
    if ($lift -gt 0) {
        $nr = [math]::Min(255, $nr + $lift)
        $ng = [math]::Min(255, $ng + $lift)
        $nb = [math]::Min(255, $nb + $lift)
    }
    return @{ R = [int]$nr; G = [int]$ng; B = [int]$nb }
}

<#
  Return the pulse weights for one run on one frame.

  The table above is indexed by array position, so the only per-run adjustment is direction:
  run A flows the opposite way to how it is stored, so its weights are mirrored.
#>
function Get-RunPulse {
    param(
        [Parameter(Mandatory)][int]$RunLength,
        [Parameter(Mandatory)][int]$Frame,
        [Parameter(Mandatory)][bool]$Forward
    )

    $row = $PulseTable[$Frame % $PulseTable.Count]
    $weights = New-Object 'double[]' $RunLength

    for ($i = 0; $i -lt $RunLength; $i++) {
        $src = if ($Forward) { $i } else { $RunLength - 1 - $i }
        $weights[$i] = if ($src -lt $row.Count) { $row[$src] } else { 0.0 }
    }
    return $weights
}

<#
  Build the animated strip.
#>
function New-AnimatedPump {
    param(
        [Parameter(Mandatory)][string]$GtBase,
        [Parameter(Mandatory)][string]$OutPath,
        [Parameter(Mandatory)][int]$Frames
    )

    $size = 16
    $src = [System.Drawing.Bitmap]::FromFile($GtBase)
    $col = Get-IndicatorColor -Bitmap $src
    # Lift relative to the pixels the indicator actually replaces, so the head is guaranteed to
    # brighten there rather than dim.
    $baseLum = Get-RunBaseLuminance -Bitmap $src
    $punch = Get-PunchyColor -Color $col -BaseLum $baseLum

    $bmp = New-Object System.Drawing.Bitmap $size, ($size * $Frames), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    $pulseA = @{}
    $pulseB = @{}
    for ($f = 0; $f -lt $Frames; $f++) {
        # The table is written so that frame 1 lights the LAST index and the head then walks
        # down to index 0.
        #
        # Run A matches that directly: its fluid reaches (12,5) -- the last index -- first.
        # Run B runs the other way: it lights (3,10), index 0, first, so its row is mirrored.
        $pulseA[$f] = Get-RunPulse -RunLength $RunA.Count -Frame $f -Forward $true
        $pulseB[$f] = Get-RunPulse -RunLength $RunB.Count -Frame $f -Forward $false
    }

    for ($f = 0; $f -lt $Frames; $f++) {
        $baseY = $f * $size

        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $c = $src.GetPixel($x, $y)
                $r = $c.R; $g = $c.G; $b = $c.B

                $w = -1.0
                for ($i = 0; $i -lt $RunA.Count; $i++) {
                    if ($RunA[$i][0] -eq $x -and $RunA[$i][1] -eq $y) { $w = $pulseA[$f][$i]; break }
                }
                if ($w -lt 0) {
                    for ($i = 0; $i -lt $RunB.Count; $i++) {
                        if ($RunB[$i][0] -eq $x -and $RunB[$i][1] -eq $y) { $w = $pulseB[$f][$i]; break }
                    }
                }

                if ($w -ge 0) {
                    # Blend towards the indicator colour by the pulse weight. The halving ramp
                    # makes the approach to full brightness and the retreat from it gradual --
                    # that is the fade-in / fade-out.
                    $r = [int]($c.R * (1 - $w) + $punch.R * $w)
                    $g = [int]($c.G * (1 - $w) + $punch.G * $w)
                    $b = [int]($c.B * (1 - $w) + $punch.B * $w)
                }

                $bmp.SetPixel($x, $baseY + $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
            }
        }
    }

    $dir = Split-Path -Parent $OutPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $src.Dispose()
}

function Write-AnimationMeta {
    param(
        [Parameter(Mandatory)][string]$PngPath,
        [Parameter(Mandatory)][int]$FrameTime
    )
    $meta = @"
{
  "animation": {
    "frametime": $FrameTime
  }
}
"@
    [System.IO.File]::WriteAllText("$PngPath.mcmeta", $meta)
}

# ---------------------------------------------------------------- plan

$plan = New-Object System.Collections.Generic.List[object]
foreach ($mi in $Pumps.Keys) {
    $gtRel = $Pumps[$mi]
    $gtPath = Join-Path $GtItem "$gtRel.png"
    $miPath = Join-Path $ItemDir "$mi.png"

    if (-not (Test-Path $gtPath)) { Write-Warning "missing GT source: $gtRel.png"; continue }
    if (-not (Test-Path $miPath)) { Write-Warning "missing MI target: $mi.png"; continue }

    $probe = [System.Drawing.Bitmap]::FromFile($gtPath)
    $col = Get-IndicatorColor -Bitmap $probe
    $punch = Get-PunchyColor -Color $col -BaseLum (Get-RunBaseLuminance -Bitmap $probe)

    $missing = @()
    foreach ($run in @($RunA, $RunB)) {
        foreach ($pt in $run) {
            if ($probe.GetPixel($pt[0], $pt[1]).A -le 16) { $missing += "($($pt[0]),$($pt[1]))" }
        }
    }
    $probe.Dispose()

    $plan.Add([pscustomobject]@{
        Mi      = $mi
        GtRel   = $gtRel
        GtPath  = $gtPath
        MiPath  = $miPath
        Accent  = "($($col.R),$($col.G),$($col.B))"
        Punch   = "($($punch.R),$($punch.G),$($punch.B))"
        Missing = ($missing -join ' ')
    })
}

Write-Host "pumps to animate  : $($plan.Count)"
Write-Host "frames            : $FrameCount (frametime $FrameTime), matching gtceu:uiv_electric_pump"
Write-Host "indicator runs    : A=(10,3)->(11,4)->(12,5) flows right-to-left"
Write-Host "                    B=(3,10)->(4,11)->(5,12) flows left-to-right"
Write-Host 'decay ramp        : 1.0 -> 0.5 -> 0.25 -> 0 (halving, matching uiv 128/64/32/0)'
Write-Host ''
foreach ($p in $plan) {
    $flag = if ($p.Missing) { "  MISSING POSITIONS: $($p.Missing)" } else { '' }
    Write-Host ("  {0,-24} <- gtceu:{1,-22} accent {2} -> punched {3}{4}" -f $p.Mi, $p.GtRel, $p.Accent, $p.Punch, $flag)
}
Write-Host ''

if ($WhatIf) {
    Write-Host 'Set -WhatIf was given; nothing was written.'
    exit 0
}

# ---------------------------------------------------------------- write

foreach ($p in $plan) {
    if ($p.Missing) { throw "indicator positions missing on $($p.Mi): $($p.Missing)" }
    New-AnimatedPump -GtBase $p.GtPath -OutPath $p.MiPath -Frames $FrameCount
    Write-AnimationMeta -PngPath $p.MiPath -FrameTime $FrameTime
    Write-Host "  wrote $($p.Mi).png ($FrameCount frames) + .mcmeta"
}

Write-Host ''
Write-Host 'Done.'
