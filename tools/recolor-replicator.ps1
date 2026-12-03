# Recolours the replicator's front panel and lifts the frame rate of both of its states.
#
# Input is what tools/build-machine-skins.ps1 writes for 'replicator':
#   overlay_front.png         16x64  4 frames  (GregTech's network switch idle panel)
#   overlay_front_active.png  16x80  5 frames  (the same panel while the machine runs)
#
# Two things happen here, and only here, because neither fits the generic table in the skins tool:
#
#   1. The running panel turns UU-matter pink. Every pixel that is not black keeps its own value
#      (brightness) but is rotated to hue 315 with full saturation - that is the colour of
#      modern_industrialization:uu_matter_still.png (165,0,123 .. 254,0,190, G always 0). Keeping the
#      value means the cells, the frame and the highlights all survive; only the hue changes.
#
#   2. Both states get twice as many frames (a halfway frame between each pair) and a shorter
#      frametime, so playback is both smoother and faster. The halfway frame never blends into a
#      black pixel: 188 of the 256 pixels are pure black, and mixing those with pink would smear a
#      halo around the panel, so a pair that touches black takes the non-black sample instead.
#
# Output: the same two files plus one .mcmeta each, written back over the skins tool's output.

param(
    [switch] $WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$Assets     = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization'
$FaceDir    = Join-Path $Assets 'textures/block/machines/replicator'
$IdlePath   = Join-Path $FaceDir 'overlay_front.png'
$ActivePath = Join-Path $FaceDir 'overlay_front_active.png'
$BackupRoot = Join-Path $env:TEMP 'replicator-face-before'

$Hue             = 315.0    # modern_industrialization:uu_matter_still.png
$BlackMax        = 24       # every channel at or below this counts as "black, leave it alone"
$IdleFramesIn    = 4
$ActiveFramesIn  = 5
$IdleFrameTime   = 4        # was 8
$ActiveFrameTime = 2        # was 8

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Backup-File {
    param([string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel  = $Path.Substring($Assets.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    if ($WhatIf) { Write-Host "   would write $($Path.Substring($Assets.Length))"; return }
    $tmp = Join-Path $env:TEMP ('replicator-' + [System.IO.Path]::GetFileName($Path) + '.tmp.png')
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function Save-Text {
    param([string] $Text, [string] $Path)
    if ($WhatIf) { Write-Host "   would write $($Path.Substring($Assets.Length))"; return }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Test-Black {
    param([System.Drawing.Color] $Colour)
    return (($Colour.R -le $BlackMax) -and ($Colour.G -le $BlackMax) -and ($Colour.B -le $BlackMax))
}

# Hue 315, saturation 1, the source's own value. Colour -> HSV is done inline because
# System.Drawing has no HSV helper and the conversion is three lines.
function Convert-ToUuPink {
    param([System.Drawing.Color] $Colour)
    if (Test-Black $Colour) { return $Colour }
    $max = [math]::Max($Colour.R, [math]::Max($Colour.G, $Colour.B))
    $value = $max / 255.0
    # S = 1, V = $value, H = 315 deg  ->  RGB with max = V*255 and min = 0
    $r = 0; $g = 0; $b = 0
    $satMax = [int][math]::Round($value * 255)
    # 315 deg sits in the magenta sector (between 300 and 360): red is max, green is min,
    # blue = max * (1 - (H - 300) / 60).
    $bShare = 1.0 - (($Hue - 300.0) / 60.0)
    $r = $satMax
    $g = 0
    $b = [int][math]::Round($satMax * $bShare)
    if ($r -lt 0) { $r = 0 }; if ($r -gt 255) { $r = 255 }
    if ($b -lt 0) { $b = 0 }; if ($b -gt 255) { $b = 255 }
    return [System.Drawing.Color]::FromArgb(255, $r, $g, $b)
}

function Get-Halfway {
    param([System.Drawing.Color] $A, [System.Drawing.Color] $B)
    if (Test-Black $A) { return $B }
    if (Test-Black $B) { return $A }
    return [System.Drawing.Color]::FromArgb(255,
        [int][math]::Round(($A.R + $B.R) / 2.0),
        [int][math]::Round(($A.G + $B.G) / 2.0),
        [int][math]::Round(($A.B + $B.B) / 2.0))
}

# Expands $Frames source frames into 2 * $Frames frames: src[0], half(0,1), src[1], half(1,2), ...
function Build-Strip {
    param([System.Drawing.Bitmap] $Source, [int] $Frames, [bool] $Recolor)
    $out = New-Object System.Drawing.Bitmap(16, (16 * 2 * $Frames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $Frames; $f++) {
        $next = ($f + 1) % $Frames
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = $Source.GetPixel($x, $f * 16 + $y)
                $b = $Source.GetPixel($x, $next * 16 + $y)
                if ($Recolor) {
                    $a = Convert-ToUuPink $a
                    $b = Convert-ToUuPink $b
                }
                $half = Get-Halfway $a $b
                $out.SetPixel($x, (2 * $f) * 16 + $y, $a)
                $out.SetPixel($x, (2 * $f + 1) * 16 + $y, $half)
            }
        }
    }
    return $out
}

foreach ($p in @($IdlePath, $ActivePath)) {
    if (-not (Test-Path -LiteralPath $p)) { throw "missing $p - run tools/build-machine-skins.ps1 -Name replicator first" }
}

$idleSrc   = Read-Bitmap $IdlePath
$activeSrc = Read-Bitmap $ActivePath

if ($idleSrc.Height -ne 16 * $IdleFramesIn)     { throw "idle sheet is 16x$($idleSrc.Height), expected 4 frames" }
if ($activeSrc.Height -ne 16 * $ActiveFramesIn) { throw "active sheet is 16x$($activeSrc.Height), expected 5 frames" }

Write-Host '== replicator face =='
Write-Host "   idle  : $IdleFramesIn -> $($IdleFramesIn * 2) frames, frametime $IdleFrameTime"
Write-Host "   active: $ActiveFramesIn -> $($ActiveFramesIn * 2) frames, frametime $ActiveFrameTime, hue $Hue (uu matter)"

$idleOut   = Build-Strip $idleSrc   $IdleFramesIn   $false
$activeOut = Build-Strip $activeSrc $ActiveFramesIn $true

# --- verification ------------------------------------------------------------

$errors = New-Object System.Collections.Generic.List[string]

if ($idleOut.Height -ne 16 * $IdleFramesIn * 2)     { $errors.Add("idle output is 16x$($idleOut.Height)") }
if ($activeOut.Height -ne 16 * $ActiveFramesIn * 2) { $errors.Add("active output is 16x$($activeOut.Height)") }

# idle must be untouched apart from the inserted halfway frames
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        if ($idleOut.GetPixel($x, $y).ToArgb() -ne $idleSrc.GetPixel($x, $y).ToArgb()) {
            $errors.Add("idle frame 0 changed at $x,$y"); break
        }
    }
}

# active: every non-black pixel has to sit in the uu-matter magenta band
$blackKept = 0; $pinkSeen = 0; $stragglers = 0
for ($f = 0; $f -lt $ActiveFramesIn; $f++) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $src = $activeSrc.GetPixel($x, $f * 16 + $y)
            $dst = $activeOut.GetPixel($x, (2 * $f) * 16 + $y)
            if (Test-Black $src) {
                $blackKept++
                if ($dst.ToArgb() -ne $src.ToArgb()) { $errors.Add("black pixel recoloured at $x,$($f * 16 + $y)") }
            } else {
                $pinkSeen++
                if (($dst.G -gt 16) -or ($dst.R -le $dst.B) -or ($dst.R -lt 60)) {
                    $errors.Add("pixel $x,$($f * 16 + $y) is $($dst.R),$($dst.G),$($dst.B), outside the magenta band")
                }
            }
        }
    }
}
if ($blackKept -eq 0) { $errors.Add('no black pixel found - the panel art changed') }
if ($pinkSeen -eq 0)  { $errors.Add('no coloured pixel found - nothing was recoloured') }

