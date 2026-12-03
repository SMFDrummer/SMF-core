<#
    Rebuilds the "machine specific face" overlay of the two freezer machines as a single centred
    square: a one pixel bezel taken from the frostproof casing, and inside it a round glow that
    breathes while the machine runs.

      modern_industrialization:vacuum_freezer        -> blue breathing
      smfcore:large_vacuum_freezer                   -> titanium breathing

    Why the face looks like this
    ----------------------------
    The casing behind these machines is GregTech's frostproof sheet, which carries no recessed
    panel of its own.  MI's original overlay drew a whole blue-grey panel with rivets; that read
    as a foreign plate stuck on GregTech's casing.  What is left is the one part that is actually
    specific to the machine - a lit square in the middle of the face - so everything else is
    dropped and the casing shows through.

    Geometry (all centred on the block, see $SquareFirst / $SquareLast)
    ------------------------------------------------------------------
      the square is $SquareLast - $SquareFirst + 1 px wide and is centred on the 16x16 face,
      which is only possible with an even width ($SquareFirst + $SquareLast == 15);
      a 1 px bezel ring runs around it, coloured from the darkest frostproof tone;
      the inside of the bezel fades radially - bright in the middle, darker towards the rim -
      so the lit area reads as a circle inscribed in the square instead of a flat block.

    Usage
    -----
      powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-freezer-overlays.ps1 [-Name <id>] [-WhatIf]

    This script only manages the two freezers listed in $Table.  Do not fold other machines into
    it - every machine has its own front design.
#>

[CmdletBinding()]
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets'
$BackupRoot = Join-Path $env:TEMP 'freezer-overlays-before'

# gtceu:block/casings/solid/machine_casing_frost_proof - the bezel tone is taken from it so the
# frame belongs to the casing the square is cut into.
$FrostPath = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block/casings/solid/machine_casing_frost_proof.png'
$FrostMd5  = '1873DE110DCBC985EBE3317842EFADF2'

# The connected sheet is where the dark border line actually lives: it is a horizontal band of
# several different tones (0..4 of the casing palette) rather than one flat colour.  The bezel is
# painted from that band, so the frame steps through the same tones the casing does.
$CtmPath = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu/textures/block/casings/solid/machine_casing_frost_proof_ctm.png'
$CtmMd5  = 'C3FC864A3619B8B648750B93D36BC482'
# The casing's own seams, taken verbatim:
#   row 23 - the dark seam that runs horizontally through the horizontal-join cells
#   col 21 - the dark seam that runs vertically through the vertical-join cells (left of their centre)
$CtmRowH = 23
$CtmColV = 21
$CtmColVSpan = 16

$Table = [ordered]@{
    'vacuum_freezer' = @{
        Ns      = 'modern_industrialization'
        # MI's own blue family, lifted from the original overlay: 123,184,210 / 159,210,219 / 188,224,228
        AccentR = 123; AccentG = 184; AccentB = 210
        PeakR   = 212; PeakG   = 255; PeakB   = 255
    }
    'large_vacuum_freezer' = @{
        Ns      = 'smfcore'
        # gtceu titanium: .color(0xED8EEA) secondary 0xFF64BC
        AccentR = 237; AccentG = 142; AccentB = 234
        PeakR   = 255; PeakG   = 214; PeakB   = 250
    }
}

$Size = 16

# The square.  Even width only: an odd width cannot sit on the centre of a 16 px face, which is
# exactly why the previous 7x7 square looked off centre.  Change both numbers together and keep
# $SquareFirst + $SquareLast -eq 15, or the run aborts.
$SquareFirst = 3
$SquareLast  = 12
$BezelWidth  = 1

# One frame per game tick: the smoothest a texture animation can get.  48 frames at frametime 1
# is the usual 2.4 s cycle.
$FrameCount  = 48
$FrameTime   = 1

# Radial falloff radius, measured from the centre of the face.  The inscribed circle of the inner
# square is $InnerSize / 2 = 3 px, so the corner pixels of the inner square fall outside it and
# stay dark - that is what makes the lit area come out round instead of square.
$GlowRadius  = 4.0

