Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing
$gt = ".refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\item\smd_capacitor.png"
$shape = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $gt).Path)

function Test-Cool { param($T) return ($T.G -gt $T.R + 20) -and ($T.B -gt $T.R + 20) }

$coolRows = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $shape.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $t = [pscustomobject]@{ R = $c.R; G = $c.G; B = $c.B }
        if (-not (Test-Cool -T $t)) { continue }
        if (-not $coolRows.ContainsKey($y)) { $coolRows[$y] = New-Object System.Collections.Generic.List[double] }
        $coolRows[$y].Add(($c.R + $c.G + $c.B) / 3.0)
    }
}

Write-Host "=== cool rows and their mean luminance ==="
foreach ($y in ($coolRows.Keys | Sort-Object)) {
    $mean = ($coolRows[$y] | Measure-Object -Average).Average
    "  y=$y  n=$($coolRows[$y].Count)  mean=$([int]$mean)"
}
$topRow = ($coolRows.Keys | Measure-Object -Minimum).Minimum
"topRow = $topRow"
$sideStart = $null
foreach ($y in ($coolRows.Keys | Sort-Object)) {
    $mean = ($coolRows[$y] | Measure-Object -Average).Average
    if ($mean -lt 120) { $sideStart = $y; break }
}
"sideStart = $sideStart"
$shape.Dispose()