Write-Host "   black pixels kept flat : $blackKept"
Write-Host "   pixels turned uu pink  : $pinkSeen"

if ($errors.Count -gt 0) {
    $errors | Select-Object -First 12 | ForEach-Object { Write-Host "   ! $_" }
    throw "REPLICATOR FACE FAILED ($($errors.Count) problem(s))"
}

# --- write -------------------------------------------------------------------

# The sources are loaded from the very files we are about to replace, and Bitmap::FromFile keeps the
# file open without write sharing, so they have to be released before the first Move-Item.
$idleSrc.Dispose()
$activeSrc.Dispose()

Backup-File $IdlePath
Backup-File $ActivePath
Backup-File ($IdlePath + '.mcmeta')
Backup-File ($ActivePath + '.mcmeta')

Save-Png $idleOut   $IdlePath
Save-Png $activeOut $ActivePath
$idleMeta   = "{`n  `"animation`": {`n    `"frametime`": $IdleFrameTime`n  }`n}`n"
$activeMeta = "{`n  `"animation`": {`n    `"frametime`": $ActiveFrameTime`n  }`n}`n"
Save-Text $idleMeta   ($IdlePath + '.mcmeta')
Save-Text $activeMeta ($ActivePath + '.mcmeta')

$idleOut.Dispose()
$activeOut.Dispose()

Write-Host 'REPLICATOR FACE DONE'
