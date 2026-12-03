<#
.SYNOPSIS
    Builds the specialty faces of `modern_industrialization:plasma_turbine`.

.DESCRIPTION
    The artwork is GregTech's own `gtceu:steam_large_turbine` screen, taken from
    `multiblock/generator/large_steam_turbine/`. Nothing is redrawn and nothing is thresholded:
    every pixel keeps its position, and only the colour it is painted with changes.

    Four kinds of pixels, tested in this order (order matters - the markers live inside the black
    window, so testing the window first would freeze them):

    1. Markers - GregTech's three-step green ramp (`30,102,0` / `53,178,0` / `76,255,0`). That is the
       only part of the screen that moves, and it becomes a colour wheel: each shade keeps its share
       of the bright colour (0.40 / 0.70 / 1.00) so the trail's proportions survive.
    2. Chevron band - the gold band at y11..12. The brown filler (`59,55,32`) takes the dark end of
       the casing's hue set and the gold (`204,170,0` idle, `255,216,0` running) the bright end, so
       the band changes colour together with the casing's animated part.
    3. Protected - the upper black window (x3..12, y3..7). Copied out of the source untouched.
    4. Everything else - the frame, redrawn in the palette of
       `plasma_handling_iridium_machine_casing`. GregTech's eight frame tones keep their order, so
       the frame's light and shadow read exactly as before, only in iridium green. The ramp runs
       from that casing's darkest tone to its *sixth* tone, not its brightest: the whole frame has to
       stay in the dark half or it washes out to near white.

    * idle   - one frame, recoloured. The chevron band rests on the casing's cyan-blue tones.
    * active - GregTech's four rotor frames unrolled against six hues over 50 frames (frametime 2).
               50 x 2 = 100 ticks, exactly the casing's 5 frames x frametime 20, so the two cycle in
               step instead of drifting. The rotor still advances every frame (GregTech's own speed).
               The glide between hues is baked into the frames rather than delegated to the mcmeta's
               `interpolate`, because interpolating the strip would smear the four rotor phases.

    MI has no separate emissive layer, so GregTech's emissive sheet is not shipped: its content is
    already baked into `overlay_front_active.png`.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-plasma-turbine-face.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-plasma-turbine-face.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string] $Name,
    [switch] $WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$PackTextures = Join-Path $PackRoot 'assets/modern_industrialization/textures/block'

# ---------------------------------------------------------------------------------------------
# Source
# ---------------------------------------------------------------------------------------------
$GtDir      = 'multiblock/generator/large_steam_turbine'
$IdleSrc    = 'overlay_front.png'
$IdleMd5    = 'E00284424687C72CC798F8AD7D851E8B'
$ActiveSrc  = 'overlay_front_active.png'
$ActiveMd5  = 'EBDDFA0DA0DCDC6E2B98DB90172DE5D6'

# The frame takes the dark border of this casing as its palette, and the chevron band takes the
# colours of this casing's animated part.
$CasingSrc  = 'plasma_handling_iridium_machine_casing.png'

# The black window is left exactly as GregTech drew it.
$ProtectedRects = @(
    ,@(3, 3, 12, 7)
)

# The gold chevron band keeps GregTech's chevrons but changes colour with the casing's animated part:
# the brown filler and the gold chevron become the dark and bright ends of that casing's hue set.
$BandRects = @(
    ,@(3, 11, 12, 12)
)
$BandToneIndex = @{
    '59,55,32'  = 0        # brown filler between the chevrons -> dark end
    '204,170,0' = 2        # the gold chevron, idle              -> bright end
    '255,216,0' = 2        # the same chevron while the rotor is turning
}

# plasma_handling_iridium_machine_casing_active.png, one triple per frame (frametime 20).
$BandFrames = @(
    @(@(204, 102, 170), @(230, 115, 191), @(255, 128, 212)),   # magenta
    @(@(204, 131, 115), @(230, 148, 130), @(255, 164, 144)),   # salmon
    @(@(113, 198, 204), @(127, 222, 230), @(141, 247, 255)),   # cyan
    @(@(87, 120, 204), @(98, 135, 230), @(109, 150, 255)),     # blue
    @(@(121, 98, 204), @(136, 111, 230), @(151, 123, 255))     # violet
)

