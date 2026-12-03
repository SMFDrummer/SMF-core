# Ports GregTech's plain (non-machine) block faces into the GregTech-Refreshed-SMF resource pack.
#
# These blocks are ordinary cubes - there is no overlay, no emissive layer and no block entity - so the port
# is a byte-for-byte copy of the source textures onto the names one of our models expects. Every source is
# pinned by MD5 and size, so a silent upstream change fails here instead of quietly shipping different art.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-plain-faces.ps1 [-Name industrial_tnt] [-WhatIf]
#
# Sources:
#   'gtceu:...'      -> .refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/...
#   'minecraft:...'  -> tools/_vanilla/<name>.png   (extracted from the NeoForge client-extra resources jar)
#   'rei:...'        -> .refer/Modern REIndustrialization/assets/modern_industrialization/textures/...
#                       (a third-party MI addon pack; only named files are taken from it, never its models)

param(
    [string] $Name = '',
    [switch] $WhatIf
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$GtTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures'
$VanillaDir = Join-Path $PSScriptRoot '_vanilla'
$ReiTextures = Join-Path $RepoRoot '.refer/Modern REIndustrialization/assets/modern_industrialization/textures'
$BackupRoot = Join-Path $env:TEMP 'plain-faces-before'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Table = [ordered]@{

    # GregTech builds its industrial TNT out of the vanilla TNT top and bottom plus one custom side, so the
    # port is that exact trio: MI names the faces itnt / itnt_top / itnt_bottom, and its cube_bottom_top model
    # keeps pointing at them.
    'industrial_tnt' = @{
        Ns     = 'modern_industrialization'
        OutDir = 'textures/block'
        Files  = @(
            @{ Out = 'itnt.png'
               Src = 'gtceu:block/industrial_tnt_side'
               Md5 = '0A8EC81BB6B1C23D094D1060CAFDEFF5'
               Size = 1203 }
            @{ Out = 'itnt_top.png'
               Src = 'minecraft:block/tnt_top'
               Md5 = '72FB178F51DE893526849C8CC035B45D'
               Size = 200 }
            @{ Out = 'itnt_bottom.png'
               Src = 'minecraft:block/tnt_bottom'
               Md5 = '2BDBB57EBF0334EA17BB3AAF65EE96B0'
               Size = 105 }
        )
    }

    # Modern REIndustrialization redraws MI's fission reactor face: a recessed chamber with dark green fuel
    # cells behind a grey frame, plus a yellow indicator that moves over four active frames. Its own model file
    # is only an overlay fragment, so nothing about MI's machine model has to change - the model already names
    # exactly these two sprites, and the third file is the animation timing that goes with them.
    'nuclear_reactor' = @{
        Ns     = 'modern_industrialization'
        OutDir = 'textures/block/machines/nuclear_reactor'
        Files  = @(
            @{ Out = 'overlay_front.png'
               Src = 'rei:block/machines/nuclear_reactor/overlay_front'
               Md5 = '1103D1713A06E74645DC727753B7969D'
               Size = 5480 }
            @{ Out = 'overlay_front_active.png'
               Src = 'rei:block/machines/nuclear_reactor/overlay_front_active'
               Md5 = '7FBFB30B10740D622C401A52F062C95D'
               Size = 5935 }
            @{ Out = 'overlay_front_active.png.mcmeta'
               Src = 'rei:block/machines/nuclear_reactor/overlay_front_active.png.mcmeta'
               Md5 = 'E290C210ABC9AC9BC42FC8315B1AE534'
               Size = 45 }
        )
    }

    # GregTech's inductor is a plain single-layer item sprite (models/item/inductor.json -> item/generated),
    # exactly like MI's, so this is a straight copy with no masks and no tint. Take the 16x16 from the mod
    # sources: the 128x128 file in the Refreshed dump is different art, not an 8x upscale of it.
    'inductor' = @{
        Ns     = 'modern_industrialization'
        OutDir = 'textures/item'
        Files  = @(
            @{ Out = 'inductor.png'
               Src = 'gtceu:item/inductor'
               Md5 = 'AB578ADD9F6E348B9A55DBC1AB80710D'
               Size = 2451 }
        )
    }
}

$script:errors = New-Object System.Collections.Generic.List[string]
$script:written = 0

function Add-Error {
    param([string] $Message)
    $script:errors.Add($Message) | Out-Null
}

function Get-Md5 {
    param([string] $Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash
}

# Copies <name>.png unless the source already carries a suffix, so a .mcmeta can ride along unchanged.
function Resolve-Source {
    param([string] $Source)
    $parts = $Source -split ':', 2
    $namespace = $parts[0]
    $path = $parts[1]
    $fileName = if ($path.EndsWith('.png') -or $path.EndsWith('.mcmeta')) { $path } else { $path + '.png' }
    if ($namespace -eq 'gtceu') {
        return Join-Path $GtTextures $fileName
    }
    if ($namespace -eq 'minecraft') {
        return Join-Path $VanillaDir ([System.IO.Path]::GetFileName($path) + '.png')
    }
    if ($namespace -eq 'rei') {
        return Join-Path $ReiTextures $fileName
    }
    throw "unknown source namespace '$namespace' in '$Source'"
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $target) { return }
    $parent = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target -Force
}

$names = if ($Name -ne '') { @($Name) } else { @($Table.Keys) }
foreach ($key in $names) {
    if (-not $Table.Contains($key)) { throw "unknown block '$key'; known: $($Table.Keys -join ', ')" }
}

Add-Type -AssemblyName System.Drawing

foreach ($key in $names) {
    $spec = $Table[$key]
    Write-Host "== $key  <-  $($spec.Files.Count) face(s)" -ForegroundColor Cyan

    $outFolder = Join-Path $PackRoot ('assets/' + $spec.Ns + '/' + $spec.OutDir)
    foreach ($file in $spec.Files) {
        $srcPath = Resolve-Source $file.Src
        if (-not (Test-Path -LiteralPath $srcPath)) {
            Add-Error "$key : source missing for $($file.Src) -> $srcPath"
            continue
        }
        $srcSize = (Get-Item -LiteralPath $srcPath).Length
        $srcMd5 = Get-Md5 $srcPath
        if ($srcSize -ne $file.Size) {
            Add-Error "$key / $($file.Out) : source is $srcSize bytes, expected $($file.Size)"
            continue
        }
        if ($srcMd5 -ne $file.Md5) {
            Add-Error "$key / $($file.Out) : source MD5 is $srcMd5, expected $($file.Md5)"
            continue
        }

        # A .mcmeta has no pixels to measure, so it is reported by size alone.
        if ($file.Out.EndsWith('.png')) {
            $bmp = [System.Drawing.Bitmap]::FromFile($srcPath)
            $w = $bmp.Width
            $h = $bmp.Height
            $bmp.Dispose()
            Write-Host ("   {0,-34} {1}x{2}  {3} B  {4}" -f $file.Out, $w, $h, $srcSize, $file.Src) -ForegroundColor Gray
        } else {
            Write-Host ("   {0,-34} {1} B  {2}" -f $file.Out, $srcSize, $file.Src) -ForegroundColor Gray
        }

        $dest = Join-Path $outFolder $file.Out
        if ($WhatIf) {
            Write-Host "   would write assets/$($spec.Ns)/$($spec.OutDir)/$($file.Out)" -ForegroundColor Yellow
            continue
        }

        if (-not (Test-Path -LiteralPath $outFolder)) { New-Item -ItemType Directory -Path $outFolder -Force | Out-Null }
        Backup-File -Path $dest -Relative ($spec.Ns + '/' + $spec.OutDir + '/' + $file.Out)
        Copy-Item -LiteralPath $srcPath -Destination $dest -Force
        $script:written++

        if ((Get-Md5 $dest) -ne $file.Md5) {
            Add-Error "$key / $($file.Out) : written file does not match the source MD5"
        }
    }
}

if ($WhatIf) {
    Write-Host 'PLAIN FACES: dry run, nothing written'
    if ($script:errors.Count -gt 0) {
        Write-Host "PLAIN FACES FAILED ($($script:errors.Count) problem(s)):" -ForegroundColor Red
        foreach ($e in $script:errors) { Write-Host "   $e" -ForegroundColor Red }
        exit 1
    }
    exit 0
}

if ($script:errors.Count -gt 0) {
    Write-Host "PLAIN FACES FAILED ($($script:errors.Count) problem(s)):" -ForegroundColor Red
    foreach ($e in $script:errors) { Write-Host "   $e" -ForegroundColor Red }
    exit 1
}

Write-Host "PLAIN FACES DONE: $($script:written) face(s) copied verbatim from GregTech" -ForegroundColor Green
