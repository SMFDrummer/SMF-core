# Trim a Modern Industrialization machine's front overlay down to the panel that should survive.
#
# MI paints the whole 16x16 face; this pack only wants the machine's own panel to show, so
# everything outside the panel's rectangle is set to alpha 0 and the casing underneath shows
# through.  Inside the rectangle every pixel is copied verbatim - no recolouring, no redrawing.
#
# Animated overlays are 16 x (16 * frames) sprite strips; the rectangle is applied to every frame
# and the strip height is preserved, so the .mcmeta keeps working untouched.
#
# One entry per block.  This script owns only what its own table produces: never add entries for
# blocks another builder already generates (build-freezer-overlays.ps1 etc.).

param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$RepoRoot  = Split-Path -Parent $PSScriptRoot
$PackRoot  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets'
$MiRoot    = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/resources/assets/modern_industrialization'
$BackupRoot = Join-Path $env:TEMP 'machine-face-trim-before/pack'

# x0/y0/x1/y1 are inclusive pixel coordinates of the panel that survives, per 16x16 frame.
#
# Two machines used to live here and both have moved on:
#   distillation_tower  its panel was trimmed to x 2..13 / y 2..14 back when it still wore MI's
#                       full-face art; it now carries GregTech's distillation tower overlay verbatim
#                       (tools/build-machine-skins.ps1), so cropping it again would be wrong.
#   oil_drilling_rig    was trimmed to x 2..13 / y 2..13 to drop MI's four-tone grey outline; it now
#                       carries GregTech's fluid drilling rig face verbatim (same script), which has
#                       no such outline and a single 16x16 active frame instead of a 16x64 strip.
# Nothing is left to trim, so the table is empty and tools/build-gt-pack.ps1 no longer calls this.
# Keep the script around: it is the right tool the next time a machine needs its MI panel cropped.
$Table = [ordered]@{}

function Assert-File {
    param([string]$Path, [string]$Md5, [string]$Label)
    if (-not (Test-Path -LiteralPath $Path)) { throw "$Label not found: $Path" }
    $got = (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
    if ($got -ne $Md5) { throw "$Label has MD5 $got, expected $Md5" }
}

function Backup-File {
    param([string]$Path, [string]$Rel)
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

$keys = @($Table.Keys)
if ($Name) {
    if (-not $Table.Contains($Name)) { throw "unknown machine '$Name'; table has: $($keys -join ', ')" }
    $keys = @($Name)
}

Write-Host ''
Write-Host 'GregTech pack: trim machine faces to the panel'

foreach ($key in $keys) {
    $spec = $Table[$key]
    $srcDir = Join-Path $MiRoot $spec.Dir
    $outDir = Join-Path $PackRoot "$($spec.Ns)/$($spec.Dir)"
    Write-Host ''
    Write-Host "== $key"
    Write-Host ("   keep region      : x {0}..{1}  y {2}..{3}" -f $spec.X0, $spec.X1, $spec.Y0, $spec.Y1)

    # Every frame of every file must share one alpha mask, otherwise trimming frames independently
    # would make the machine jump the moment it starts running.
    $refMask = $null
    $stripHeights = @()
    foreach ($f in $spec.Files) {
        $path = Join-Path $srcDir $f.Name
        Assert-File $path $f.Md5 "$key/$($f.Name) source"
        $bmp = [System.Drawing.Bitmap]::FromFile($path)
        if ($bmp.Width -ne 16 -or ($bmp.Height % 16) -ne 0) {
            $bmp.Dispose()
            throw "$key/$($f.Name) is $($bmp.Width)x$($bmp.Height), expected 16 x (16 * frames)"
        }
        $frames = [int]($bmp.Height / 16)
        $stripHeights += $frames
        for ($fr = 0; $fr -lt $frames; $fr++) {
            $mask = New-Object 'bool[]' 256
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    if ($bmp.GetPixel($x, $fr * 16 + $y).A -ne 0) { $mask[$y * 16 + $x] = $true }
                }
            }
            if ($null -eq $refMask) {
                $refMask = $mask
            }
            else {
                $diff = 0
                for ($i = 0; $i -lt 256; $i++) { if ($refMask[$i] -ne $mask[$i]) { $diff++ } }
                if ($diff -ne 0) {
                    $bmp.Dispose()
                    throw "$key/$($f.Name) frame $fr has a different alpha mask ($diff px); trimming would make the face jump"
                }
            }
        }
        $bmp.Dispose()
    }
    $totalFrames = ($stripHeights | Measure-Object -Sum).Sum

    $kept = 0
    $dropped = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($x -ge $spec.X0 -and $x -le $spec.X1 -and $y -ge $spec.Y0 -and $y -le $spec.Y1) { $kept++ }
            elseif ($refMask[$y * 16 + $x]) { $dropped++ }
        }
    }
    if ($dropped -eq 0) { throw "$key has nothing outside the keep region; the rectangle is probably wrong" }
    Write-Host ("   panel pixels     : {0} kept per frame, {1} dropped to alpha 0   ({2} frame(s))" -f $kept, $dropped, $totalFrames)

    foreach ($f in $spec.Files) {
        $src = Join-Path $srcDir $f.Name
        $dst = Join-Path $outDir $f.Name
        if ($WhatIf) { Write-Host "   would write      : $($spec.Ns)/$($spec.Dir)/$($f.Name)"; continue }

        Backup-File $dst "assets/$($spec.Ns)/$($spec.Dir)/$($f.Name)"

        $bmp = [System.Drawing.Bitmap]::FromFile($src)
        $h = $bmp.Height
        $out = New-Object System.Drawing.Bitmap 16, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $frames = [int]($h / 16)
        for ($fr = 0; $fr -lt $frames; $fr++) {
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $yy = $fr * 16 + $y
                    if ($x -ge $spec.X0 -and $x -le $spec.X1 -and $y -ge $spec.Y0 -and $y -le $spec.Y1) {
                        $out.SetPixel($x, $yy, $bmp.GetPixel($x, $yy))
                    }
                    else {
                        $out.SetPixel($x, $yy, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
                    }
                }
            }
        }
        $bmp.Dispose()

        $dir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
        $tmp = Join-Path $env:TEMP ("trim-" + [guid]::NewGuid().ToString('N') + '.png')
        $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
        $out.Dispose()
        Move-Item -LiteralPath $tmp -Destination $dst -Force
        Write-Host ("   wrote            : {0,-26} {1} B" -f $f.Name, (Get-Item -LiteralPath $dst).Length)
    }
}

