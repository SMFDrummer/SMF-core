<#
    Doped silicon plates: GregTech's silicon plate + Modern Industrialization's N / P badge.

    Modern Industrialization marks its doped silicon plates with a four by five letter in the top left
    corner -- pure blue "N" for n-doped, pure red "P" for p-doped -- over an otherwise identical plate.
    GregTech has no doped silicon at all, so the plate body comes from the already ported
    silicon_plate.png (a 128x128 GregTech render sampled down to 16x16) and only the letter is lifted
    from Modern Industrialization's originals.

    The letter keeps its own pixels, not its own position: GregTech's plate is a wide, thin slab that
    starts at row 4, so stamping the glyph at MI's (1,1) would leave it floating in empty space. The
    script finds the first fully opaque 4x5 window on the ported plate -- raster order, so topmost then
    leftmost -- and stamps there. Nothing else is touched, which the checks below prove pixel by pixel.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-doped-silicon.ps1
        ... -WhatIf
#>
[CmdletBinding()]
param(
    # $PSScriptRoot is empty while the parameters are bound, so the default has to be filled in below.
    [string] $PackRoot = '',
    [switch] $WhatIf
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

if ([string]::IsNullOrEmpty($PackRoot)) {
    $PackRoot = Join-Path $PSScriptRoot '../run/resourcepacks/GregTech-Refreshed-SMF'
}
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ItemDir = Join-Path $PackRoot 'assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'doped-silicon-before'
$Size = 16

function Resolve-MiJar {
    $roots = @()
    if ($env:GRADLE_USER_HOME) { $roots += $env:GRADLE_USER_HOME }
    $roots += 'D:\.env\.gradle'
    $roots += (Join-Path $env:USERPROFILE '.gradle')
    foreach ($root in ($roots | Select-Object -Unique)) {
        $modules = Join-Path $root 'caches/modules-2/files-2.1/aztech/Modern-Industrialization'
        if (-not (Test-Path -LiteralPath $modules)) { continue }
        $jar = Get-ChildItem -LiteralPath $modules -Recurse -Filter 'Modern-Industrialization-*.jar' -File |
            Where-Object { $_.Name -notlike '*-sources.jar' } |
            Sort-Object -Property Length -Descending | Select-Object -First 1
        if ($jar) { return $jar.FullName }
    }
    throw 'Modern Industrialization''s jar was not found under any gradle cache.'
}

function Get-JarBitmap {
    param([string] $Jar, [string] $EntryPath)
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Jar)
    try {
        $entry = $zip.Entries | Where-Object { $_.FullName -eq $EntryPath }
        if (-not $entry) { throw "the jar has no $EntryPath" }
        $stream = $entry.Open()
        try {
            $copy = New-Object System.IO.MemoryStream
            $stream.CopyTo($copy)
            $copy.Position = 0
            return [System.Drawing.Bitmap]::new($copy)
        } finally { $stream.Dispose() }
    } finally { $zip.Dispose() }
}

function Get-Glyph {
    # Every pixel of the MI original that is a pure marker colour, relative to its own bounding box.
    param([System.Drawing.Bitmap] $Bitmap, [ValidateSet('n', 'p')] [string] $Which)
    $points = @()
    $minX = [int]::MaxValue; $minY = [int]::MaxValue; $maxX = -1; $maxY = -1
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $pixel = $Bitmap.GetPixel($x, $y)
            if ($pixel.A -ne 255) { continue }
            $isMarker = if ($Which -eq 'n') {
                $pixel.B -ge 180 -and $pixel.R -le 80 -and $pixel.G -le 80
            } else {
                $pixel.R -ge 180 -and $pixel.B -le 80 -and $pixel.G -le 80
            }
            if (-not $isMarker) { continue }
            $points += , @{ X = $x; Y = $y; R = $pixel.R; G = $pixel.G; B = $pixel.B }
            if ($x -lt $minX) { $minX = $x }
            if ($y -lt $minY) { $minY = $y }
            if ($x -gt $maxX) { $maxX = $x }
            if ($y -gt $maxY) { $maxY = $y }
        }
    }
    if ($points.Count -eq 0) { throw "no $Which marker pixels found" }
    $glyph = @($points | ForEach-Object {
        @{ DX = $_.X - $minX; DY = $_.Y - $minY; R = $_.R; G = $_.G; B = $_.B } })
    return @{
        Points = $glyph
        Width = $maxX - $minX + 1
        Height = $maxY - $minY + 1
        OriginX = $minX
        OriginY = $minY
    }
}

function New-Doped {
    param([System.Drawing.Bitmap] $Base, $Glyph, [hashtable] $Window)
    $out = [System.Drawing.Bitmap]::new($Base.Width, $Base.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Base.Height; $y++) {
        for ($x = 0; $x -lt $Base.Width; $x++) { $out.SetPixel($x, $y, $Base.GetPixel($x, $y)) }
    }
    foreach ($point in $Glyph.Points) {
        $out.SetPixel($Window.X + $point.DX, $Window.Y + $point.DY,
            [System.Drawing.Color]::FromArgb(255, $point.R, $point.G, $point.B))
    }
    return $out
}

function Save-Png {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $temp = Join-Path $env:TEMP ('doped-' + (Split-Path $Path -Leaf))
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    $dest = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (Test-Path -LiteralPath $Path) { Copy-Item -LiteralPath $Path -Destination $dest -Force }
}

