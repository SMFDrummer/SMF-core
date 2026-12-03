# Probe: enumerate every GregTech material_sets template (the white models GT tints with
# material colour) and find which ones Modern Industrialization's four fluid templates can
# stand in for. Read-only.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root = Split-Path -Parent $PSScriptRoot
$Sets = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\material_sets'
$OutDir = Join-Path $env:TEMP 'fluid-tpl-probe'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Get-Cell {
    param([System.Drawing.Bitmap]$Bmp, [int]$X, [int]$Y)
    return $Bmp.GetPixel($X, $Y)
}

function Get-Mask {
    param([System.Drawing.Bitmap]$Bmp)
    $sb = New-Object System.Text.StringBuilder
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = Get-Cell $Bmp $x $y
            [void]$sb.Append($(if ($c.A -gt 0) { '#' } else { '.' }))
        }
    }
    return $sb.ToString()
}

Write-Output '=== every GT material_sets template ==='
$Rows = @()
foreach ($f in @(Get-ChildItem -LiteralPath $Sets -Recurse -File -Filter '*.png')) {
    $rel = $f.FullName.Substring($Sets.Length + 1)
    $b = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $w = $b.Width; $h = $b.Height
    $nz = 0; $chroma = 0; $maxC = 0; $minA = 256; $maxA = -1
    $hist = @{}
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = Get-Cell $b $x $y
            if ($c.A -eq 0) { continue }
            $nz++
            if ($c.A -lt $minA) { $minA = $c.A }
            if ($c.A -gt $maxA) { $maxA = $c.A }
            $m = [Math]::Max($c.R, [Math]::Max($c.G, $c.B))
            if ($m -gt $maxC) { $maxC = $m }
            if (-not ($c.R -eq $c.G -and $c.G -eq $c.B)) { $chroma++ }
            $k = '{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A
            if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
        }
    }
    $msig = Get-Mask $b
    $b.Dispose()
    $Rows += [pscustomobject]@{
        Template = $rel; W = $w; H = $h; Frames = [int]($h / $w); Opaque = $nz
        Colors = $hist.Count; Chroma = $chroma; MaxComp = $maxC; AlphaMin = $minA; AlphaMax = $maxA
        MaskHash = [BitConverter]::ToString(([System.Security.Cryptography.SHA1]::Create().ComputeHash(
                    [System.Text.Encoding]::ASCII.GetBytes($msig)))).Replace('-', '').Substring(0, 12)
    }
}
$Rows | Sort-Object Template | Format-Table -AutoSize | Out-String -Width 200 | Write-Output
$Rows | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $OutDir 'gt-templates.csv')

Write-Output ''
Write-Output '=== GT templates whose alpha mask equals one of MI''s four ==='
$MiJar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$Tmp = Join-Path $OutDir 'mi'
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
$z = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
foreach ($e in @($z.Entries | Where-Object { $_.FullName -match '^assets/modern_industrialization/textures/fluid/template/.+\.png$' })) {
    $dst = Join-Path $Tmp ([System.IO.Path]::GetFileName($e.FullName))
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dst, $true)
}
$z.Dispose()

$MiMask = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $Tmp -File -Filter '*.png')) {
    $b = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $MiMask[$f.BaseName] = @{ W = $b.Width; H = $b.Height; Mask = (Get-Mask $b) }
    $b.Dispose()
}
foreach ($k in $MiMask.Keys) {
    $sig = $MiMask[$k].Mask
    $h = [BitConverter]::ToString(([System.Security.Cryptography.SHA1]::Create().ComputeHash(
                [System.Text.Encoding]::ASCII.GetBytes($sig)))).Replace('-', '').Substring(0, 12)
    $names = @($Rows | Where-Object { $_.W -eq $MiMask[$k].W -and $_.H -eq $MiMask[$k].H })
    $eq = @($names | Where-Object { $_.MaskHash -eq $h } | ForEach-Object { $_.Template })
    Write-Output ("  MI {0,-13} {1,3}x{2,-3} same-size GT candidates = {3} ; identical mask = {4}" -f `
            $k, $MiMask[$k].W, $MiMask[$k].H, $names.Count, ($(if ($eq.Count) { $eq -join ', ' } else { 'NONE' })))
}

Write-Output ''
Write-Output '=== MI template colour tables (first frame only) ==='
foreach ($k in @('water_like', 'lava_like', 'steam_like', 'plasma_like')) {
    $p = Join-Path $Tmp "$k.png"
    if (-not (Test-Path -LiteralPath $p)) { continue }
    $b = [System.Drawing.Bitmap]::FromFile($p)
    $hist = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $c = Get-Cell $b $x $y
            if ($c.A -eq 0) { continue }
            $kk = '{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A
            if ($hist.ContainsKey($kk)) { $hist[$kk]++ } else { $hist[$kk] = 1 }
        }
    }
    $b.Dispose()
    Write-Output ("  {0} ({1} colors in frame 0):" -f $k, $hist.Count)
    $hist.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 8 | ForEach-Object {
        Write-Output ("      {0,-22} x{1}" -f $_.Key, $_.Value)
    }
}
Write-Output ''
Write-Output ("DONE -> {0}" -f $OutDir)
