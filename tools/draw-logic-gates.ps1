# Draw the three logic gates by porting GregTech's advanced SMD parts.
#
#     and_gate  <- gtceu:advanced_smd_transistor, animated stripes GREEN
#     or_gate   <- gtceu:advanced_smd_transistor, animated stripes RED
#     not_gate  <- gtceu:advanced_smd_inductor,  pins blue in graded steps, shell stainless grey,
#                                                centre deep blue with a gentle breath
#
# --------------------------------------------------------------------------- shared approach
#
# Animated stripes and NOT's parts are RECOLOURED, not tinted.
#
# Blending towards a target colour keeps a residue of the source hue, and the source here is GregTech's
# cool blue-grey (153,191,217). At 70% blend, 30% of that blue survived: AND's green came out (57,128,83),
# where blue at 83 keeps it grey-green rather than green, and OR's red came out (132,67,70), where blue at
# 70 nearly equals green at 67, so the red read as if it had blue mixed in.
#
# So each cell's LUMINANCE is read from the source and a fresh colour is BUILT from the target hue at that
# luminance. Nothing of the original hue carries over, which is what makes the green and red pure.
#
# --------------------------------------------------------------------------- AND / OR layout
#
# advanced_smd_transistor carries the same eleven-cell bright structure as smd_transistor, in five parts:
#
#     part 1  (4,3)                    top-left dot         STATIC, GregTech colours kept
#     part 2  (5,5) (6,6) (7,7)        left diagonal        ANIMATED, recoloured
#     part 3  (9,4) (10,5) (11,6)      right diagonal       ANIMATED, recoloured
#     part 4  (8,10)                   lower-left           STATIC, GregTech colours kept
#     part 5  (12,8) (13,9) (9,11)     bottom-right         STATIC, GregTech colours kept
#
# The two diagonals breathe in antiphase via a raised cosine, as in op_amp.
#
# --------------------------------------------------------------------------- NOT layout
#
# advanced_smd_inductor's cells fall into three groups:
#
#     pins    the neutral greys and whites, 11 cells -- becoming blue, held STATIC
#     centre  the purple tones, 22 cells -- becoming deep blue, breathing
#     shell   the brown tones -- becoming stainless grey
#
# The pins are mapped through a four-step BLUE RAMP rather than painted one flat colour. The source pins
# carry three distinct brightness levels (255, 216, 168), and replacing them all with a single blue threw
# that highlight structure away, leaving the terminals flat. The ramp restores the graded highlights.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/draw-logic-gates.ps1
#   ... -WhatIf                report the plan without writing
#   ... -Name and_gate         only one gate

