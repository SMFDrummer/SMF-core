<#
Ported the four Modern Industrialization hammers to GregTech's look, verbatim.

GregTech does not ship a native 16x16 texture for these items: the only copy in the
Refreshed tree is the 128x128 root export. Rather than resample (which would smear the
pixel art), the script first proves that the export is a clean 8x nearest-neighbour
blow-up of a 16x16 original -- every one of the 256 blocks of 8x8 pixels must be
uniform -- and then samples one pixel per block. That is a lossless round trip, and the
script re-inflates the result and compares it back to the source to prove it.

Usage:
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-hammers.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-hammers.ps1 -Name iron_hammer
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-hammers.ps1 -WhatIf
#>
[CmdletBinding()]
param(
    [string]$Name,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path $PSScriptRoot -Parent
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$PackRoot   = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$ItemDir    = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'hammers-before/pack'

$Size  = 16
$Scale = 8

# id -> md5 of the 128x128 GregTech root export. Pinned so a different GregTech build
# cannot silently swap the art underneath us.
$Table = [ordered]@{
    'iron_hammer'      = @{ Md5 = 'A08801D57E0FC5ABA0D37BF9053E6796' }
    'steel_hammer'     = @{ Md5 = '15521C348B583A765D6F0C8563F70573' }
    'diamond_hammer'   = @{ Md5 = 'A289F9495A5D97615B8848C3326F8441' }
    'netherite_hammer' = @{ Md5 = 'EEDA3F6F43BE9EBA2D45D2AB26870184' }
}

$script:Errors = New-Object System.Collections.Generic.List[string]

function Backup-File {
    param([string]$Path, [string]$Rel)
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path $dest) { return }        # never overwrite an existing rollback copy
    $dir = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item $Path $dest -Force
}

function ConvertTo-Downsampled {
    <#
    Samples one pixel per 8x8 block. Returns $null when the source is not a clean
    nearest-neighbour blow-up, so the caller can fail loudly instead of writing mush.
    #>
    param([System.Drawing.Bitmap]$Source)

    $bad = 0
    for ($cy = 0; $cy -lt $Size; $cy++) {
        for ($cx = 0; $cx -lt $Size; $cx++) {
            $first = $Source.GetPixel($cx * $Scale, $cy * $Scale)
            $uniform = $true
            for ($dy = 0; $dy -lt $Scale -and $uniform; $dy++) {
                for ($dx = 0; $dx -lt $Scale; $dx++) {
                    $c = $Source.GetPixel($cx * $Scale + $dx, $cy * $Scale + $dy)
                    if ($c.ToArgb() -ne $first.ToArgb()) { $uniform = $false; break }
                }
            }
            if (-not $uniform) { $bad++ }
        }
    }
    if ($bad -ne 0) { return @{ Bad = $bad; Bitmap = $null } }

    $out = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $out.SetPixel($x, $y, $Source.GetPixel($x * $Scale, $y * $Scale))
        }
    }
    return @{ Bad = 0; Bitmap = $out }
}

function Test-RoundTrip {
    param([System.Drawing.Bitmap]$Small, [System.Drawing.Bitmap]$Source)

    $diff = 0
    for ($y = 0; $y -lt ($Size * $Scale); $y++) {
        for ($x = 0; $x -lt ($Size * $Scale); $x++) {
            $a = $Source.GetPixel($x, $y)
            $b = $Small.GetPixel([int][math]::Floor($x / $Scale), [int][math]::Floor($y / $Scale))
            if ($a.ToArgb() -ne $b.ToArgb()) { $diff++ }
        }
    }
    return $diff
}

function Get-PaletteSummary {
    param([System.Drawing.Bitmap]$Bitmap)

    $tally = @{}
    $opaque = 0
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $c = $Bitmap.GetPixel($x, $y)
            if ($c.A -gt 0) { $opaque++ }
            $k = '{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A
            if ($tally.ContainsKey($k)) { $tally[$k]++ } else { $tally[$k] = 1 }
        }
    }
    return @{ Opaque = $opaque; Colours = $tally.Keys.Count }
}

$targets = @()
foreach ($key in $Table.Keys) {
    if ($Name -and $key -ne $Name) { continue }
    $targets += $key
}
if ($targets.Count -eq 0) { throw "no entry matches -Name '$Name'" }

