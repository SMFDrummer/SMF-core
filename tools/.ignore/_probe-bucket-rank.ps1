# Probe: is the liquid shading of GregTech's buckets a FIXED per-cell luminance rank?
# If yes, a bucket can be repainted onto a different fluid by rank alone, with no guessing.
# Read-only.
Add-Type -AssemblyName System.Drawing
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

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
    Write-Output ("################ GT mask group: {0} bucket(s) ################" -f $grp.Count)

    # Body cells = cells that are the SAME in every bucket of the group (mode tone, zero variance).
    # Liquid cells = everything else that is opaque.
    $Body = New-Object 'bool[,]' 16, 16
    $Liquid = New-Object 'bool[,]' 16, 16
    $BodyTone = New-Object 'int[,]' 16, 16
    $opaque = New-Object 'int[,]' 16, 16
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $hist = @{}
            foreach ($it in $grp) {
                $v = $it.Px[$x, $y]
                if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }
                $hist[$v] = $hist[$v] + 1
            }
            $best = $hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
            $raw = $best.Key
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -eq 0) { continue }
            if ($hist.Count -eq 1) { $Body[$x, $y] = $true; $BodyTone[$x, $y] = $c.R }
            else { $Liquid[$x, $y] = $true }
        }
    }
    $nBody = 0; $nLiq = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            if ($Body[$x, $y]) { $nBody++ }
            if ($Liquid[$x, $y]) { $nLiq++ }
        }
    }
    Write-Output ("  strictly-invariant body cells = {0}   variant (liquid) cells = {1}" -f $nBody, $nLiq)

    # For every bucket: rank its liquid cells by luminance.
    # Then check that the ordering (rank index per cell) is identical for all buckets.
    $liqCells = New-Object System.Collections.Generic.List[object]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) { if ($Liquid[$x, $y]) { $liqCells.Add(@($x, $y)) } }
    }

    $signatures = @{}
    foreach ($it in $grp) {
        $rows = @()
        foreach ($cell in $liqCells) {
            $raw = $it.Px[$cell[0], $cell[1]]
            $c = [System.Drawing.Color]::FromArgb($raw)
            $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
            $rows += [pscustomobject]@{ Cell = ("{0},{1}" -f $cell[0], $cell[1]); Lum = $lum; RGB = ('{0},{1},{2}' -f $c.R, $c.G, $c.B) }
        }
        $sorted = @($rows | Sort-Object Lum -Descending)
        # signature = the cell order produced by luminance sorting; ties keep input order, so also
        # record the rounded luminance of each to catch near-ties that flip.
        $sig = (@($sorted | ForEach-Object { $_.Cell }) -join ' ')
        if (-not $signatures.ContainsKey($sig)) { $signatures[$sig] = @() }
        $signatures[$sig] += , $it.Name
    }
    Write-Output ("  distinct luminance-orderings across the group = {0}" -f $signatures.Count)
    $k = 0
    foreach ($sig in ($signatures.Keys | Sort-Object { - $signatures[$_].Count })) {
        $k++
        if ($k -le 3) {
            Write-Output ("    ordering #{0}: {1} bucket(s), e.g. {2}" -f $k, $signatures[$sig].Count, (($signatures[$sig] | Select-Object -First 4) -join ', '))
            Write-Output ("      {0}" -f $sig)
        }
    }

    # Distinct tone counts per bucket, to size the ramp that a repaint needs.
    $counts = @{}
    foreach ($it in $grp) {
        $set = @{}
        foreach ($cell in $liqCells) {
            $raw = $it.Px[$cell[0], $cell[1]]
            $c = [System.Drawing.Color]::FromArgb($raw)
            $set[('{0},{1},{2}' -f $c.R, $c.G, $c.B)] = $true
        }
        $n = $set.Count
        if (-not $counts.ContainsKey($n)) { $counts[$n] = 0 }
        $counts[$n] = $counts[$n] + 1
    }
    Write-Output '  distinct liquid colours per bucket:'
    $counts.GetEnumerator() | Sort-Object Name | ForEach-Object { '     {0,2} colours -> {1,3} bucket(s)' -f $_.Key, $_.Value }

    # Print the canonical per-cell rank of the most common ordering.
    $topSig = ($signatures.GetEnumerator() | Sort-Object { - $_.Value.Count } | Select-Object -First 1).Key
    $order = $topSig -split ' '
    $refBucket = $grp | Where-Object { $true } | Select-Object -First 1
    Write-Output '  canonical liquid cells, brightest first (rank: cell = tone in the first bucket):'
    for ($i = 0; $i -lt $order.Count; $i++) {
        $p = $order[$i] -split ','
        $raw = $refBucket.Px[[int]$p[0], [int]$p[1]]
        $c = [System.Drawing.Color]::FromArgb($raw)
        Write-Output ('     {0,2}: ({1,2},{2,2})  {3,3},{4,3},{5,3}' -f $i, [int]$p[0], [int]$p[1], $c.R, $c.G, $c.B)
    }
    Write-Output ''
}
