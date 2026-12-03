# Probe: render GT and Modern Industrialization buckets as ASCII so the two drawing conventions
# can be compared directly. Read-only.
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

# Grey ramp -> a single character, using the union of both sides' ladders so the two pictures
# can be read side by side. Non-grey (coloured = liquid) becomes '@'.
$GreyChars = @{ 52 = '#'; 53 = '#'; 113 = '%'; 114 = '%'; 148 = '+'; 150 = '+'; 166 = '='; 168 = '='
    213 = '-'; 216 = '-'; 252 = '.'; 255 = '.'; 19 = '~'; 20 = '~'; 21 = '~'; 22 = '~'; 23 = '~'
    120 = ':'; 152 = ':'; 200 = ':'; 201 = ':'
}
function Render($arr, [string]$Title) {
    Write-Output "---- $Title ----"
    for ($y = 0; $y -lt 16; $y++) {
        $line = ''
        for ($x = 0; $x -lt 16; $x++) {
            $raw = $arr[$x, $y]
            $c = [System.Drawing.Color]::FromArgb($raw)
            if ($c.A -eq 0) { $line += ' '; continue }
            if (-not ($c.R -eq $c.G -and $c.G -eq $c.B)) { $line += '@'; continue }
            if ($GreyChars.ContainsKey([int]$c.R)) { $line += $GreyChars[[int]$c.R] }
            else { $line += ('{0:X}' -f [int]([math]::Min(15, [math]::Floor($c.R / 16)))) }
        }
        Write-Output ('  ' + $line)
    }
}

Render (Down16 (Join-Path $GtDir 'steam_bucket.png')) 'GT steam_bucket (gas mask)'
Render (Down16 (Join-Path $GtDir 'sulfuric_acid_bucket.png')) 'GT sulfuric_acid_bucket (liquid mask)'

$zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
$pick = @{}
foreach ($e in ($zip.Entries | Where-Object { $_.FullName -like 'assets/modern_industrialization/textures/item/*_bucket.png' })) {
    $n = [System.IO.Path]::GetFileNameWithoutExtension($e.FullName)
    if ($n -in @('steam_bucket', 'sulfuric_acid_bucket', 'crude_oil_bucket', 'hydrogen_bucket')) {
        $s = $e.Open(); $ms = New-Object System.IO.MemoryStream; $s.CopyTo($ms); $s.Dispose()
        $pick[$n] = Bytes16 $ms.ToArray(); $ms.Dispose()
    }
}
$zip.Dispose()
foreach ($n in @('steam_bucket', 'sulfuric_acid_bucket', 'crude_oil_bucket', 'hydrogen_bucket')) {
    Render $pick[$n] "MI $n"
}