# Idle: the same part of the casing rests on its cyan-blue colours.
$BandIdle = @(@(173, 213, 255), @(175, 233, 255), @(177, 253, 255))

# GregTech's running screen lights a three-step green ramp on rows 4..6: one bright pixel colour and
# two darker copies of it that fade the trail out. Those ramps are the only thing this script takes
# away from the artwork; every shade becomes the same fraction of the cycled hue, so the trail keeps
# its proportions.
#     source       share of the bright colour
#     30,102,0     ~0.40
#     53,178,0     ~0.70
#     76,255,0      1.00
$MarkerShades = @(
    @(30, 102, 0, 0.40),
    @(53, 178, 0, 0.70),
    @(76, 255, 0, 1.00)
)
$MarkerBright = $MarkerShades[$MarkerShades.Count - 1]
$MarkerLum    = (0.299 * $MarkerBright[0]) + (0.587 * $MarkerBright[1]) + (0.114 * $MarkerBright[2])

$HueCount     = 6
$SrcFrames    = 4
$FrameTime    = 2        # GregTech's own frame time: the rotor keeps its original speed
    # 50 frames x frametime 2 = 100 ticks, the same length as the casing's 5 x 20, so the two
    # cycle together instead of drifting apart.
$LoopFrames   = 50

$OutDir       = 'modern_industrialization:textures/block/machines/steam_turbine'
$OutIdle      = 'overlay_front_iridium.png'
$OutActive    = 'overlay_front_active_iridium.png'
$OutMcmeta    = 'overlay_front_active_iridium.png.mcmeta'

$Table = [ordered]@{
    'plasma_turbine' = @{}
}
if ($Name) {
    if (-not $Table.Contains($Name)) { throw "unknown target '$Name' (known: $($Table.Keys -join ', '))" }
    $Table = [ordered]@{ $Name = $Table[$Name] }
}

# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------
function Read-Bitmap {
    param([string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "missing texture: $Path" }
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Png {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('ptf_' + [System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
    $Bitmap.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path ([System.IO.Path]::GetTempPath()) ('plasma-turbine-before\pack\' + $Relative.Replace('/', '\'))
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Write-Text {
    param([string] $Path, [string] $Text)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Test-Protected {
    param([int] $X, [int] $Y)
    foreach ($rect in $ProtectedRects) {
        if ($X -ge $rect[0] -and $X -le $rect[2] -and $Y -ge $rect[1] -and $Y -le $rect[3]) { return $true }
    }
    return $false
}

# Which step of GregTech's green ramp is this pixel? Returns its share of the bright colour, or
# $null when the pixel is part of the artwork that must not be touched.
function Test-Band {
    param([int] $X, [int] $Y)
    foreach ($rect in $BandRects) {
        if ($X -ge $rect[0] -and $X -le $rect[2] -and $Y -ge $rect[1] -and $Y -le $rect[3]) { return $true }
    }
    return $false
}

function Mix-Channel {
    param([int] $From, [int] $To, [double] $T)
    $v = [int][math]::Round($From + (($To - $From) * $T))
    if ($v -lt 0) { return 0 }
    if ($v -gt 255) { return 255 }
    return $v
}

# The casing glides between its hue sets because its mcmeta sets `interpolate`. We reproduce that
# glide by blending the two neighbouring sets ourselves, so the ramp is just as smooth while the
# rotor stays crisp (letting the game interpolate our strip would smear the rotor phases).
function Get-BlendSet {
    param([object[]] $A, [object[]] $B, [double] $T)
    $out = @()
    for ($i = 0; $i -lt $A.Count; $i++) {
        $out += ,@((Mix-Channel $A[$i][0] $B[$i][0] $T),
                   (Mix-Channel $A[$i][1] $B[$i][1] $T),
                   (Mix-Channel $A[$i][2] $B[$i][2] $T))
    }
    return ,$out
}
function Get-MarkerShade {
    param($Pixel)
    foreach ($entry in $MarkerShades) {
        if ($Pixel.R -eq $entry[0] -and $Pixel.G -eq $entry[1] -and $Pixel.B -eq $entry[2]) {
            return [double]$entry[3]
        }
    }
    return $null
}

function Scale-Channel {
    param([int] $Value, [double] $Share)
    $v = [int][math]::Round($Value * $Share)
    if ($v -gt 255) { return 255 }
    if ($v -lt 0) { return 0 }
    return $v
}

function Get-Lum {
    param($R, $G, $B)
    return (0.299 * $R) + (0.587 * $G) + (0.114 * $B)
}

# One point on the colour wheel, pulled to the brightness of GregTech's own marker so the indicator
# does not flash brighter on some hues than on others.
function Get-HueColour {
    param([double] $Hue, [double] $Luminance)
    $h6 = $Hue * 6.0
    $i  = [int][math]::Floor($h6) % 6
    $f  = $h6 - [math]::Floor($h6)
    $r = 0.0; $g = 0.0; $b = 0.0
    switch ($i) {
        0 { $r = 1.0; $g = $f;       $b = 0.0 }
        1 { $r = 1.0 - $f; $g = 1.0; $b = 0.0 }
        2 { $r = 0.0; $g = 1.0;      $b = $f }
        3 { $r = 0.0; $g = 1.0 - $f; $b = 1.0 }
        4 { $r = $f;   $g = 0.0;     $b = 1.0 }
        5 { $r = 1.0;  $g = 0.0;     $b = 1.0 - $f }
    }
    $lum = (0.299 * $r + 0.587 * $g + 0.114 * $b) * 255.0
    $scale = 1.0
    if ($lum -gt 1.0) { $scale = $Luminance / $lum }
    $out = @()
    foreach ($c in @($r, $g, $b)) {
        $v = [int][math]::Round($c * 255.0 * $scale)
        if ($v -gt 255) { $v = 255 }
        if ($v -lt 0) { $v = 0 }
        $out += $v
    }
    return ,$out
}

# Distinct colours of a bitmap, as objects carrying their own luminance (PS 5.1 will not sort by a
# script block reliably, so the key travels with the object).
function Get-Tones {
    param([System.Drawing.Bitmap] $Bitmap, [scriptblock] $Include, [int] $Frames = 1)
    $seen = @{}
    for ($f = 0; $f -lt $Frames; $f++) {
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $p = $Bitmap.GetPixel($x, $f * 16 + $y)
                if ($p.A -eq 0) { continue }
                if (-not (& $Include $x $y)) { continue }
                $seen[('{0},{1},{2}' -f $p.R, $p.G, $p.B)] = @($p.R, $p.G, $p.B)
            }
        }
    }
    $tones = @()
    foreach ($key in $seen.Keys) {
        $c = $seen[$key]
        $tones += , [pscustomobject]@{ R = $c[0]; G = $c[1]; B = $c[2]; Lum = (Get-Lum $c[0] $c[1] $c[2]) }
    }
    return @($tones | Sort-Object -Property Lum)
}

Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------------------------------------
# Palettes
# ---------------------------------------------------------------------------------------------
$casingPath = Join-Path $PackTextures $CasingSrc
$bmpCasing = Read-Bitmap $casingPath
$casingTones = Get-Tones $bmpCasing { param($x, $y) $true } 1
$bmpCasing.Dispose()
if ($casingTones.Count -lt 4) { throw "the casing '$CasingSrc' gave only $($casingTones.Count) tone(s)" }

$bmpIdle = Read-Bitmap (Join-Path (Join-Path $GtTextures $GtDir) $IdleSrc)
$frameTones = Get-Tones $bmpIdle {
    param($x, $y)
    if (Test-Protected $x $y) { return $false }
    if (Test-Band $x $y) { return $false }
    $p = $bmpIdle.GetPixel($x, $y)
    return ($null -eq (Get-MarkerShade $p))
} 1
$bmpIdle.Dispose()

if ($frameTones.Count -lt 3) { throw "the frame has only $($frameTones.Count) tone(s); expected GregTech's stepped greys" }

# The frame takes the casing's own dark border as its shadow end, and stops at the casing's mid tone so
# the whole frame stays in the dark half of that palette instead of washing out to near-white.
if ($casingTones.Count -lt 6) { throw "the casing '$CasingSrc' needs at least six tones to build the frame ramp" }
$frameShadow = @($casingTones[0].R, $casingTones[0].G, $casingTones[0].B)
$frameHighlight = @($casingTones[5].R, $casingTones[5].G, $casingTones[5].B)
$iridium = @()
for ($i = 0; $i -lt $frameTones.Count; $i++) {
    $t = 0.0
    if ($frameTones.Count -gt 1) { $t = $i / [double]($frameTones.Count - 1) }
    $iridium += , @(
        [int][math]::Round($frameShadow[0] + ($frameHighlight[0] - $frameShadow[0]) * $t),
        [int][math]::Round($frameShadow[1] + ($frameHighlight[1] - $frameShadow[1]) * $t),
        [int][math]::Round($frameShadow[2] + ($frameHighlight[2] - $frameShadow[2]) * $t)
    )
}

# A source colour -> the iridium tone it becomes.
$frameMap = @{}
for ($i = 0; $i -lt $frameTones.Count; $i++) {
    $key = '{0},{1},{2}' -f $frameTones[$i].R, $frameTones[$i].G, $frameTones[$i].B
    $frameMap[$key] = $iridium[$i]
}

Write-Host ''
Write-Host ("   frame tones  : {0} (from GregTech's screen)" -f $frameTones.Count)
Write-Host ("   iridium ramp : {0}" -f (($iridium | ForEach-Object { '{0},{1},{2}' -f $_[0], $_[1], $_[2] }) -join '  '))

# ---------------------------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------------------------
$errors = New-Object System.Collections.Generic.List[string]

function Build-Face {
    param([System.Drawing.Bitmap] $Source, [int] $Frame, [double[]] $Hue, [object[]] $Band)

    $out = [System.Drawing.Bitmap]::new(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $p = $Source.GetPixel($x, $Frame * 16 + $y)
            if ($p.A -eq 0) { continue }

            # The markers sit inside the protected black window, so they are tested first: the black
            # background stays GregTech's, the indicators still cycle.
            $shade = Get-MarkerShade $p
            if ($null -ne $shade) {
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A,
                    (Scale-Channel $Hue[0] $shade), (Scale-Channel $Hue[1] $shade), (Scale-Channel $Hue[2] $shade)))
                continue
            }

            if (Test-Band $x $y) {
                $bandKey = '{0},{1},{2}' -f $p.R, $p.G, $p.B
                if ($BandToneIndex.ContainsKey($bandKey)) {
                    $bc = $Band[$BandToneIndex[$bandKey]]
                    $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $bc[0], $bc[1], $bc[2]))
                    continue
                }
            }

            if (Test-Protected $x $y) {
                $out.SetPixel($x, $y, $p)
                continue
            }

            $key = '{0},{1},{2}' -f $p.R, $p.G, $p.B
            if ($frameMap.ContainsKey($key)) {
                $c = $frameMap[$key]
                $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $c[0], $c[1], $c[2]))
            }
            else {
                # Should not happen; keep the pixel so a future art change is visible rather than silent.
                $out.SetPixel($x, $y, $p)
            }
        }
    }
    return $out
}

