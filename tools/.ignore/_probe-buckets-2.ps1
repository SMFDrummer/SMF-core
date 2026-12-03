# Probe: characterise GT-Refreshed buckets vs the 72 Modern Industrialization buckets.
# Read-only. Writes nothing into the pack.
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
    # NOTE: PowerShell 5.1 cannot parse a 2-D index written straight inside a method call
    # ([System.Drawing.Color]::FromArgb($arr[$x, $y]) is a parse error), so the cell is
    # read into a local first. Same trap as AGENT.md's "2-D array index" entry.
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

# ---- MI side: extract all 72 buckets ----
$Tmp = Join-Path $env:TEMP 'mi-buckets-probe'
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
$miEntries = @($zip.Entries | Where-Object { $_.FullName -match '^assets/modern_industrialization/textures/item/[^/]+_bucket\.png$' })
foreach ($e in $miEntries) {
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $Tmp ([System.IO.Path]::GetFileName($e.FullName))), $true)
}
$zip.Dispose()

$Mi = @{}
foreach ($f in (Get-ChildItem $Tmp -Filter '*.png')) {
    $arr = Down16 $f.FullName
    $Mi[($f.BaseName -replace '_bucket$', '')] = @{ Mask = (MaskOf $arr); Px = $arr; Path = $f.FullName }
}

# ---- GT side ----
$Gt = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $arr = Down16 $f.FullName
    $Gt[($f.BaseName -replace '_bucket$', '')] = @{ Mask = (MaskOf $arr); Px = $arr }
}

Write-Output ("MI buckets = {0}   GT buckets = {1}" -f $Mi.Count, $Gt.Count)

# mask label lookup
$maskNames = @{}
$i = 0
foreach ($k in ($Mi.Keys | Sort-Object)) {
    $m = $Mi[$k].Mask
    if (-not $maskNames.ContainsKey($m)) { $maskNames[$m] = "M$i"; $i++ }
}
Write-Output ''
Write-Output '=== MI mask groups ==='
foreach ($m in $maskNames.Keys) {
    $members = @($Mi.Keys | Where-Object { $Mi[$_].Mask -eq $m } | Sort-Object)
    Write-Output ("  {0}: {1} bucket(s)" -f $maskNames[$m], $members.Count)
    $names = @($members | ForEach-Object { $_ })
    for ($k = 0; $k -lt $names.Count; $k += 3) {
        $row = @()
        for ($j = 0; $j -lt 3; $j++) { if ($k + $j -lt $names.Count) { $row += ('{0,-30}' -f $names[$k + $j]) } }
        Write-Output ('      ' + ($row -join ''))
    }
}

Write-Output ''
Write-Output '=== same-name GT donor availability & mask agreement ==='
$direct = 0; $maskMismatch = 0; $noDonor = 0
$rows = @()
foreach ($n in ($Mi.Keys | Sort-Object)) {
    $mm = $Mi[$n].Mask
    if ($Gt.ContainsKey($n)) {
        if ($Gt[$n].Mask -eq $mm) { $direct++; $rows += ('  DIRECT   {0,-40} mask {1}' -f $n, $maskNames[$mm]) }
        else {
            $maskMismatch++
            $gm = '?'
            foreach ($mk in $maskNames.Keys) { if ($mk -eq $Gt[$n].Mask) { $gm = $maskNames[$mk] } }
            $rows += ('  MASKMISM {0,-40} MI {1} GT {2}' -f $n, $maskNames[$mm], $gm)
        }
    }
    else { $noDonor++; $rows += ('  NOGT     {0,-40} mask {1}' -f $n, $maskNames[$mm]) }
}
$rows | ForEach-Object { Write-Output $_ }
Write-Output ''
Write-Output ("DIRECT={0}  MASKMISM={1}  NOGT={2}" -f $direct, $maskMismatch, $noDonor)
