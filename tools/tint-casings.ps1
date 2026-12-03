<#
Casts GregTech casing textures in a material colour, the way GregTech itself does it.

GregTech ships each casing as a GREY TEMPLATE and multiplies it by the material colour at
render time (MaterialBlock -> getLayerARGB, out = template * colour / 255). SMF Core has no
such tint hook on a plain block model, so the multiplication is baked into the PNG here and
the result reads as "the same casing, cast from that metal".

Colouring rule: out = source * tint / 255, per channel, alpha untouched.

This script ALWAYS reads the pristine GregTech textures, never its own output, so it is
idempotent and cannot drift by re-tinting.

Do not merge this into tools/build-gt-ctm-casing.ps1: that script asserts the pack textures
are byte-identical copies of GregTech's, so the two must stay separate and this one must run
AFTER it (see the [post] list in tools/build-gt-pack.ps1).
#>
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path $PSScriptRoot -Parent
$GtTex    = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures'
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets'
$Backup   = Join-Path $env:TEMP 'casing-tint-before/pack'

# Each entry: the pristine GregTech source, the pack file to write, and the tint.
#   blastproof_casing  -> tungsten 0x3B3A32 / titanium 0xED8EEA / stainless 0xEDEDFD blended
#                         50/25/25 dark-dominant = (148,124,147) #947C93 (chosen by the user)
#   steel_machine_casing -> GregTech steel .color(0xA7A7A7) (FirstDegreeMaterials.java:626)
$Table = [ordered]@{
    'blastproof_casing' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/hpca/computer_casing/side.png'
        Md5 = 'B754B324440FB76827DDF53A89A0DEF0'; Tones = 10
        R = 148; G = 124; B = 147
    }
    'blastproof_casing_ctm' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/hpca/computer_casing/side_ctm.png'
        Md5 = 'FFB4661C9F36D83D1F72D6F6821317D3'; Tones = 10
        R = 148; G = 124; B = 147
    }
    'blastproof_casing_cap' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/hpca/computer_casing/top.png'
        Md5 = '903EEA2A8023B6CC204D0BA01F084BEE'; Tones = 9
        R = 148; G = 124; B = 147
    }
    'blastproof_casing_cap_ctm' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/hpca/computer_casing/top_ctm.png'
        Md5 = '69B30AD81E2DD1C048EE7A067B44A6ED'; Tones = 9
        R = 148; G = 124; B = 147
    }
    'steel_machine_casing' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/solid/machine_casing_solid_steel.png'
        Md5 = 'BBD1EACC5C43AE6A7DEC3C9F2B578D6F'
        R = 0xA7; G = 0xA7; B = 0xA7
    }
    'steel_machine_casing_ctm' = @{
        Ns = 'modern_industrialization'
        Src = 'block/casings/solid/machine_casing_solid_steel_ctm.png'
        Md5 = 'B6D752BD1CD3B0C3BA06CFA997B3E349'
        R = 0xA7; G = 0xA7; B = 0xA7
    }
}

$errors = New-Object System.Collections.Generic.List[string]

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path $Backup $Rel
    if (Test-Path $dest) { return }          # never overwrite a rollback copy
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -Path $Path -Destination $dest -Force
}

function Get-ToneStats {
    param([System.Drawing.Bitmap]$Bmp)
    $tones = @{}
    $sum = 0.0
    $count = 0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -le 0) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            $tones[$k] = 1 + [int]$tones[$k]
            $sum += 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
            $count++
        }
    }
    return [pscustomobject]@{ Tones = $tones.Count; Mean = ($sum / $count) }
}

function Convert-Pixel {
    param([int]$v, [int]$tint)
    return [int][math]::Round($v * $tint / 255.0)
}

