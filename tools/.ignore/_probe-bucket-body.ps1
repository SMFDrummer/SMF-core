# Probe: is the GregTech bucket body the SAME artwork as the MI bucket body, just at a
# different greyscale ramp? Compares, for each of the two alpha masks, the per-cell body tone
# of GT (mode over its group) against MI (mode over its group). Read-only.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$MiJar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

function Down16([string]$Path) {
    $b = [System.Drawing.Bitmap]::FromFile($Path)
    $sx = $b.Width / 16
    $sy = $b.Height / 16
    $arr = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $arr[$x, $y] = $b.GetPixel([int]($x * $sx), [int]($y * $sy)).ToArgb()
        }
    }
    $b.Dispose()
    return , $arr
}

function MaskOf($arr) {
    $s = ''
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $arr[$x, $y]
            $a = [System.Drawing.Color]::FromArgb($raw).A
            if ($a -gt 0) { $s = $s + '#' } else { $s = $s + '.' }
        }
        $s = $s + '|'
    }
    return $s
}

$Tmp = Join-Path $env:TEMP 'mi-buckets-probe'
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
foreach ($e in @($zip.Entries | Where-Object { $_.FullName -match '^assets/modern_industrialization/textures/item/[^/]+_bucket\.png$' })) {
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $Tmp ([System.IO.Path]::GetFileName($e.FullName))), $true)
}
$zip.Dispose()

$MiByMask = @{}
foreach ($f in (Get-ChildItem $Tmp -Filter '*.png')) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $MiByMask.ContainsKey($m)) { $MiByMask[$m] = @() }
    $MiByMask[$m] += , @{ Name = $f.BaseName; Px = $arr }
}
$GtByMask = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $GtByMask.ContainsKey($m)) { $GtByMask[$m] = @() }
    $GtByMask[$m] += , @{ Name = $f.BaseName; Px = $arr }
}

function ModeAndLiquid($grp) {
    $Mode = New-Object 'int[,]' 16, 16
    $Liquid = New-Object 'bool[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $hist = @{}
            foreach ($it in $grp) {
                $v = $it.Px[$x, $y]
                if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }
                $hist[$v] = $hist[$v] + 1
            }
            $best = $hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
            $Mode[$x, $y] = $best.Key
            foreach ($it in $grp) {
                if ($it.Px[$x, $y] -ne $best.Key) { $Liquid[$x, $y] = $true }
            }
        }
    }
    return @{ Mode = $Mode; Liquid = $Liquid }
}

foreach ($m in ($MiByMask.Keys | Sort-Object { - $MiByMask[$_].Count })) {
    $miG = $MiByMask[$m]
    Write-Output ("################ mask with {0} MI bucket(s), {1} GT bucket(s) ################" -f $miG.Count, $(if ($GtByMask.ContainsKey($m)) { $GtByMask[$m].Count } else { 0 }))
    $a = ModeAndLiquid $miG
    $b = ModeAndLiquid $GtByMask[$m]
    Write-Output "  (y)  MI body tone per cell      |  GT body tone per cell   [L = liquid, . = clear]"
    for ($y = 0; $y -lt 16; $y++) {
        $ls = ''
        $rs = ''
        for ($x = 0; $x -lt 16; $x++) {
            $rawM = $a.Mode[$x, $y]
            $cm = [System.Drawing.Color]::FromArgb($rawM)
            if ($cm.A -eq 0) { $ls = $ls + '  .' }
            elseif ($a.Liquid[$x, $y]) { $ls = $ls + '  L' }
            else { $ls = $ls + ('{0,3}' -f [int]$cm.R) }

            $rawG = $b.Mode[$x, $y]
            $cg = [System.Drawing.Color]::FromArgb($rawG)
            if ($cg.A -eq 0) { $rs = $rs + '  .' }
            elseif ($b.Liquid[$x, $y]) { $rs = $rs + '  L' }
            else { $rs = $rs + ('{0,3}' -f [int]$cg.R) }
        }
        Write-Output ('{0,3}  {1} | {2}' -f $y, $ls, $rs)
    }
    # Compare body cells only
    $diff = 0; $same = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $rawM = $a.Mode[$x, $y]; $cm = [System.Drawing.Color]::FromArgb($rawM)
            $rawG = $b.Mode[$x, $y]; $cg = [System.Drawing.Color]::FromArgb($rawG)
            if ($cm.A -eq 0 -or $cg.A -eq 0) { continue }
            if ($a.Liquid[$x, $y] -or $b.Liquid[$x, $y]) { continue }
            if ($cm.R -eq $cg.R) { $same++ } else { $diff++ }
        }
    }
    Write-Output ("  body cells identical tone: {0}   differing tone: {1}" -f $same, $diff)
    Write-Output ''
}
