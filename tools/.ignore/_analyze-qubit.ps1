Add-Type -AssemblyName System.Drawing

$mi = ".refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization\textures\item\qubit.png"
$gt = ".refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\textures\item\data_orb.png"

# ---- MI qubit: split its ~120 tones into the dark-purple and bright-pink families
Write-Host "=== MI qubit: tone families ==="
$img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $mi).Path)
$set = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $img.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $set["$($c.R),$($c.G),$($c.B)"] = [int]($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114)
    }
}
$img.Dispose()
"  distinct tones: $($set.Count)"

# The MI gradient runs from very dark purple to bright pink. Split by luminance.
$all = $set.GetEnumerator() | Sort-Object Value
$mid = [int]($all.Count / 2)
"  darkest lum: $($all[0].Value)  brightest lum: $($all[-1].Value)"
"  median lum : $($all[$mid].Value)"

# Look at where the hue character changes
Write-Host ""
Write-Host "  every 10th tone, to see the gradient's shape:"
for ($i = 0; $i -lt $all.Count; $i += 10) {
    $q = $all[$i].Name -split ','
    "     lum={0,3}  ({1,3},{2,3},{3,3})" -f $all[$i].Value, $q[0], $q[1], $q[2]
}

Write-Host ""
Write-Host "=== GT data_orb: its two families ==="
$img = [System.Drawing.Bitmap][System.Drawing.Bitmap]::FromFile((Resolve-Path $gt).Path)
$gtSet = @{}
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $img.GetPixel($x, $y)
        if ($c.A -le 16) { continue }
        $gtSet["$($c.R),$($c.G),$($c.B)"] = [int]($c.R * 0.299 + $c.G * 0.587 + $c.B * 0.114)
    }
}
$img.Dispose()
$gAll = $gtSet.GetEnumerator() | Sort-Object Value
foreach ($t in $gAll) {
    $q = $t.Name -split ','
    $fam = if ([int]$q[0] -gt [int]$q[2] + 40) { 'YELLOW' } else { 'GREEN' }
    "     lum={0,3}  ({1,3},{2,3},{3,3})  {4}" -f $t.Value, $q[0], $q[1], $q[2], $fam
}