foreach ($id in $Table.Keys) {
    if ($Name -and $id -ne $Name) { continue }
    $spec = $Table[$id]
    $srcPath = Join-Path $GtTex $spec.Src
    $dstPath = Join-Path $PackRoot "$($spec.Ns)/textures/block/$id.png"

    if (-not (Test-Path $srcPath)) { $errors.Add("source missing: $($spec.Src)"); continue }
    $srcMd5 = (Get-FileHash -Path $srcPath -Algorithm MD5).Hash
    if ($srcMd5 -ne $spec.Md5) { $errors.Add("$($spec.Src) md5 $srcMd5 != $($spec.Md5)"); continue }

    $bmpSrc = [System.Drawing.Bitmap]::FromFile((Resolve-Path $srcPath).Path)
    if ($bmpSrc.PixelFormat -ne [System.Drawing.Imaging.PixelFormat]::Format32bppArgb) {
        $tmp = New-Object System.Drawing.Bitmap($bmpSrc.Width, $bmpSrc.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($tmp)
        $g.DrawImageUnscaled($bmpSrc, 0, 0)
        $g.Dispose()
        $bmpSrc.Dispose()
        $bmpSrc = $tmp
    }

    $stats = Get-ToneStats -Bmp $bmpSrc
    if ($spec.ContainsKey('Tones') -and $stats.Tones -ne $spec.Tones) {
        $errors.Add("$id source has $($stats.Tones) tones, expected $($spec.Tones)")
    }

    $w = $bmpSrc.Width
    $h = $bmpSrc.Height
    $bmpOut = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

    $sumOut = 0.0
    $countOut = 0
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $bmpSrc.GetPixel($x, $y)
            if ($c.A -le 0) { $bmpOut.SetPixel($x, $y, $c); continue }
            $nr = Convert-Pixel -v $c.R -tint $spec.R
            $ng = Convert-Pixel -v $c.G -tint $spec.G
            $nb = Convert-Pixel -v $c.B -tint $spec.B
            $bmpOut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $nr, $ng, $nb))
            $sumOut += 0.2126 * $nr + 0.7152 * $ng + 0.0722 * $nb
            $countOut++
        }
    }

    $tintLabel = '#{0:X2}{1:X2}{2:X2}' -f $spec.R, $spec.G, $spec.B

    if ($WhatIf) {
        Write-Host ("  {0,-26} tint {1}  {2}x{3}  mean lum {4,6:N1} -> {5,6:N1}" -f $id, $tintLabel, $w, $h, $stats.Mean, ($sumOut / $countOut))
        $bmpOut.Dispose()
        $bmpSrc.Dispose()
        continue
    }

    Backup-File -Path $dstPath -Rel "$($spec.Ns)/$id.png"
    $dstDir = Split-Path $dstPath -Parent
    if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }

    $tempOut = Join-Path $env:TEMP "$id.tinted.png"
    $bmpOut.Save($tempOut, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmpOut.Dispose()
    $bmpSrc.Dispose()

    Copy-Item -Path $tempOut -Destination $dstPath -Force
    Remove-Item $tempOut -Force

    # --- verify what is now on disk ------------------------------------------------
    $bmpChk = [System.Drawing.Bitmap]::FromFile((Resolve-Path $dstPath).Path)
    if ($bmpChk.Width -ne $w -or $bmpChk.Height -ne $h) { $errors.Add("$id size $($bmpChk.Width)x$($bmpChk.Height) != ${w}x${h}") }
    $checkSum = 0.0
    $checkCount = 0
    for ($y = 0; $y -lt $bmpChk.Height; $y++) {
        for ($x = 0; $x -lt $bmpChk.Width; $x++) {
            $c = $bmpChk.GetPixel($x, $y)
            if ($c.A -le 0) { continue }
            $checkSum += 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
            $checkCount++
        }
    }
    $bmpChk.Dispose()
    $checkMean = $checkSum / $checkCount
    if ([math]::Abs($checkMean - ($sumOut / $countOut)) -gt 1.0) {
        $errors.Add(("{0} mean lum {1:N1} != expected {2:N1}" -f $id, $checkMean, ($sumOut / $countOut)))
    }

    $newSize = (Get-Item $dstPath).Length
    $newMd5 = (Get-FileHash -Path $dstPath -Algorithm MD5).Hash
    if ($newMd5 -eq $spec.Md5) { $errors.Add("$id md5 still equals the untinted source") }

    Write-Host ("  {0,-26} tint {1}  {2,5} B  md5 {3}  mean lum {4,6:N1} -> {5,6:N1}" -f $id, $tintLabel, $newSize, $newMd5, $stats.Mean, $checkMean)
}

if ($errors.Count -gt 0) {
    Write-Host ''
    foreach ($e in $errors) { Write-Host "  ! $e" }
    Write-Host "CASING TINT FAILED: $($errors.Count) problem(s)"
    exit 1
}

if ($WhatIf) {
    Write-Host ''
    Write-Host 'CASING TINT (what if): nothing written'
} else {
    Write-Host ''
    Write-Host 'CASING TINT DONE: casing textures cast in their material colour'
}