foreach ($id in $targets) {
    $spec = $Table[$id]
    Write-Host "== $id"

    $srcRel  = "$id.png"
    $srcPath = Join-Path $GtRoot $srcRel
    if (-not (Test-Path $srcPath)) {
        $script:Errors.Add("$id : GregTech root export not found at $srcRel")
        continue
    }

    $srcInfo = Get-Item $srcPath
    $srcMd5  = (Get-FileHash $srcPath -Algorithm MD5).Hash
    if ($srcMd5 -ne $spec.Md5) {
        $script:Errors.Add("$id : source md5 $srcMd5, expected $($spec.Md5) -- re-verify the art before porting")
        continue
    }
    Write-Host ("   source : {0}  {1} B  {2}" -f $srcRel, $srcInfo.Length, $srcMd5)

    # GregTech's hammers are static: a stray .mcmeta would mean the art is not the plain
    # sprite this script assumes.
    $srcMcmeta = "$srcPath.mcmeta"
    if (Test-Path $srcMcmeta) {
        $script:Errors.Add("$id : GregTech ships a .mcmeta next to the export, so it is animated and 'static' no longer holds")
        continue
    }

    $bmpSrc = [System.Drawing.Bitmap]::FromFile((Resolve-Path $srcPath).Path)
    try {
        if ($bmpSrc.Width -ne ($Size * $Scale) -or $bmpSrc.Height -ne ($Size * $Scale)) {
            $script:Errors.Add("$id : expected a $($Size * $Scale)px export, got $($bmpSrc.Width)x$($bmpSrc.Height)")
            continue
        }

        $down = ConvertTo-Downsampled -Source $bmpSrc
        if ($down.Bad -ne 0) {
            $script:Errors.Add("$id : export is not a clean ${Scale}x blow-up ($($down.Bad) of 256 blocks are not uniform) -- refusing to resample")
            continue
        }
        $bmpSmall = $down.Bitmap
        try {
            $rt = Test-RoundTrip -Small $bmpSmall -Source $bmpSrc
            if ($rt -ne 0) {
                $script:Errors.Add("$id : round trip differs in $rt pixel(s) -- the downsample is lossy")
                continue
            }
            $pal = Get-PaletteSummary -Bitmap $bmpSmall
            if ($pal.Opaque -eq 0) {
                $script:Errors.Add("$id : downsample came out fully transparent")
                continue
            }
            Write-Host ("   sample : {0}x{0}, {1} opaque px, {2} colour(s), round trip 0 diff" -f $Size, $pal.Opaque, $pal.Colours)

            $texPath = Join-Path $ItemDir "$id.png"
            $mcmeta  = "$texPath.mcmeta"
            if ($WhatIf) {
                Write-Host "   [whatif] would write $texPath"
                if (Test-Path $mcmeta) { Write-Host "   [whatif] would delete stale $mcmeta" }
                continue
            }

            if (-not (Test-Path $ItemDir)) { New-Item -ItemType Directory -Path $ItemDir -Force | Out-Null }
            if (Test-Path $texPath) { Backup-File -Path $texPath -Rel "textures/item/$id.png" }

            # Write beside the target and move it in: GDI+ keeps a lock on the file it saved.
            $tmp = Join-Path $env:TEMP "smfcore-$id-hammer.png"
            if (Test-Path $tmp) { Remove-Item $tmp -Force }
            $bmpSmall.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
            Move-Item $tmp $texPath -Force

            if (Test-Path $mcmeta) { Remove-Item $mcmeta -Force; Write-Host "   stale .mcmeta removed" }

            # --- verification -------------------------------------------------------
            $chk = [System.Drawing.Bitmap]::FromFile($texPath)
            try {
                if ($chk.Width -ne $Size -or $chk.Height -ne $Size) {
                    $script:Errors.Add("$id : written texture is $($chk.Width)x$($chk.Height)") }
                for ($y = 0; $y -lt $Size; $y++) {
                    for ($x = 0; $x -lt $Size; $x++) {
                        if ($chk.GetPixel($x, $y).ToArgb() -ne $bmpSmall.GetPixel($x, $y).ToArgb()) {
                            $script:Errors.Add("$id : written texture differs from the downsample at $x,$y")
                            $y = $Size; break
                        }
                    }
                }
            } finally { $chk.Dispose() }

            if (Test-Path $mcmeta) { $script:Errors.Add("$id : a .mcmeta survived next to the texture") }
            Write-Host ("   wrote  : {0}  {1} B  {2}" -f $texPath, (Get-Item $texPath).Length, (Get-FileHash $texPath -Algorithm MD5).Hash)
        } finally { $bmpSmall.Dispose() }
    } finally { $bmpSrc.Dispose() }
}

Write-Host ''
if ($script:Errors.Count -gt 0) {
    Write-Host 'HAMMER PORT FAILED:'
    foreach ($e in $script:Errors) { Write-Host "   ! $e" }
    exit 1
}
Write-Host "HAMMER PORT DONE: $($targets.Count) hammer(s) now carry GregTech's texture verbatim"