$Utf8 = New-Object System.Text.UTF8Encoding($false)

if ($SquareFirst + $SquareLast -ne ($Size - 1)) {
    throw "the square must be centred: SquareFirst + SquareLast must be $($Size - 1), got $($SquareFirst + $SquareLast)"
}

$SquareSize  = $SquareLast - $SquareFirst + 1
$InnerFirst  = $SquareFirst + $BezelWidth
$InnerLast   = $SquareLast - $BezelWidth
$InnerSize   = $InnerLast - $InnerFirst + 1
$Centre      = $Size / 2.0

function Assert-File {
    param([string]$Path, [string]$WantMd5)
    if (-not (Test-Path -LiteralPath $Path)) { throw "missing source file: $Path" }
    $got = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($got -ne $WantMd5) { throw "unexpected content of $([System.IO.Path]::GetFileName($Path)) (expected $WantMd5, got $got)" }
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Get-Lum {
    param([System.Drawing.Color]$Colour)
    return 0.299 * $Colour.R + 0.587 * $Colour.G + 0.114 * $Colour.B
}

function Read-Bitmap {
    param([string]$Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Mix-Byte {
    param([double]$A, [double]$B, [double]$T)
    $v = $A + ($B - $A) * $T
    if ($v -lt 0) { $v = 0 }
    if ($v -gt 255) { $v = 255 }
    return [int][math]::Round($v)
}

# The darkest tone of the frostproof casing: this is the "dark line" of its panel, so the bezel
# is drawn in the same family as the sheet the square sits on.
function Get-DarkestTone {
    $bmp = Read-Bitmap $FrostPath
    $best = $null
    $bestLum = 999.0
    for ($y = 0; $y -lt $bmp.Height; $y++) {
        for ($x = 0; $x -lt $bmp.Width; $x++) {
            $c = $bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $l = Get-Lum $c
            if ($l -lt $bestLum) { $bestLum = $l; $best = $c }
        }
    }
    $bmp.Dispose()
    return $best
}

Write-Host ''
Write-Host 'GregTech frostproof freezer faces (centred bezel + round glow)'
Assert-File $FrostPath $FrostMd5
Assert-File $CtmPath $CtmMd5

$dark = Get-DarkestTone
# The bezel IS the casing's own dark line, used verbatim, so the frame reads as part of the sheet.
$bezelTone = [System.Drawing.Color]::FromArgb(255, $dark.R, $dark.G, $dark.B)
$screenTone = [System.Drawing.Color]::FromArgb(255,
    (Mix-Byte $bezelTone.R 0 0.45), (Mix-Byte $bezelTone.G 0 0.45), (Mix-Byte $bezelTone.B 0 0.45))

Write-Host ("   casing dark line : {0},{1},{2}" -f $dark.R, $dark.G, $dark.B)
Write-Host ("   square           : {0}x{0} at {1}..{2}  (centre {3})" -f $SquareSize, $SquareFirst, $SquareLast, $Centre)
Write-Host ("   inner            : {0}x{0} at {1}..{2}  radial falloff over {3} px" -f $InnerSize, $InnerFirst, $InnerLast, $GlowRadius)

# Which pixels belong to the square, the bezel and the lit interior.
$isSquare = New-Object 'bool[]' ($Size * $Size)
$isBezel  = New-Object 'bool[]' ($Size * $Size)
$isInner  = New-Object 'bool[]' ($Size * $Size)
$innerCount = 0
for ($y = $SquareFirst; $y -le $SquareLast; $y++) {
    for ($x = $SquareFirst; $x -le $SquareLast; $x++) {
        $i = $y * $Size + $x
        $isSquare[$i] = $true
        if ($x -lt $InnerFirst -or $x -gt $InnerLast -or $y -lt $InnerFirst -or $y -gt $InnerLast) { $isBezel[$i] = $true }
        else { $isInner[$i] = $true; $innerCount++ }
    }
}
if ($innerCount -ne ($InnerSize * $InnerSize)) { throw "inner mask covers $innerCount px, expected $($InnerSize * $InnerSize)" }

# ---- bezel colours: read the dark band off GregTech's connected sheet -------------
# The casing's border is not one colour: its dark band steps through several tones of the material
# palette.  Copy that band, walk the bezel ring once and step through it, so the frame carries the
# same colour ladder as the casing it is cut into.
$bmpCtm = Read-Bitmap $CtmPath
$seamH = @()
for ($bx = 0; $bx -lt $bmpCtm.Width; $bx++) { $seamH += $bmpCtm.GetPixel($bx, $CtmRowH) }
$seamV = @()
for ($by = 0; $by -lt $CtmColVSpan; $by++) { $seamV += $bmpCtm.GetPixel($CtmColV, $by) }
$bmpCtm.Dispose()

# Each seam is longer than an edge, so cut a window out of its middle - no resampling, no invention.
$edgeLen = $SquareLast - $SquareFirst + 1
function Select-SeamWindow {
    param([System.Object[]]$Seam, [int]$Len)
    if ($Seam.Count -lt $Len) { throw "seam has $($Seam.Count) sample(s), need $Len" }
    $start = [int][math]::Floor(($Seam.Count - $Len) / 2)
    return @($Seam[$start..($start + $Len - 1)])
}
$bandH = @(Select-SeamWindow $seamH $edgeLen)
$bandV = @(Select-SeamWindow $seamV $edgeLen)

# Top and bottom take the horizontal seam left to right; both side edges take the vertical seam top
# to bottom.  Pixel k of an edge gets sample k, so the frame is a literal copy of the casing's lines.
$bezelColour = New-Object 'object[]' ($Size * $Size)
$ring = New-Object System.Collections.ArrayList
for ($x = $SquareFirst; $x -le $SquareLast; $x++) {
    $k = $x - $SquareFirst
    $bezelColour[$SquareFirst * $Size + $x] = $bandH[$k]
    $bezelColour[$SquareLast * $Size + $x] = $bandH[$k]
    [void]$ring.Add($SquareFirst * $Size + $x)
    [void]$ring.Add($SquareLast * $Size + $x)
}
for ($y = $SquareFirst + 1; $y -le $SquareLast - 1; $y++) {
    $k = $y - $SquareFirst
    $bezelColour[$y * $Size + $SquareFirst] = $bandV[$k]
    $bezelColour[$y * $Size + $SquareLast] = $bandV[$k]
    [void]$ring.Add($y * $Size + $SquareFirst)
    [void]$ring.Add($y * $Size + $SquareLast)
}
$bandUsed = @($ring | ForEach-Object { $bezelColour[$_] } | ForEach-Object { "$($_.R),$($_.G),$($_.B)" } | Sort-Object -Unique)
if ($bandUsed.Count -lt 3) { throw "the bezel only came out with $($bandUsed.Count) colour(s); the dark band should step through several" }
Write-Host ("   bezel band       : {0} tone(s) - H from row {1}, V from col {2}: {3}" -f $bandUsed.Count, $CtmRowH, $CtmColV, ($bandUsed -join "  "))
Write-Host ("   H seam (top/bot) : {0}" -f (($bandH | ForEach-Object { "$($_.R),$($_.G),$($_.B)" }) -join ' '))
Write-Host ("   V seam (left/rig): {0}" -f (($bandV | ForEach-Object { "$($_.R),$($_.G),$($_.B)" }) -join ' '))

# Radial weight per inner pixel: 1.0 at the centre of the face, 0 at the falloff radius.
# The corners of the inner square are further from the centre than the rim, so they go dark and
# the lit shape comes out round.
$glow = New-Object 'double[]' ($Size * $Size)
$maxGlow = 0.0
for ($y = 0; $y -lt $Size; $y++) {
    for ($x = 0; $x -lt $Size; $x++) {
        $i = $y * $Size + $x
        if (-not $isInner[$i]) { continue }
        $dx = ($x + 0.5) - $Centre
        $dy = ($y + 0.5) - $Centre
        $d = [math]::Sqrt($dx * $dx + $dy * $dy)
        $t = 1.0 - $d / $GlowRadius
        if ($t -lt 0.0) { $t = 0.0 }
        $glow[$i] = $t
        if ($t -gt $maxGlow) { $maxGlow = $t }
    }
}
if ($maxGlow -le 0.2) { throw "the radial falloff leaves nothing lit (max weight $maxGlow)" }
# Normalise so the pixel nearest the centre reaches 1.0; the rim and the four corners fall to 0.
for ($i = 0; $i -lt ($Size * $Size); $i++) {
    if ($glow[$i] -gt 0.0) { $glow[$i] = $glow[$i] / $maxGlow }
}

$transparent = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)

function Get-GlowColour {
    param($Spec, [double]$Breath, [double]$Weight)
    # Weight is the radial term, Breath the animation term; together they drive the pixel from the
    # dark screen colour all the way to the accent's peak, so the circle fades out towards the rim.
    $w = $Breath * $Weight
    if ($w -lt 0.0) { $w = 0.0 }
    if ($w -gt 1.0) { $w = 1.0 }
    return [System.Drawing.Color]::FromArgb(255,
        (Mix-Byte $screenTone.R $Spec.PeakR $w),
        (Mix-Byte $screenTone.G $Spec.PeakG $w),
        (Mix-Byte $screenTone.B $Spec.PeakB $w))
}

foreach ($key in $Table.Keys) {
    if ($Name -and $key -ne $Name) { continue }
    $spec = $Table[$key]
    $outDir = Join-Path $PackRoot ("{0}/textures/block/machines/{1}" -f $spec.Ns, $key)
    $offPath = Join-Path $outDir 'overlay_front.png'
    $onPath = Join-Path $outDir 'overlay_front_active.png'
    $mcPath = "$onPath.mcmeta"

    Write-Host ''
    Write-Host "== $key  ($($spec.Ns))"
    Write-Host "   accent           : $($spec.AccentR),$($spec.AccentG),$($spec.AccentB) -> peak $($spec.PeakR),$($spec.PeakG),$($spec.PeakB)"

    if ($WhatIf) {
        Write-Host "   [whatif] would write $offPath"
        Write-Host "   [whatif] would write $onPath  (16x$($Size * $FrameCount), $FrameCount frames, frametime $FrameTime)"
        Write-Host "   [whatif] would write $mcPath"
        continue
    }

    Backup-File $offPath ("{0}/overlay_front.png" -f $key)
    Backup-File $onPath ("{0}/overlay_front_active.png" -f $key)
    Backup-File $mcPath ("{0}/overlay_front_active.png.mcmeta" -f $key)
    if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

    # idle: bezel plus a dark screen inside it, nothing outside the square
    $idle = New-Object System.Drawing.Bitmap($Size, $Size)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $i = $y * $Size + $x
            if ($isBezel[$i]) { $idle.SetPixel($x, $y, $bezelColour[$i]) }
            elseif ($isInner[$i]) { $idle.SetPixel($x, $y, $screenTone) }
            else { $idle.SetPixel($x, $y, $transparent) }
        }
    }

    # running: same bezel, round glow breathing inside it (frame 0 = dimmest)
    $strip = New-Object System.Drawing.Bitmap($Size, ($Size * $FrameCount))
    for ($f = 0; $f -lt $FrameCount; $f++) {
        $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
        $breath = 0.08 + 0.92 * $s
        for ($y = 0; $y -lt $Size; $y++) {
            for ($x = 0; $x -lt $Size; $x++) {
                $i = $y * $Size + $x
                $py = $y + $f * $Size
                if ($isBezel[$i]) { $strip.SetPixel($x, $py, $bezelColour[$i]) }
                elseif ($isInner[$i]) { $strip.SetPixel($x, $py, (Get-GlowColour $spec $breath $glow[$i])) }
                else { $strip.SetPixel($x, $py, $transparent) }
            }
        }
    }

    $tmpIdle = Join-Path $env:TEMP 'smfcore-freezer-idle.png'
    $tmpRun = Join-Path $env:TEMP 'smfcore-freezer-active.png'
    $idle.Save($tmpIdle, [System.Drawing.Imaging.ImageFormat]::Png)
    $strip.Save($tmpRun, [System.Drawing.Imaging.ImageFormat]::Png)
    $idle.Dispose()
    $strip.Dispose()
    Copy-Item -LiteralPath $tmpIdle -Destination $offPath -Force
    Copy-Item -LiteralPath $tmpRun -Destination $onPath -Force
    Remove-Item -LiteralPath $tmpIdle, $tmpRun -Force
    [System.IO.File]::WriteAllText($mcPath, "{`"animation`":{`"frametime`":$FrameTime}}", $Utf8)

    # ---- verification --------------------------------------------------------
    $chkIdle = Read-Bitmap $offPath
    $chkRun = Read-Bitmap $onPath
    if ($chkIdle.Width -ne $Size -or $chkIdle.Height -ne $Size) { throw "$key idle overlay has the wrong size" }
    if ($chkRun.Width -ne $Size -or $chkRun.Height -ne ($Size * $FrameCount)) { throw "$key running overlay has the wrong size" }

    $outside = 0
    $hole = 0
    $bezelDrift = 0
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $i = $y * $Size + $x
            if (-not $isSquare[$i]) {
                if ($chkIdle.GetPixel($x, $y).A -ne 0) { $outside++ }
                for ($f = 0; $f -lt $FrameCount; $f++) {
                    if ($chkRun.GetPixel($x, $y + $f * $Size).A -ne 0) { $outside++ }
                }
                continue
            }
            $ci = $chkIdle.GetPixel($x, $y)
            if ($ci.A -ne 255) { $hole++ }
            if ($isBezel[$i] -and ($ci.R -ne $bezelColour[$i].R -or $ci.G -ne $bezelColour[$i].G -or $ci.B -ne $bezelColour[$i].B)) { $bezelDrift++ }
            for ($f = 0; $f -lt $FrameCount; $f++) {
                $c = $chkRun.GetPixel($x, $y + $f * $Size)
                if ($c.A -ne 255) { $hole++ }
                if ($isBezel[$i] -and ($c.R -ne $bezelColour[$i].R -or $c.G -ne $bezelColour[$i].G -or $c.B -ne $bezelColour[$i].B)) { $bezelDrift++ }
            }
        }
    }

    # the glow must be round: centre of the face brighter than the rim, by a wide margin
    $mid = $FrameCount / 2
    $coreLum = 0.0
    $rimLum = 999.0
    for ($y = $InnerFirst; $y -le $InnerLast; $y++) {
        for ($x = $InnerFirst; $x -le $InnerLast; $x++) {
            $l = Get-Lum $chkRun.GetPixel($x, $y + $mid * $Size)
            if ($l -gt $coreLum) { $coreLum = $l }
            if ($l -lt $rimLum) { $rimLum = $l }
        }
    }
    $brightest = $chkRun.GetPixel(7, 7 + $mid * $Size)
    $dim = $chkRun.GetPixel(7, 7)
    $dimLum = Get-Lum $dim
    $midLum = Get-Lum $brightest
    $chkIdle.Dispose()
    $chkRun.Dispose()

    if ($outside -ne 0) { throw "$key still draws $outside pixel(s) outside the square" }
    if ($hole -ne 0) { throw "$key has $hole pixel(s) of the square that are not fully opaque" }
    if ($bezelDrift -ne 0) { throw "$key lets the bezel drift off the band step ($bezelDrift px)" }
    if ($coreLum -le $rimLum + 20) { throw "$key does not fade outwards ($coreLum vs $rimLum)" }
    if ($midLum -le $dimLum + 25) { throw "$key breathes too weakly ($midLum vs $dimLum)" }

    Write-Host "   idle overlay     : $((Get-Item $offPath).Length) B  16x16  bezel + dark screen"
    Write-Host "   running overlay  : $((Get-Item $onPath).Length) B  16x$($Size * $FrameCount)  $FrameCount frames  frametime $FrameTime"
    Write-Host ("   checks           : outside $outside, holes $hole, bezel drift $bezelDrift, round {0:N1} -> {1:N1} lum, breathing {2:N1} -> {3:N1}" -f $rimLum, $coreLum, $dimLum, $midLum)
}

Write-Host ''
if ($WhatIf) { Write-Host 'WHATIF DONE (nothing written)' } else { Write-Host 'FREEZER FACES DONE' }