foreach ($key in $Table.Keys) {
    $srcDir = Join-Path $GtTextures $GtDir
    $idlePath   = Join-Path $srcDir $IdleSrc
    $activePath = Join-Path $srcDir $ActiveSrc

    Write-Host ''
    Write-Host "== $key ==" -ForegroundColor Cyan
    Write-Host ("   idle source : {0}  {1} B  {2}" -f $IdleSrc, (Get-Item -LiteralPath $idlePath).Length,
        (Get-FileHash -LiteralPath $idlePath -Algorithm MD5).Hash)
    Write-Host ("   active src  : {0}  {1} B  {2}" -f $ActiveSrc, (Get-Item -LiteralPath $activePath).Length,
        (Get-FileHash -LiteralPath $activePath -Algorithm MD5).Hash)

    if ((Get-FileHash -LiteralPath $idlePath -Algorithm MD5).Hash -ne $IdleMd5) {
        $errors.Add("$key : idle source changed")
    }
    if ((Get-FileHash -LiteralPath $activePath -Algorithm MD5).Hash -ne $ActiveMd5) {
        $errors.Add("$key : active source changed")
    }

    $hues = @()
    for ($h = 0; $h -lt $HueCount; $h++) { $hues += ,(Get-HueColour ($h / [double]$HueCount) $MarkerLum) }
    Write-Host ("   wheel        : " + (($hues | ForEach-Object { '{0},{1},{2}' -f $_[0], $_[1], $_[2] }) -join '   '))

    # The casing animates 5 frames at frametime 20, i.e. one full hue cycle every 100 ticks.
    # Matching that cycle exactly is what makes the two light in step: 50 frames x frametime 2.
    # The rotor still advances every frame (4 GregTech frames -> 8 ticks a turn, its own speed),
    # and each colour step lasts 50 / 5 = 10 frames = 20 ticks, the casing's own frame time.
    $outFrames = $LoopFrames
    $nsName = ($OutDir -split ':')[0]
    $relDir = ($OutDir -split ':')[1]
    # Not `$outDir`: variable names are case-insensitive, so that would clobber `$OutDir` (the
    # `namespace:path` spec defined above) and the verify pass would then split a real path on ':'.
    $outFolder = Join-Path (Join-Path $PackRoot 'assets') $nsName
    $outFolder = Join-Path $outFolder $relDir

    $idleOut   = Join-Path $outFolder $OutIdle
    $activeOut = Join-Path $outFolder $OutActive
    $mcmetaOut = Join-Path $outFolder $OutMcmeta

    if ($WhatIf) {
        Write-Host ("   would write  : {0}" -f $OutIdle) -ForegroundColor Yellow
        Write-Host ("   would write  : {0} ({1} frames, frametime {2})" -f $OutActive, $outFrames, $FrameTime) -ForegroundColor Yellow
        Write-Host ("   would write  : {0}" -f $OutMcmeta) -ForegroundColor Yellow
        continue
    }

    Backup-File $idleOut   "modern_industrialization/$relDir/$OutIdle"
    Backup-File $activeOut "modern_industrialization/$relDir/$OutActive"
    Backup-File $mcmetaOut "modern_industrialization/$relDir/$OutMcmeta"

    $bmpIdleSrc = Read-Bitmap $idlePath
    $idleOutBmp = Build-Face $bmpIdleSrc 0 $hues[0] $BandIdle
    Save-Png $idleOutBmp $idleOut
    $idleOutBmp.Dispose()
    $bmpIdleSrc.Dispose()

    $bmpActive = Read-Bitmap $activePath
    $strip = [System.Drawing.Bitmap]::new(16, (16 * $outFrames), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($f = 0; $f -lt $outFrames; $f++) {
        $srcFrame = $f % $SrcFrames
        $posH = $f * $HueCount / $outFrames
        $h0   = [int][math]::Floor($posH) % $HueCount
        $h1   = ($h0 + 1) % $HueCount
        $ht   = $posH - [math]::Floor($posH)
        $hue  = @((Mix-Channel $hues[$h0][0] $hues[$h1][0] $ht),
                  (Mix-Channel $hues[$h0][1] $hues[$h1][1] $ht),
                  (Mix-Channel $hues[$h0][2] $hues[$h1][2] $ht))
        $posB = $f * $BandFrames.Count / $outFrames
        $b0   = [int][math]::Floor($posB) % $BandFrames.Count
        $b1   = ($b0 + 1) % $BandFrames.Count
        $bt   = $posB - [math]::Floor($posB)
        $band = Get-BlendSet $BandFrames[$b0] $BandFrames[$b1] $bt
        $face = Build-Face $bmpActive $srcFrame $hue $band
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $strip.SetPixel($x, $f * 16 + $y, $face.GetPixel($x, $y))
            }
        }
        $face.Dispose()
    }
    $bmpActive.Dispose()
    Save-Png $strip $activeOut
    $strip.Dispose()

    Write-Text $mcmetaOut ('{"animation":{"frametime":' + $FrameTime + '}}')

    Write-Host ("   wrote        : {0}  {1} B    {2}  {3} B  ({4} frames, frametime {5})" -f
        $OutIdle, (Get-Item -LiteralPath $idleOut).Length,
        $OutActive, (Get-Item -LiteralPath $activeOut).Length, $outFrames, $FrameTime) -ForegroundColor Green
}

