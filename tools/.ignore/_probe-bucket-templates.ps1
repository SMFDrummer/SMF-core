# Probe: dump the two canonical GT bucket templates (body cells+tones, liquid cells+rank) and
# Modern Industrialization's own 72 bucket sprites from the jar, so a porter can be written
# against measured data instead of guesses. Read-only.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$Jar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'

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
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $arr[$x, $y]
            if ([System.Drawing.Color]::FromArgb($raw).A -gt 0) { $s += '#' } else { $s += '.' }
        }
        $s += '|'
    }
    return $s
}
function Lum($raw) {
    $c = [System.Drawing.Color]::FromArgb($raw)
    return 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
}

# ---------- GT side ----------
$Group = @{}
$GtNames = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $Group.ContainsKey($m)) { $Group[$m] = New-Object System.Collections.Generic.List[object]; $GtNames[$m] = New-Object System.Collections.Generic.List[string] }
    $Group[$m].Add(@{ Name = $f.BaseName; Px = $arr })
    $GtNames[$m].Add($f.BaseName)
}

$MaskId = 0
foreach ($m in $Group.Keys) {
    $MaskId++
    $grp = $Group[$m]
    Write-Output ("===== GT mask #{0}  ({1} buckets) =====" -f $MaskId, $grp.Count)
    # invariance
    $BodyCells = @(); $LiqCells = @()
    $BodyTone = @{}
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $hist = @{}
            foreach ($it in $grp) { $v = $it.Px[$x, $y]; if (-not $hist.ContainsKey($v)) { $hist[$v] = 0 }; $hist[$v]++ }
            if ([System.Drawing.Color]::FromArgb((($hist.GetEnumerator() | Select-Object -First 1).Key)).A -eq 0) { continue }
            if ($hist.Count -eq 1) { $BodyCells += ('{0},{1}' -f $x, $y); $BodyTone[('{0},{1}' -f $x, $y)] = [System.Drawing.Color]::FromArgb((($hist.GetEnumerator() | Select-Object -First 1).Key)).R } else { $LiqCells += , @($x, $y) }
        }
    }
    Write-Output ("  body cells = {0}   liquid cells = {1}" -f $BodyCells.Count, $LiqCells.Count)
    $bodyHues = @()
    foreach ($k in ($BodyTone.Keys | Sort-Object { [int]($_ -split ',')[1] }, { [int]($_ -split ',')[0] })) { $bodyHues += $BodyTone[$k] }
    $bodyDistinct = ($bodyHues | Sort-Object -Unique) -join ','
    Write-Output ("  body tone ladder = {0}" -f $bodyDistinct)
    Write-Output '  BODY (x,y=tone):'
    $line = ''
    foreach ($k in ($BodyTone.Keys | Sort-Object { [int]($_ -split ',')[1] }, { [int]($_ -split ',')[0] })) { $line += ('{0}={1}  ' -f $k, $BodyTone[$k]) }
    Write-Output ('    ' + $line)
    # canonical liquid ordering = most common luminance ordering
    $sigs = @{}
    foreach ($it in $grp) {
        $rows = @()
        foreach ($cell in $LiqCells) { $rows += [pscustomobject]@{ C = ('{0},{1}' -f $cell[0], $cell[1]); L = (Lum $it.Px[$cell[0], $cell[1]]) } }
        $sig = ((@($rows | Sort-Object L -Descending) | ForEach-Object { $_.C }) -join ' ')
        if (-not $sigs.ContainsKey($sig)) { $sigs[$sig] = 0 }
        $sigs[$sig]++
    }
    $topSig = ($sigs.GetEnumerator() | Sort-Object { - $_.Value } | Select-Object -First 1).Key
    Write-Output ("  canonical liquid order covers {0}/{1} buckets; order:" -f ($sigs[$topSig]), $grp.Count)
    $order = $topSig -split ' '
    # relative luminance of each rank, normalised so rank 0 = 1.0
    $ref = $grp[0]
    $l0 = Lum $ref.Px[[int](($order[0] -split ',')[0]), [int](($order[0] -split ',')[1])]
    $ladder = @()
    for ($i = 0; $i -lt $order.Count; $i++) {
        $p = $order[$i] -split ','
        $l = Lum $ref.Px[[int]$p[0], [int]$p[1]]
        $ladder += ('{0}@{1:F4}' -f $order[$i], ($l / $l0))
    }
    Write-Output ('   LIQ ' + ($ladder -join ' '))
    Write-Output ('  GT names for this mask: ' + (($GtNames[$m] | Sort-Object) -join ' '))
    Write-Output ''
}

# ---------- MI side ----------
$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$Mi = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
    $Mi[[System.IO.Path]::GetFileNameWithoutExtension($e.FullName)] = Bytes16 $ms.ToArray()
    $ms.Dispose()
}
$zip.Dispose()
Write-Output ("===== MI jar buckets: {0} =====" -f $Mi.Count)
$MiMasks = @{}
foreach ($k in $Mi.Keys) {
    $m = MaskOf $Mi[$k]
    if (-not $MiMasks.ContainsKey($m)) { $MiMasks[$m] = New-Object System.Collections.Generic.List[string] }
    $MiMasks[$m].Add($k)
}
$i = 0
foreach ($m in $MiMasks.Keys) {
    $i++
    Write-Output ("  MI mask #{0}: {1} items" -f $i, $MiMasks[$m].Count)
    Write-Output ('    ' + (($MiMasks[$m] | Sort-Object) -join ' '))
    Write-Output ('    mask = ' + $m)
}
Write-Output ''
Write-Output '===== MI per-fluid liquid palette (opaque non-grey cells, sorted bright first) ====='
foreach ($k in ($Mi.Keys | Sort-Object)) {
    $arr = $Mi[$k]
    $set = @{}
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) {
            $raw = $arr[$x, $y]
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -eq 0) { continue }
            if ($c.R -eq $c.G -and $c.G -eq $c.B) { continue }
            $set[('{0},{1},{2}' -f $c.R, $c.G, $c.B)] = 0
        } }
    $rows = @()
    foreach ($s in $set.Keys) { $p = $s -split ','; $rows += [pscustomobject]@{ RGB = $s; L = (0.299 * [int]$p[0] + 0.587 * [int]$p[1] + 0.114 * [int]$p[2]) } }
    $txt = (@($rows | Sort-Object L -Descending) | ForEach-Object { $_.RGB }) -join ' '
    Write-Output ('  {0,-42} n={1,2}  {2}' -f $k, $set.Count, $txt)
}