if ($WhatIf) { Write-Host ''; Write-Host 'WHATIF DONE (nothing written)'; return }

# ---- verification -----------------------------------------------------------
$problems = @()
foreach ($key in $keys) {
    $spec = $Table[$key]
    $srcDir = Join-Path $MiRoot $spec.Dir
    $outDir = Join-Path $PackRoot "$($spec.Ns)/$($spec.Dir)"
    foreach ($f in $spec.Files) {
        $src = [System.Drawing.Bitmap]::FromFile((Join-Path $srcDir $f.Name))
        $dst = [System.Drawing.Bitmap]::FromFile((Join-Path $outDir $f.Name))
        if ($dst.Height -ne $src.Height -or $dst.Width -ne 16) {
            $problems += "$key/$($f.Name) came out $($dst.Width)x$($dst.Height), expected 16x$($src.Height)"
        }
        for ($y = 0; $y -lt $src.Height; $y++) {
            $fy = $y % 16
            for ($x = 0; $x -lt 16; $x++) {
                $inside = ($x -ge $spec.X0 -and $x -le $spec.X1 -and $fy -ge $spec.Y0 -and $fy -le $spec.Y1)
                $a = $dst.GetPixel($x, $y)
                if (-not $inside) {
                    if ($a.A -ne 0) { $problems += "$key/$($f.Name) keeps a pixel outside the panel at $x,$y" }
                }
                else {
                    $b = $src.GetPixel($x, $y)
                    if ($a.ToArgb() -ne $b.ToArgb()) { $problems += "$key/$($f.Name) altered the panel at $x,$y" }
                }
            }
        }
        $src.Dispose()
        $dst.Dispose()
    }
}
if ($problems.Count -gt 0) {
    Write-Host ''
    Write-Host 'MACHINE FACE TRIM FAILED'
    $problems | Select-Object -First 10 | ForEach-Object { Write-Host "  ! $_" }
    throw "trim verification failed with $($problems.Count) problem(s)"
}

Write-Host ''
Write-Host "MACHINE FACE TRIM DONE: $($keys.Count) machine(s)"