# ---------------------------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------------------------
if (-not $WhatIf) {
    Write-Host ''
    Write-Host '== verify ==' -ForegroundColor Cyan
    foreach ($key in $Table.Keys) {
        $srcDir = Join-Path $GtTextures $GtDir
        $nsName = ($OutDir -split ':')[0]
        $relDir = ($OutDir -split ':')[1]
        $outFolder = Join-Path (Join-Path (Join-Path $PackRoot 'assets') $nsName) $relDir
        $idleOut   = Join-Path $outFolder $OutIdle
        $activeOut = Join-Path $outFolder $OutActive

        $src = Read-Bitmap (Join-Path $srcDir $ActiveSrc)
        $out = Read-Bitmap $activeOut
        $frames = [int]($out.Height / 16)
        if ($frames -ne $LoopFrames) {
            $errors.Add("$key : wrote $frames frame(s), expected $LoopFrames")
        }

        $protectedChanged = 0
        $mismatch = 0
        $markerCount = 0
        $hueSeen = @{}
        $shadeSeen = @{}
        $frameSeen = @{}
        $bandSeen = @{}
        $bandPixels = 0
        for ($f = 0; $f -lt $frames; $f++) {
            $srcFrame = $f % $SrcFrames
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $s = $src.GetPixel($x, $srcFrame * 16 + $y)
                    $o = $out.GetPixel($x, $f * 16 + $y)
                    $shade = Get-MarkerShade $s
                    if ($null -ne $shade) {
                        $markerCount++
                        $shadeSeen[$shade] = $true
                        # Only the bright step varies per hue; the two trail steps are fractions of it.
                        if ($shade -ge 0.999) { $hueSeen[('{0},{1},{2}' -f $o.R, $o.G, $o.B)] = $true }
                        if ($o.A -ne $s.A) { $mismatch++ }
                        continue
                    }
                    if (Test-Band $x $y) {
                        $bandKey = '{0},{1},{2}' -f $s.R, $s.G, $s.B
                        if ($BandToneIndex.ContainsKey($bandKey)) {
                            if ($BandToneIndex[$bandKey] -eq 2) {
                                $bandSeen[('{0},{1},{2}' -f $o.R, $o.G, $o.B)] = $true
                            }
                            $bandPixels++
                            continue
                        }
                    }
                    if (Test-Protected $x $y) {
                        if ($s.ToArgb() -ne $o.ToArgb()) { $protectedChanged++ }
                        continue
                    }
                    if ($s.A -eq 0) {
                        if ($o.A -ne 0) { $mismatch++ }
                        continue
                    }
                    $frameSeen[('{0},{1},{2}' -f $o.R, $o.G, $o.B)] = $true
                }
            }
        }

        if ($protectedChanged -ne 0) {
            $errors.Add("$key : $protectedChanged pixel(s) inside the protected rectangles were repainted")
        }
        if ($mismatch -ne 0) { $errors.Add("$key : $mismatch pixel(s) outside the markers differ from GregTech's art") }
        if ($hueSeen.Count -lt 20) {
            $errors.Add("$key : only $($hueSeen.Count) marker colour(s) painted; the glide should sweep the wheel")
        }
        if ($shadeSeen.Count -ne $MarkerShades.Count) {
            $errors.Add("$key : $($shadeSeen.Count) trail shade(s) repainted, expected $($MarkerShades.Count)")
        }
        if ($frameSeen.Count -ne $frameTones.Count) {
            $errors.Add("$key : $($frameSeen.Count) frame colour(s) in the output, expected $($frameTones.Count)")
        }

        # Every chevron frame must sit on one of the casing's hue sets, and over the whole strip the
        # gold chevron alone has to pass through all of them.
        $bandGold = @{}
        for ($f = 0; $f -lt $frames; $f++) {
            $srcFrame = $f % $SrcFrames
            for ($y = 11; $y -le 12; $y++) {
                for ($x = 3; $x -le 12; $x++) {
                    $sk = '{0},{1},{2}' -f $src.GetPixel($x, $srcFrame * 16 + $y).R, $src.GetPixel($x, $srcFrame * 16 + $y).G, $src.GetPixel($x, $srcFrame * 16 + $y).B
                    if (-not $BandToneIndex.ContainsKey($sk)) { continue }
                    if ($BandToneIndex[$sk] -ne 2) { continue }
                    $o = $out.GetPixel($x, $f * 16 + $y)
                    $bandGold[('{0},{1},{2}' -f $o.R, $o.G, $o.B)] = $true
                }
            }
        }
        if ($bandSeen.Count -lt 20) {
            $errors.Add("$key : band only shows $($bandSeen.Count) colour(s); the glide should sweep the ring")
        }
        if ($bandGold.Count -lt 20) {
            $errors.Add("$key : the gold chevron only passes through $($bandGold.Count) colour(s)")
        }
        if ($bandPixels -eq 0) { $errors.Add("$key : no chevron pixel was repainted") }
        $idleBmp = Read-Bitmap $idleOut
        $idleBandOk = $true
        $idleBandSeen = @{}
        for ($y = 11; $y -le 12; $y++) {
            for ($x = 3; $x -le 12; $x++) {
                $o = $idleBmp.GetPixel($x, $y)
                $k = '{0},{1},{2}' -f $o.R, $o.G, $o.B
                $idleBandSeen[$k] = $true
                $ok = $false
                foreach ($c in $BandIdle) { if ($c[0] -eq $o.R -and $c[1] -eq $o.G -and $c[2] -eq $o.B) { $ok = $true } }
                if (-not $ok) { $idleBandOk = $false }
            }
        }
        $idleBmp.Dispose()
        if (-not $idleBandOk) { $errors.Add("$key : the idle chevron band is not on the casing's rest colours") }

        Write-Host ("   protected     : {0} pixel(s) changed inside the black window" -f $protectedChanged)
        Write-Host ("   chevrons      : {0} pixel(s), {1} colour set(s) over the strip, idle on rest colours: {2}" -f
            $bandPixels, $bandSeen.Count, $idleBandOk)
        Write-Host ("   frame         : {0} of {1} tones repainted in the iridium ramp" -f $frameSeen.Count, $frameTones.Count)
        Write-Host ("   markers       : {0} pixel(s), {1} of {2} hues, {3} of {4} trail shades" -f
            $markerCount, $hueSeen.Count, $HueCount, $shadeSeen.Count, $MarkerShades.Count)
        $src.Dispose()
        $out.Dispose()
    }
}

Write-Host ''
if ($errors.Count -gt 0) {
    Write-Host 'PLASMA TURBINE FACE FAILED:' -ForegroundColor Red
    $errors | ForEach-Object { Write-Host "   $_" -ForegroundColor Red }
    exit 1
}
if ($WhatIf) {
    Write-Host 'What-if only: nothing written.' -ForegroundColor Yellow
    exit 0
}
Write-Host ("PLASMA TURBINE FACE DONE: {0} face(s) rebuilt" -f $Table.Count) -ForegroundColor Green
