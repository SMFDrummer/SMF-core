# Probe: derive the common "bucket body" from GregTech-Refreshed's 434 *_bucket.png and
# report how many pixels each one repaints. Read-only, writes nothing.
Add-Type -AssemblyName System.Drawing
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Gt = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Files = @(Get-ChildItem $Gt -Filter '*_bucket.png' -File)

$All = @{}
foreach ($f in $Files) {
    $b = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $sx = $b.Width / 16
    $sy = $b.Height / 16
    $arr = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $arr[$x, $y] = $b.GetPixel([int]($x * $sx), [int]($y * $sy)).ToArgb()
        }
    }
    $b.Dispose()
    $All[$f.BaseName] = $arr
}

# Per cell, the most common ARGB value across all 434 buckets is the body colour.
$Ref = New-Object 'int[,]' 16, 16
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $hist = @{}
        foreach ($k in $All.Keys) {
            $v = $All[$k][$x, $y]
            if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }
            $hist[$v] = $hist[$v] + 1
        }
        $best = $hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
        $Ref[$x, $y] = $best.Key
    }
}

Write-Output '=== reference bucket body (mode per cell; value = R channel, . = transparent) ==='
for ($y = 0; $y -lt 16; $y++) {
    $line = ''
    for ($x = 0; $x -lt 16; $x++) {
        $raw = $Ref[$x, $y]
        $c = [System.Drawing.Color]::FromArgb($raw)
        if ($c.A -eq 0) { $line = $line + '   .' }
        else { $line = $line + ('{0,4}' -f $c.R) }
    }
    Write-Output ('{0,2} {1}' -f $y, $line)
}

Write-Output ''
Write-Output '=== repainted pixel count per bucket, grouped ==='
$Stats = @{}
foreach ($k in $All.Keys) {
    $n = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($All[$k][$x, $y] -ne $Ref[$x, $y]) { $n = $n + 1 }
        }
    }
    $Stats[$k] = $n
}
$Stats.GetEnumerator() | Group-Object Value | Sort-Object { [int]$_.Name } | ForEach-Object {
    '  {0,3} px: {1,3} bucket(s)   e.g. {2}' -f $_.Name, $_.Count, $_.Group[0].Key
}

Write-Output ''
Write-Output '=== which cells are EVER repainted (union over all buckets) ==='
$Union = New-Object 'int[,]' 16, 16
foreach ($k in $All.Keys) {
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($All[$k][$x, $y] -ne $Ref[$x, $y]) { $Union[$x, $y] = $Union[$x, $y] + 1 }
        }
    }
}
for ($y = 0; $y -lt 16; $y++) {
    $line = ''
    for ($x = 0; $x -lt 16; $x++) {
        $v = $Union[$x, $y]
        if ($v -eq 0) { $line = $line + '  .' }
        else { $line = $line + ('{0,3}' -f [int](100 * $v / 434)) }
    }
    Write-Output ('{0,2} {1}' -f $y, $line)
}