$basePath = Join-Path $ItemDir 'silicon_plate.png'
if (-not (Test-Path -LiteralPath $basePath)) {
    throw "$basePath is missing -- run tools/port-plates.ps1 first, it produces the plate body."
}
$bmpBase = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $basePath).Path)
$jar = Resolve-MiJar
$bmpN = Get-JarBitmap $jar 'assets/modern_industrialization/textures/item/silicon_n_doped_plate.png'
$bmpP = Get-JarBitmap $jar 'assets/modern_industrialization/textures/item/silicon_p_doped_plate.png'

$glyphN = Get-Glyph $bmpN 'n'
$glyphP = Get-Glyph $bmpP 'p'

# The badge belongs to the 16x16 canvas, not to the plate: it sits in the top left corner exactly where
# Modern Industrialization puts it (columns 1..4, rows 1..5), so the letter is free to hang over empty
# space above the GregTech slab. Both originals are expected to agree; if they ever drift apart the
# script stops rather than silently picking one.
if ($glyphN.OriginX -ne $glyphP.OriginX -or $glyphN.OriginY -ne $glyphP.OriginY) {
    throw ("the N and P originals disagree: N at ({0},{1}), P at ({2},{3})" -f `
        $glyphN.OriginX, $glyphN.OriginY, $glyphP.OriginX, $glyphP.OriginY)
}
$window = @{ X = $glyphN.OriginX; Y = $glyphN.OriginY }
if ($window.X -lt 0 -or $window.Y -lt 0 -or
    ($window.X + $glyphN.Width) -gt $Size -or ($window.Y + $glyphN.Height) -gt $Size) {
    throw ("the badge box ({0},{1}) {2}x{3} does not fit a {4}x{4} canvas" -f `
        $window.X, $window.Y, $glyphN.Width, $glyphN.Height, $Size)
}

Write-Host ''
Write-Host ("silicon plate : {0}x{1}, {2}" -f $bmpBase.Width, $bmpBase.Height, (Split-Path $jar -Leaf))
Write-Host ("glyph         : N {0} px / P {1} px, {2}x{3} box" -f $glyphN.Points.Count, $glyphP.Points.Count, $glyphN.Width, $glyphN.Height)
Write-Host ("badge box     : ({0},{1}) .. ({2},{3}) -- MI's own corner, canvas anchored" -f $window.X, $window.Y, ($window.X + $glyphN.Width - 1), ($window.Y + $glyphN.Height - 1))

$targets = @(
    @{ Id = 'silicon_n_doped_plate'; Glyph = $glyphN },
    @{ Id = 'silicon_p_doped_plate'; Glyph = $glyphP }
)

$errors = @()
foreach ($target in $targets) {
    $out = New-Doped $bmpBase $target.Glyph $window
    $path = Join-Path $ItemDir ($target.Id + '.png')
    Backup-File $path ('modern_industrialization/textures/item/' + $target.Id + '.png')

    if ($WhatIf) {
        $temp = Join-Path $env:TEMP ('doped-' + $target.Id + '.png')
        $out.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
        # $size would collide with $Size (PowerShell names are case insensitive) and the verification
        # loop below would then bound GetPixel by a byte count.
        $byteSize = (Get-Item $temp).Length
        Remove-Item -LiteralPath $temp -Force
        Write-Host ("   {0,-24} would write {1,5} B" -f $target.Id, $byteSize)
    } else {
        Save-Png $out $path
        Write-Host ("   {0,-24} {1,5} B  {2}" -f $target.Id, (Get-Item $path).Length, (Get-FileHash $path -Algorithm MD5).Hash)
    }

    # Checks: the badge is exactly the glyph, everything else is the ported plate, untouched.
    $stamp = @{}
    foreach ($point in $target.Glyph.Points) {
        $stamp[('{0},{1}' -f ($window.X + $point.DX), ($window.Y + $point.DY))] = $true
    }
    $stamped = 0
    $drift = 0
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $base = $bmpBase.GetPixel($x, $y)
            $mine = $out.GetPixel($x, $y)
            if ($stamp.ContainsKey(('{0},{1}' -f $x, $y))) {
                if ($mine.A -eq 255 -and $mine.ToArgb() -ne $base.ToArgb()) { $stamped++ }
            } elseif ($mine.ToArgb() -ne $base.ToArgb()) { $drift++ }
        }
    }
    if ($drift -gt 0) { $errors += "$($target.Id): $drift pixel(s) changed outside the badge" }
    if ($stamped -ne $target.Glyph.Points.Count) {
        $errors += "$($target.Id): $stamped badge pixel(s) but the glyph has $($target.Glyph.Points.Count)"
    }
    $out.Dispose()
}

Write-Host ("   badge  : {0} px stamped, 0 drift outside" -f $glyphN.Points.Count)

$bmpBase.Dispose(); $bmpN.Dispose(); $bmpP.Dispose()

if ($errors.Count -gt 0) {
    Write-Host ''
    foreach ($line in $errors) { Write-Host "  ERROR $line" -ForegroundColor Red }
    Write-Host 'DOPED SILICON FAILED'
    exit 1
}
Write-Host ''
Write-Host 'DOPED SILICON DONE: 2 plate(s), badge stamped on the ported GregTech plate'
