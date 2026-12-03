# Probe: measure the exact liquid-cell geometry for both bucket masks, on both sides
# (GregTech-Refreshed and Modern Industrialization), so the port script can hardcode the
# measured coordinate lists instead of re-deriving them at run time.
# Read-only: writes nothing into the pack.
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$GtDir = '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu'
$MiJar = 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization\2.5.6\7ef8099ac087509df69408f15807a34d2b82768e\Modern-Industrialization-2.5.6.jar'
$Tmp = Join-Path $env:TEMP 'mi-buckets-probe'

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

New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
foreach ($e in @($zip.Entries | Where-Object { $_.FullName -match '^assets/modern_industrialization/textures/item/[^/]+_bucket\.png$' })) {
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $Tmp ([System.IO.Path]::GetFileName($e.FullName))), $true)
}
$zip.Dispose()

# --- group each side by alpha mask ---
$MiByMask = @{}
foreach ($f in (Get-ChildItem $Tmp -Filter '*.png')) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $MiByMask.ContainsKey($m)) { $MiByMask[$m] = @() }
    $MiByMask[$m] += , @{ Name = ($f.BaseName -replace '_bucket$', ''); Px = $arr }
}
$GtByMask = @{}
foreach ($f in (Get-ChildItem $GtDir -Filter '*_bucket.png' -File)) {
    $arr = Down16 $f.FullName
    $m = MaskOf $arr
    if (-not $GtByMask.ContainsKey($m)) { $GtByMask[$m] = @() }
    $GtByMask[$m] += , @{ Name = ($f.BaseName -replace '_bucket$', ''); Px = $arr }
}

function ModeGrid($grp) {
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
    return , $Mode
}

function LiquidSet($grp, $Mode) {
    # A cell is "liquid" when at least half of the group repaints it away from the mode.
    $set = New-Object System.Collections.Generic.List[string]
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $n = 0
            foreach ($it in $grp) {
                if ($it.Px[$x, $y] -ne $Mode[$x, $y]) { $n = $n + 1 }
            }
            if ($n * 2 -ge $grp.Count) { $set.Add("$x,$y") }
        }
    }
    return $set
}

$MaskLabel = @{}
$miMasks = @($MiByMask.Keys | Sort-Object { - $MiByMask[$_].Count })
for ($i = 0; $i -lt $miMasks.Count; $i++) { $MaskLabel[$miMasks[$i]] = "M$i" }

foreach ($m in $miMasks) {
    $label = $MaskLabel[$m]
    $miG = $MiByMask[$m]
    $gtG = $GtByMask[$m]
    Write-Output ("======== $label : {0} MI bucket(s), {1} GT bucket(s) ========" -f $miG.Count, $gtG.Count)

    $miMode = ModeGrid $miG
    $gtMode = ModeGrid $gtG
    $miLiq = LiquidSet $miG $miMode
    $gtLiq = LiquidSet $gtG $gtMode

    Write-Output ("  MI liquid cells = {0}" -f $miLiq.Count)
    Write-Output ("    ['" + ($miLiq -join "','") + "']")
    Write-Output ("  GT liquid cells = {0}" -f $gtLiq.Count)
    Write-Output ("    ['" + ($gtLiq -join "','") + "']")

    # body tones of the canonical mode
    $miT = @(); $gtT = @()
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $r1 = $miMode[$x, $y]; $c1 = [System.Drawing.Color]::FromArgb($r1)
            if ($c1.A -gt 0) { $miT += $c1.R }
            $r2 = $gtMode[$x, $y]; $c2 = [System.Drawing.Color]::FromArgb($r2)
            if ($c2.A -gt 0) { $gtT += $c2.R }
        }
    }
    Write-Output ("  MI body tones: " + (($miT | Sort-Object -Unique) -join ','))
    Write-Output ("  GT body tones: " + (($gtT | Sort-Object -Unique) -join ','))
    Write-Output ''
}

# --- per MI fluid: the liquid colour ramp at its own liquid cells ---
Write-Output '======== per-MI-fluid liquid ramp (distinct colours, ascending luminance) ========'
foreach ($m in $miMasks) {
    $label = $MaskLabel[$m]
    $miG = $MiByMask[$m]
    $miMode = ModeGrid $miG
    $miLiq = LiquidSet $miG $miMode
    Write-Output ("---- $label ----")
    foreach ($it in ($miG | Sort-Object { $_.Name })) {
        $cols = @()
        foreach ($cell in $miLiq) {
            $p = $cell -split ','
            $raw = $it.Px[[int]$p[0], [int]$p[1]]
            $c = [System.Drawing.Color]::FromArgb($raw)
            $cols += ('{0},{1},{2}' -f $c.R, $c.G, $c.B)
        }
        $u = @($cols | Sort-Object -Unique)
        Write-Output ('  {0,-40} n={1,2}  {2}' -f $it.Name, $u.Count, ($u -join ' '))
    }
}