[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Name = '',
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

$FrameCount = 12
$FrameTime  = 4

# Breathing. The two gate stripes use the op_amp settings; NOT's centre uses a gentler boost, because at
# 0.80 the centre swung from 34 to 216 -- a factor of 6.4, which read as a hard blink rather than a breath.
$GlowBoost   = 0.80
$DimAmount   = 0.35
$CentreBoost = 0.45

$LeftStrip  = @('5,5', '6,6', '7,7')
$RightStrip = @('9,4', '10,5', '11,6')
$StaticParts = @('4,3', '8,10', '12,8', '13,9', '9,11')

# NOT's terminal ramp: four graded blues, so the pins keep their highlight steps.
$PinRamp = @(
    @{ R = 40;  G = 96;  B = 150 },   # deepest step
    @{ R = 62;  G = 140; B = 200 },
    @{ R = 92;  G = 200; B = 255 },   # the base blue
    @{ R = 150; G = 225; B = 255 }    # highlight
)

# NOT's shell ramp: stainless grey, taken from advanced_smd_transistor's own neutral tones so the gate
# matches the other two parts.
$SteelRamp = @(
    @{ R = 24;  G = 27;  B = 28 },
    @{ R = 45;  G = 50;  B = 53 },
    @{ R = 69;  G = 75;  B = 79 },
    @{ R = 103; G = 112; B = 119 },
    @{ R = 124; G = 135; B = 143 }
)

# --------------------------------------------------------------------------- helpers

<#
  Build a colour from a target hue at a given luminance.

  $HueR/G/B is the full-brightness form of the hue. The colour is scaled so its own luminance matches the
  requested value, which reproduces the source's shading in the new hue with no trace of the old one.
#>
function New-HuedColor {
    param([int]$HueR, [int]$HueG, [int]$HueB, [double]$Lum)
    $hueLum = $HueR * 0.299 + $HueG * 0.587 + $HueB * 0.114
    if ($hueLum -lt 1) { $hueLum = 1 }
    $k = $Lum / $hueLum
    $r = $HueR * $k
    $g = $HueG * $k
    $b = $HueB * $k
    # Clamp by scaling all three together, so the hue never shifts when a channel saturates.
    $mx = [math]::Max($r, [math]::Max($g, $b))
    if ($mx -gt 255) {
        $s = 255.0 / $mx
        $r *= $s; $g *= $s; $b *= $s
    }
    return @{ R = [int]$r; G = [int]$g; B = [int]$b }
}

<#
  Pick the ramp entry closest to a luminance.
#>
function Resolve-Steps {
    param($Ramp, [double]$Lum, [double]$Min, [double]$Max)
    $span = [math]::Max(1.0, ($Max - $Min))
    $t = ($Lum - $Min) / $span
    if ($t -lt 0) { $t = 0 }
    if ($t -gt 1) { $t = 1 }
    $idx = [int][math]::Round($t * ($Ramp.Count - 1))
    if ($idx -ge $Ramp.Count) { $idx = $Ramp.Count - 1 }
    return $Ramp[$idx]
}

function Save-Frames {
    param($Bmp, [string]$Path, [int]$Time)
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $Bmp.Dispose()
    Move-Item -LiteralPath $tmp -Destination $Path -Force
    $meta = @"
{
  "animation": {
    "frametime": $Time
  }
}
"@
    [System.IO.File]::WriteAllText("$Path.mcmeta", $meta)
}

# --------------------------------------------------------------------------- AND / OR

<#
  Build an animated gate from advanced_smd_transistor.

  The two diagonals are rebuilt in the target hue and breathe in antiphase; every other pixel is copied
  verbatim, so the three static parts keep GregTech's colours exactly.
#>
function Build-BistableGate {
    param(
        [string]$GateName,
        [int]$HueR, [int]$HueG, [int]$HueB,
        [switch]$WhatIf
    )

    $src = Join-Path $GtItem 'advanced_smd_transistor.png'
    $target = Join-Path $ItemDir "$GateName.png"
    if (-not (Test-Path $src)) { throw "source not found: $src" }
    if (-not (Test-Path $target)) { throw "target not found: $target" }

    $shape = [System.Drawing.Bitmap]::FromFile($src)

    # The luminance range of the animated cells, so the hue spans their own shading.
    $leftSet = @{};  foreach ($k in $LeftStrip)  { $leftSet[$k] = $true }
    $rightSet = @{}; foreach ($k in $RightStrip) { $rightSet[$k] = $true }

    $minL = 999.0; $maxL = -1.0
    foreach ($k in ($LeftStrip + $RightStrip)) {
        $q = $k -split ','
        $c = $shape.GetPixel([int]$q[0], [int]$q[1])
        $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
        if ($l -lt $minL) { $minL = $l }
        if ($l -gt $maxL) { $maxL = $l }
    }

    Write-Host "$GateName"
    Write-Host "  source : advanced_smd_transistor"
    Write-Host "  hue    : ($HueR,$HueG,$HueB) rebuilt from source luminance"
    Write-Host "  animated: $($LeftStrip -join ' ') | $($RightStrip -join ' ')"
    Write-Host "  static  : $($StaticParts -join ' ') (GregTech colours kept)"

    if ($WhatIf) { $shape.Dispose(); return }

    $bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    for ($f = 0; $f -lt $FrameCount; $f++) {
        $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
        $lWeight = $s
        $rWeight = 1.0 - $s

        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $shape.GetPixel($x, $y)
                if ($c.A -le 16) {
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }

                $key = "$x,$y"
                if (-not ($leftSet.ContainsKey($key) -or $rightSet.ContainsKey($key))) {
                    $bmp.SetPixel($x, $f * 16 + $y, $c)
                    continue
                }

                $weight = if ($leftSet.ContainsKey($key)) { $lWeight } else { $rWeight }

                # Rebuild in the target hue at the cell's own luminance.
                $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
                $col = New-HuedColor -HueR $HueR -HueG $HueG -HueB $HueB -Lum $lum

                # Breathe: scale the rebuilt colour, so brightening and dimming never reintroduce the
                # source hue.
                $k = $GlowBoost * $weight - $DimAmount * (1.0 - $weight)
                $scale = 1.0 + $k
                $r = $col.R * $scale
                $g = $col.G * $scale
                $b = $col.B * $scale
                $mx = [math]::Max($r, [math]::Max($g, $b))
                if ($mx -gt 255) {
                    $sh = 255.0 / $mx
                    $r *= $sh; $g *= $sh; $b *= $sh
                }
                if ($r -lt 0) { $r = 0 }; if ($g -lt 0) { $g = 0 }; if ($b -lt 0) { $b = 0 }

                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
            }
        }
    }
    $shape.Dispose()
    Save-Frames -Bmp $bmp -Path $target -Time $FrameTime
    Write-Host "  wrote $GateName.png ($FrameCount frames)"
}

# --------------------------------------------------------------------------- NOT

