# Probe: are MI's own buckets a re-tint of GregTech's? Compare, for every fluid both sides have
# under the same name+mask, the per-cell TONE RANK (not the absolute colour). If body ranks match
# 118/118 the drawings are the same shape and only the palette differs.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'.Replace('\.env\gradle', '\.env\.gradle')

function Down16([string]$Path) {
    $b = [System.Drawing.Bitmap]::FromFile($Path)
    $sx = $b.Width / 16; $sy = $b.Height / 16
    $arr = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { $arr[$x, $y] = $b.GetPixel([int]($x * $sx), [int]($y * $sy)).ToArgb() } }
    $b.Dispose()
    return , $arr
}
function Bytes16([byte[]]$Bytes) {
    $ms = New-Object System.IO.MemoryStream(, $Bytes)
    $b = [System.Drawing.Bitmap]::FromStream($ms)
    $arr = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { $arr[$x, $y] = $b.GetPixel($x, $y).ToArgb() } }
    $b.Dispose(); $ms.Dispose()
    return , $arr
}
function MaskOf($arr) {
    $s = ''
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { $raw = $arr[$x, $y]; if ([System.Drawing.Color]::FromArgb($raw).A -gt 0) { $s += '#' } else { $s += '.' } }
        $s += '|'
    }
    return $s
}

# ---- GT: build the invariant-body map per mask, and record rank ladder of grey body tones ----
$Gt = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $Gt[$f.BaseName] = @{ Name = $f.BaseName; Px = (Down16 $f.FullName); Mask = '' }
}
foreach ($k in $Gt.Keys) { $Gt[$k].Mask = (MaskOf $Gt[$k].Px) }
$GtByMask = @{}
foreach ($k in $Gt.Keys) { $m = $Gt[$k].Mask; if (-not $GtByMask.ContainsKey($m)) { $GtByMask[$m] = New-Object System.Collections.Generic.List[string] }; $GtByMask[$m].Add($k) }

# ---- MI side ----
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$Mi = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $Mi[[System.IO.Path]::GetFileNameWithoutExtension($e.FullName)] = (Bytes16 $ms.ToArray())
    $ms.Dispose()
}
$zip.Dispose()

$Both = @()
foreach ($n in $Mi.Keys) {
    $gn = $n + '_bucket'
    if ($Gt.ContainsKey($gn)) {
        if ($Gt[$gn].Mask -eq (MaskOf $Mi[$n])) { $Both += $n }
    }
}
Write-Output ("same-name same-mask fluids: {0}" -f $Both.Count)

# Body cells: opaque cells whose value is identical across every GT bucket of that mask.
$BodyCellsByMask = @{}
foreach ($m in $GtByMask.Keys) {
    $cells = @()
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $hist = @{}
            foreach ($k in $GtByMask[$m]) { $v = $Gt[$k].Px[$x, $y]; if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }; $hist[$v]++ }
            if ($hist.Count -eq 1) { $raw = $Gt[$GtByMask[$m][0]].Px[$x, $y]; if ([System.Drawing.Color]::FromArgb($raw).A -gt 0) { $cells += , @($x, $y) } }
        }
    }
    $BodyCellsByMask[$m] = $cells
}

$Tally = @{}
foreach ($n in $Both) {
    $m = $Gt[$n + '_bucket'].Mask
    $cells = $BodyCellsByMask[$m]
    # Build the per-side rank ladders from the tones actually present on the body cells.
    $gtTones = @{}; $miTones = @{}
    foreach ($c in $cells) {
        $g = [System.Drawing.Color]::FromArgb($Gt[($n + '_bucket')].Px[$c[0], $c[1]]).R
        $i = [System.Drawing.Color]::FromArgb($Mi[$n][$c[0], $c[1]]).R
        $gtTones[$g] = 0; $miTones[$i] = 0
    }
    $gtLadder = @($gtTones.Keys | Sort-Object)
    $miLadder = @($miTones.Keys | Sort-Object)
    $same = 0; $diff = 0
    foreach ($c in $cells) {
        $g = [System.Drawing.Color]::FromArgb($Gt[($n + '_bucket')].Px[$c[0], $c[1]]).R
        $i = [System.Drawing.Color]::FromArgb($Mi[$n][$c[0], $c[1]]).R
        if ([array]::IndexOf($gtLadder, $g) -eq [array]::IndexOf($miLadder, $i)) { $same++ } else { $diff++ }
    }
    $key = ('{0} gt={1} mi={2}' -f $cells.Count, ($gtLadder -join '/'), ($miLadder -join '/'))
    if (-not $Tally.ContainsKey($key)) { $Tally[$key] = 0 }
    $Tally[$key]++
    if (-not $Tally.ContainsKey('RANK')) { }
    if (-not $Tally.ContainsKey("rank $same/$($cells.Count)")) { $Tally["rank $same/$($cells.Count)"] = 0 }
    $Tally["rank $same/$($cells.Count)"]++
}
Write-Output ''
Write-Output '=== body tone ladders (GT vs MI) and rank-agreement tally ==='
foreach ($k in ($Tally.Keys | Sort-Object)) { if ($k -notlike 'rank*') { '  {0}  x{1}' -f $k, $Tally[$k] } }
Write-Output ''
foreach ($k in ($Tally.Keys | Sort-Object)) { if ($k -like 'rank*') { '  {0}  x{1}' -f $k, $Tally[$k] } }

Write-Output ''
Write-Output '=== per-fluid rank agreement (first 8) ==='
$k2 = 0
foreach ($n in ($Both | Sort-Object)) {
    $k2++
    if ($k2 -gt 8) { break }
    $m = $Gt[($n + '_bucket')].Mask
    $cells = $BodyCellsByMask[$m]
    $gtTones = @{}; $miTones = @{}
    foreach ($c in $cells) {
        $gtTones[[System.Drawing.Color]::FromArgb($Gt[($n + '_bucket')].Px[$c[0], $c[1]]).R] = 0
        $miTones[[System.Drawing.Color]::FromArgb($Mi[$n][$c[0], $c[1]]).R] = 0
    }
    $gl = @($gtTones.Keys | Sort-Object); $ml = @($miTones.Keys | Sort-Object)
    $s = 0
    foreach ($c in $cells) {
        if ([array]::IndexOf($gl, [System.Drawing.Color]::FromArgb($Gt[($n + '_bucket')].Px[$c[0], $c[1]]).R) -eq
            [array]::IndexOf($ml, [System.Drawing.Color]::FromArgb($Mi[$n][$c[0], $c[1]]).R)) { $s++ }
    }
    Write-Output ('  {0,-40} rank-match {1}/{2}   GT [{3}]  MI [{4}]' -f $n, $s, $cells.Count, ($gl -join ','), ($ml -join ','))
}
