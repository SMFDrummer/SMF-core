# Probe: build the canonical GregTech bucket layout per alpha mask, and list which cells are
# liquid. Read-only.
Add-Type -AssemblyName System.Drawing
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0_7_Modern'
$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'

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

$ByMask = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $ByMask.ContainsKey($m)) { $ByMask[$m] = @() }
    $ByMask[$m] += , @{ Name = $f.BaseName; Px = $arr }
}

foreach ($m in $ByMask.Keys) {
    $grp = $ByMask[$m]
    Write-Output ("=== mask group with {0} bucket(s) ===" -f $grp.Count)
    # Mode value per cell
    $Mode = New-Object 'int[,]' 16, 16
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
        }
    }
    # Cells that ever differ from the mode = liquid cells
    $Liquid = New-Object 'bool[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            foreach ($it in $grp) {
                if ($it.Px[$x, $y] -ne $Mode[$x, $y]) { $Liquid[$x, $y] = $true }
            }
        }
    }
    $nLiq = 0
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { if ($Liquid[$x, $y]) { $nLiq++ } } }
    Write-Output ("liquid cells = {0}" -f $nLiq)
    Write-Output 'layout:  digit = greyscale tone (0=transparent, .=body), L = liquid'
    for ($y = 0; $y -lt 16; $y++) {
        $line = ''
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $Mode[$x, $y]
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -eq 0) { $line = $line + ' .' }
            elseif ($Liquid[$x, $y]) { $line = $line + ' L' }
            else { $line = $line + ('{0,2}' -f [int]($c.R / 32)) }
        }
        Write-Output ('{0,2} {1}' -f $y, $line)
    }
    # PowerShell 5.1 has no inline (for ...) subexpression, so accumulate into a list.
    $tones = @()
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $Mode[$x, $y]
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -gt 0 -and -not $Liquid[$x, $y]) { $tones += $c.R }
        }
    }
    Write-Output ('body tones (R): ' + (($tones | Sort-Object -Unique) -join ','))
    Write-Output ("examples: " + (($grp | Select-Object -First 6 | ForEach-Object { $_.Name }) -join ', '))
    Write-Output ''
}