function Build-InvertingGate {
    param([switch]$WhatIf)

    $src = Join-Path $GtItem 'advanced_smd_inductor.png'
    $target = Join-Path $ItemDir 'not_gate.png'
    if (-not (Test-Path $src)) { throw "source not found: $src" }
    if (-not (Test-Path $target)) { throw "target not found: $target" }

    $shape = [System.Drawing.Bitmap]::FromFile($src)

    $pinCells = @{}
    $centreCells = @{}
    $shellCells = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = $shape.GetPixel($x, $y)
            if ($c.A -le 16) { continue }
            $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
            $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
            $key = "$x,$y"
            if (($mx - $mn) -eq 0) { $pinCells[$key] = $true; continue }
            if ($c.B -gt $c.R -and $c.B -gt $c.G -and ($c.B - $c.G) -gt 60) { $centreCells[$key] = $true; continue }
            $shellCells[$key] = $true
        }
    }

    # Luminance ranges per group, so each ramp spans its own group's shading.
    function Get-GroupRange {
        param($Set)
        $mn = 999.0; $mx = -1.0
        foreach ($k in $Set.Keys) {
            $q = $k -split ','
            $c = $shape.GetPixel([int]$q[0], [int]$q[1])
            $l = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114
            if ($l -lt $mn) { $mn = $l }
            if ($l -gt $mx) { $mx = $l }
        }
        return @{ Min = $mn; Max = $mx }
    }
    $pinRange = Get-GroupRange -Set $pinCells
    $shellRange = Get-GroupRange -Set $shellCells

    Write-Host 'not_gate'
    Write-Host '  source : advanced_smd_inductor'
    Write-Host "  pins   : $($pinCells.Count) cells -> graded blue ramp ($($PinRamp.Count) steps), static"
    Write-Host "  centre : $($centreCells.Count) cells -> deep blue, gentle breath (boost $CentreBoost)"
    Write-Host "  shell  : $($shellCells.Count) cells -> stainless grey ramp ($($SteelRamp.Count) steps)"

    if ($WhatIf) { $shape.Dispose(); return }

    $bmp = New-Object System.Drawing.Bitmap 16, (16 * $FrameCount), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $deepBlue = @{ R = 22; G = 48; B = 120 }

    for ($f = 0; $f -lt $FrameCount; $f++) {
        $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
        $k = $CentreBoost * $s - $DimAmount * (1.0 - $s)

        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $c = $shape.GetPixel($x, $y)
                if ($c.A -le 16) {
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    continue
                }

                $key = "$x,$y"
                $lum = $c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114

                if ($pinCells.ContainsKey($key)) {
                    # Stepped blue: pick the ramp entry matching this pin's brightness, so the source's
                    # 255 / 216 / 168 levels survive as graded highlights instead of one flat colour.
                    $t = Resolve-Steps -Ramp $PinRamp -Lum $lum -Min $pinRange.Min -Max $pinRange.Max
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
                    continue
                }

                if ($centreCells.ContainsKey($key)) {
                    # Deep blue, scaled by the cell's own relative brightness then breathed.
                    $rel = [math]::Min(1.0, $lum / 155.0)
                    $base = 0.55 + 0.45 * $rel
                    $r = $deepBlue.R * $base
                    $g = $deepBlue.G * $base
                    $b = $deepBlue.B * $base
                    $scale = 1.0 + $k
                    $r *= $scale; $g *= $scale; $b *= $scale
                    $mx = [math]::Max($r, [math]::Max($g, $b))
                    if ($mx -gt 255) { $sh = 255.0 / $mx; $r *= $sh; $g *= $sh; $b *= $sh }
                    if ($r -lt 0) { $r = 0 }; if ($g -lt 0) { $g = 0 }; if ($b -lt 0) { $b = 0 }
                    $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, [int]$r, [int]$g, [int]$b))
                    continue
                }

                # Shell: brown -> stainless grey, keeping the source's shading.
                $t = Resolve-Steps -Ramp $SteelRamp -Lum $lum -Min $shellRange.Min -Max $shellRange.Max
                $bmp.SetPixel($x, $f * 16 + $y, [System.Drawing.Color]::FromArgb($c.A, $t.R, $t.G, $t.B))
            }
        }
    }
    $shape.Dispose()
    Save-Frames -Bmp $bmp -Path $target -Time $FrameTime
    Write-Host '  wrote not_gate.png'
}

# --------------------------------------------------------------------------- run

$Gates = [ordered]@{
    'and_gate' = 'bistable-green'
    'or_gate'  = 'bistable-red'
    'not_gate' = 'inverting'
}

$targets = if ($Name) { @($Name) } else { @($Gates.Keys) }

foreach ($g in $targets) {
    if (-not $Gates.Contains($g)) { throw "unknown gate '$g'" }
    switch ($g) {
        'and_gate' { Build-BistableGate -GateName 'and_gate' -HueR 52  -HueG 210 -HueB 86  -WhatIf:$WhatIf }
        'or_gate'  { Build-BistableGate -GateName 'or_gate'  -HueR 235 -HueG 62  -HueB 52  -WhatIf:$WhatIf }
        'not_gate' { Build-InvertingGate -WhatIf:$WhatIf }
    }
    Write-Host ''
}

Write-Host 'Done.'
