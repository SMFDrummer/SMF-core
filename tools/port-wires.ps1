<#
.SYNOPSIS
    Ports Modern Industrialization's wires onto GregTech's art.

.DESCRIPTION
    Two families, two very different mechanisms.

    Fine wire (modern_industrialization:*_fine_wire) -> gtceu:fine_*_wire
        GregTech draws these with the usual three tint layers
        (material_sets/<icon>/wire_fine, wire_fine_secondary, wire_fine_overlay), but the
        Refreshed dump also ships a finished 128x128 render per material. Every one of them
        is a clean 8x nearest-neighbour upscale, so the port samples it back down to 16x16
        and keeps GregTech's own shading verbatim.

    Wire (modern_industrialization:*_wire) -> gtceu:*_voltage_coil
        GregTech has no "wire" item at all: its equivalent is the voltage coil, which is
        sorted by tier, not by material. Each tier is a hand-painted 16x16 sprite built from
        two parts -- the coil body and the magnetic rod it is wound on -- and the two parts
        are painted in different colour families:

            lv   coil 62,58,67 / 29,28,33 / 113,106,112 ...   rod 53,53,53 / 94,94,94 / 168,168,168 ...
                                                             (rod tones have R = G = B exactly)

        The tint is baked in: lv_voltage_coil.json is a plain item/generated model with no
        tintindex anywhere, so there is no runtime colouring to copy. What we can copy is the
        structure: split the tier sprite into its two families, then re-hue each family with
        the colours Modern Industrialization wants -- the MI wire material for the coil, and
        the GregTech magnetic material for the rod, exactly the pair the assembler recipe uses:

            ulv  rod IronMagnetic      wireFine Lead        lv   rod IronMagnetic   wireFine Steel
            mv   rod SteelMagnetic     wireFine Aluminium   hv   rod SteelMagnetic  wireFine BlackSteel
            ev   rod NeodymiumMagnetic wireFine Platinum    iv   rod NeodymiumMagnetic wireFine Iridium
            luv  rod SamariumMagnetic  wireFine Osmiridium  zpm  rod SamariumMagnetic wireFine Europium
            uv   rod SamariumMagnetic  wireFine Tritanium

        The MI side gives us the tier and the colour: every wire material in MIMaterials.java
        carries .set(MaterialProperty.MEAN_RGB, 0x......) plus .addParts(CABLE.of(CableTier.X)),
        parsed straight out of the source so a colour change upstream flows through.

.PARAMETER Kind
    wire (the ten *_wire items) or fine (the three *_fine_wire items).

.PARAMETER Name
    Port only these ids, e.g. -Name copper_wire,electrum_fine_wire.

.PARAMETER List
    Print the plan and stop.

.PARAMETER WhatIf
    Report what would be written without touching the pack.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-wires.ps1 -List
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\port-wires.ps1 -Kind fine
#>
[CmdletBinding()]
param(
    [ValidateSet('wire', 'fine')]
    [string] $Kind = 'wire',
    [string[]] $Name,
    [switch] $List,
    [switch] $WhatIf
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

. (Join-Path $PSScriptRoot 'material-alias.ps1')

Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PackItemDir = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$GtItemTextures = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item'
$GtDump = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
$MiMaterials = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/materials/MIMaterials.java'
$GtMaterialDir = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/java/com/gregtechceu/gtceu/common/data/materials'
$GtItemMasks = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/item/material_sets'
$BackupRoot = Join-Path $env:TEMP 'wires-before'

# GregTech marks magnetised items with a stamp rather than a separate model: magnetic_overlay.png is a
# 16x16 horseshoe (20 opaque pixels in x0..4 / y0..4) shared by every magnetic prefix, and the model
# hands it tint index 2, which Material.getLayerARGB answers with -1 (white), so it is never recoloured.
$MagneticOverlay = @('magnetic', 'magnetic_overlay.png')

# Modern Industrialization's one magnetised wire is the plain wire plus that stamp, exactly like the
# magnetic rods. Key = the item to write, value = the plain wire it is stamped onto.
$MagneticWires = [ordered]@{
    'cupronickel_wire_magnetic' = 'cupronickel_wire'
}

# Modern Industrialization tiers land on GregTech coils one tier up the ladder; SUPERCONDUCTOR
# has no GregTech counterpart, so it borrows the top coil (UV).
$TierMap = @{
    'LV'            = 'lv'
    'MV'            = 'mv'
    'HV'            = 'hv'
    'EV'            = 'ev'
    'SUPERCONDUCTOR' = 'uv'
}

# Which magnetic rod each GregTech coil is wound on (AssemblerRecipeLoader.java:168-230).
$CoilRod = @{
    'ulv' = 'magnetic_iron'
    'lv'  = 'magnetic_iron'
    'mv'  = 'magnetic_steel'
    'hv'  = 'magnetic_steel'
    'ev'  = 'magnetic_neodymium'
    'iv'  = 'magnetic_neodymium'
    'luv' = 'magnetic_samarium'
    'zpm' = 'magnetic_samarium'
    'uv'  = 'magnetic_samarium'
}

function Read-Bitmap {
    param([string] $Path)
    return [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Path).Path)
}

function Save-Bitmap {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path)
    $folder = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $scratch = Join-Path $env:TEMP ('wire-' + [System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Force }
    $Bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    Move-Item -LiteralPath $scratch -Destination $Path
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $target = Join-Path $BackupRoot $Relative
    if (Test-Path -LiteralPath $target) { return }
    $folder = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $target
}

function Convert-HexToRgb {
    param([string] $Hex)
    $clean = ConvertTo-GtColour $Hex
    if (-not $clean) { return @(255, 255, 255) }
    $value = [Convert]::ToInt32($clean, 16)
    return @((($value -shr 16) -band 0xFF), (($value -shr 8) -band 0xFF), ($value -band 0xFF))
}

function Mix-Channel {
    param([double] $From, [double] $To, [double] $T)
    $v = [int][math]::Round($From + (($To - $From) * $T))
    if ($v -lt 0) { return 0 }
    if ($v -gt 255) { return 255 }
    return $v
}

function New-Ramp {
    param([int[]] $From, [int[]] $To, [int] $Steps)
    $ramp = @()
    for ($i = 0; $i -lt $Steps; $i++) {
        $t = 0.0
        if ($Steps -gt 1) { $t = $i / ($Steps - 1.0) }
        $ramp += , @((Mix-Channel $From[0] $To[0] $t), (Mix-Channel $From[1] $To[1] $t), (Mix-Channel $From[2] $To[2] $t))
    }
    return , $ramp
}

function Scale-Colour {
    param([int[]] $Rgb, [double] $Factor)
    return @((Mix-Channel 0 $Rgb[0] $Factor), (Mix-Channel 0 $Rgb[1] $Factor), (Mix-Channel 0 $Rgb[2] $Factor))
}

function Get-MeanRgb {
    param([int[]] $Rgb, [double] $Factor)
    return Scale-Colour $Rgb $Factor
}

function Get-ToneIndex {
    param([double] $Lum, [double[]] $Lums)
    if ($Lums.Count -eq 0) { return 0 }
    $best = 0
    $bestDelta = [double]::MaxValue
    for ($i = 0; $i -lt $Lums.Count; $i++) {
        $delta = [math]::Abs($Lums[$i] - $Lum)
        if ($delta -lt $bestDelta) { $bestDelta = $delta; $best = $i }
    }
    return $best
}

# ---- Modern Industrialization's own table: colour + cable tier per wire material -------------

function Get-MiWireTable {
    param([string] $Path)
    $text = [System.IO.File]::ReadAllText($Path)
    $pattern = 'new MaterialBuilder\("([^"]+)",\s*"([a-z0-9_]+)"\)(?<body>[\s\S]*?)\)\s*;'
    $table = @{}
    foreach ($match in [regex]::Matches($text, $pattern)) {
        $id = $match.Groups[2].Value
        $body = $match.Groups['body'].Value
        if ($body -notmatch '\bWIRE\b') { continue }
        $rgb = $null
        if ($body -match 'MEAN_RGB,\s*0x([0-9A-Fa-f]+)') { $rgb = $matches[1] }
        $tier = $null
        if ($body -match 'CABLE\.of\(CableTier\.([A-Z_]+)\)') { $tier = $matches[1] }
        $table[$id] = [pscustomobject]@{
            Id      = $id
            Rgb     = $rgb
            Tier    = $tier
            HasFine = [bool]($body -match '\bFINE_WIRE\b')
        }
    }
    return $table
}

# ---- GregTech's magnetic rod colours ---------------------------------------------------------

function Get-GtMaterialTable {
    param([string] $Directory)
    $table = @{}
    foreach ($file in (Get-ChildItem -LiteralPath $Directory -Filter '*.java' -File)) {
        $text = [System.IO.File]::ReadAllText($file.FullName)
        $pattern = 'new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)'
        foreach ($match in [regex]::Matches($text, $pattern)) {
            $id = $match.Groups[1].Value
            $body = $match.Groups['body'].Value
            $colour = 'FFFFFF'
            if ($body -match '\.color\(0x([0-9A-Fa-f]+)\)') { $colour = $matches[1] }
            $secondary = $colour
            if ($body -match '\.secondaryColor\(0x([0-9A-Fa-f]+)\)') { $secondary = $matches[1] }
            $table[$id] = [pscustomobject]@{ Id = $id; Colour = $colour; Secondary = $secondary }
        }
    }
    return $table
}

# ---- the coil port ---------------------------------------------------------------------------

function Get-Chroma {
    param($Pixel)
    $mx = $Pixel.R
    if ($Pixel.G -gt $mx) { $mx = $Pixel.G }
    if ($Pixel.B -gt $mx) { $mx = $Pixel.B }
    $mn = $Pixel.R
    if ($Pixel.G -lt $mn) { $mn = $Pixel.G }
    if ($Pixel.B -lt $mn) { $mn = $Pixel.B }
    return [int]($mx - $mn)
}

function Convert-CoilToWire {
    param(
        [System.Drawing.Bitmap] $Coil,
        [bool[,]] $RodMask,
        [int[]] $CoilRgb,
        [int[]] $RodRgb
    )

    $width = $Coil.Width
    $height = $Coil.Height

    # The rod mask comes from lv_voltage_coil.png, the one tier where the two families are
    # unambiguous (its rod is painted in exact R = G = B greys, its coil in lavender). Every tier
    # from ulv to luv shares that byte-identical alpha mask, so the same geometry applies; zpm and
    # uv carry four extra coil pixels, and those simply fall outside the mask.
    $rodLums = @{}
    $coilLums = @{}
    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) {
            $pixel = $Coil.GetPixel($x, $y)
            if ($pixel.A -eq 0) { continue }
            $lum = [math]::Round(((0.299 * $pixel.R) + (0.587 * $pixel.G) + (0.114 * $pixel.B)), 1)
            if ($RodMask[$x, $y]) { $rodLums[$lum] = $true } else { $coilLums[$lum] = $true }
        }
    }
    if ($rodLums.Count -eq 0 -or $coilLums.Count -eq 0) { throw 'the coil split produced an empty family' }

    $rodToneLums = @($rodLums.Keys | Sort-Object)
    $coilToneLums = @($coilLums.Keys | Sort-Object)

    $rodRamp = New-Ramp (Get-MeanRgb $RodRgb 0.45) (Get-MeanRgb $RodRgb 1.15) $rodToneLums.Count
    $coilRamp = New-Ramp (Get-MeanRgb $CoilRgb 0.35) (Get-MeanRgb $CoilRgb 1.30) $coilToneLums.Count

    $output = New-Object System.Drawing.Bitmap($width, $height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $height; $y++) {
        for ($x = 0; $x -lt $width; $x++) {
            $pixel = $Coil.GetPixel($x, $y)
            if ($pixel.A -eq 0) { $output.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
            $lum = [math]::Round(((0.299 * $pixel.R) + (0.587 * $pixel.G) + (0.114 * $pixel.B)), 1)
            if ($RodMask[$x, $y]) {
                $tone = Get-ToneIndex $lum $rodToneLums
                $colour = $rodRamp[$tone]
            } else {
                $tone = Get-ToneIndex $lum $coilToneLums
                $colour = $coilRamp[$tone]
            }
            $output.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $colour[0], $colour[1], $colour[2]))
        }
    }
    return [pscustomobject]@{ Bitmap = $output; RodTones = $rodToneLums.Count; CoilTones = $coilToneLums.Count }
}

function Get-RodMask {
    param([System.Drawing.Bitmap] $Reference)
    $mask = New-Object 'bool[,]' $Reference.Width, $Reference.Height
    for ($y = 0; $y -lt $Reference.Height; $y++) {
        for ($x = 0; $x -lt $Reference.Width; $x++) {
            $pixel = $Reference.GetPixel($x, $y)
            $mask[$x, $y] = ($pixel.A -gt 0 -and $pixel.R -eq $pixel.G -and $pixel.G -eq $pixel.B)
        }
    }
    return , $mask
}

# ---- fine wire: sample GregTech's own render -------------------------------------------------

function Assert-Clean8x {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Label)
    if ($Bitmap.Width -ne $Bitmap.Height) { throw "$Label is $($Bitmap.Width)x$($Bitmap.Height), not square" }
    if (($Bitmap.Width % 16) -ne 0) { throw "$Label is $($Bitmap.Width) px wide, which is not a whole number of 16 px tiles" }
    $factor = [int]($Bitmap.Width / 16)
    if ($factor -lt 1) { throw "$Label is smaller than 16 px" }
    for ($by = 0; $by -lt 16; $by++) {
        for ($bx = 0; $bx -lt 16; $bx++) {
            $ref = $Bitmap.GetPixel($bx * $factor, $by * $factor).ToArgb()
            for ($dy = 0; $dy -lt $factor; $dy++) {
                for ($dx = 0; $dx -lt $factor; $dx++) {
                    if ($Bitmap.GetPixel($bx * $factor + $dx, $by * $factor + $dy).ToArgb() -ne $ref) {
                        throw "$Label is hand art: the $($factor)x$($factor) block at ($bx,$by) is not uniform, refusing to resample"
                    }
                }
            }
        }
    }
    return $factor
}

function Get-Sampled {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Factor)
    $output = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $output.SetPixel($x, $y, $Bitmap.GetPixel($x * $Factor, $y * $Factor))
        }
    }
    return $output
}

# ---- plan ------------------------------------------------------------------------------------

$miWires = Get-MiWireTable $MiMaterials
$gtMaterials = Get-GtMaterialTable $GtMaterialDir

$plan = @()
if ($Kind -eq 'wire') {
    foreach ($id in ($miWires.Keys | Sort-Object)) {
        $entry = $miWires[$id]
        $plan += [pscustomobject]@{
            Id     = "$($id)_wire"
            Mode   = 'coil'
            Tier   = $entry.Tier
            Coil   = $TierMap[$entry.Tier]
            Rgb    = $entry.Rgb
            Rod    = $CoilRod[$TierMap[$entry.Tier]]
            Detail = "$($entry.Tier) -> $($TierMap[$entry.Tier])_voltage_coil, coil #$($entry.Rgb), rod $($CoilRod[$TierMap[$entry.Tier]])"
        }
    }
    foreach ($id in $MagneticWires.Keys) {
        $plan += [pscustomobject]@{
            Id     = $id
            Mode   = 'stamp'
            Tier   = ''
            Coil   = ''
            Rgb    = ''
            Rod    = ''
            Detail = "stamp of $($MagneticWires[$id])"
        }
    }
    # Plain wires first: the stamp reads the freshly written base wire from the pack.
    $plan = @(@($plan | Where-Object { $_.Mode -eq 'coil' }) + @($plan | Where-Object { $_.Mode -ne 'coil' }))
}
else {
    foreach ($id in ($miWires.Keys | Sort-Object)) {
        if (-not $miWires[$id].HasFine) { continue }
        $material = Get-MaterialKey $gtMaterials $id
        $source = $null
        if ($material) { $source = Join-Path $GtDump ('fine_' + $material + '_wire.png') }
        $mode = 'missing'
        $detail = 'no GregTech render'
        if ($source) {
            $detail = "fine_$($material)_wire.png"
            if (Test-Path -LiteralPath $source) { $mode = 'sample' }
        }
        $plan += [pscustomobject]@{
            Id     = "$($id)_fine_wire"
            Mode   = $mode
            Tier   = $miWires[$id].Tier
            Coil   = ''
            Rgb    = $miWires[$id].Rgb
            Rod    = ''
            Detail = $detail
        }
    }
}

if ($Name) {
    $wanted = $Name | ForEach-Object { $_.ToLowerInvariant() }
    $plan = @($plan | Where-Object { $wanted -contains $_.Id })
}

if ($List) {
    "wires parsed      : $($miWires.Count)"
    "planned           : $($plan.Count)"
    foreach ($item in $plan) {
        '  {0,-28} {1,-8} {2}' -f $item.Id, $item.Mode, $item.Detail
    }
    return
}

$written = 0
$failures = @()

# lv is the one tier whose rod is painted in exact greys, so its sprite defines the rod geometry
# that every other tier reuses.
$rodMask = $null
if ($Kind -eq 'wire') {
    $referencePath = Join-Path $GtItemTextures 'lv_voltage_coil.png'
    $reference = Read-Bitmap $referencePath
    try { $rodMask = Get-RodMask $reference } finally { $reference.Dispose() }
    $rodCount = 0
    for ($y = 0; $y -lt 16; $y++) { for ($x = 0; $x -lt 16; $x++) { if ($rodMask[$x, $y]) { $rodCount++ } } }
    "rod mask           : $rodCount pixel(s) from lv_voltage_coil.png"
}

foreach ($item in $plan) {
    $target = Join-Path $PackItemDir ($item.Id + '.png')
    try {
        $bitmap = $null
        if ($item.Mode -eq 'coil') {
            $coilPath = Join-Path $GtItemTextures ($item.Coil + '_voltage_coil.png')
            if (-not (Test-Path -LiteralPath $coilPath)) { throw "missing $coilPath" }
            $coil = Read-Bitmap $coilPath
            try {
                $coilRgb = Convert-HexToRgb $item.Rgb
                $rodEntry = $gtMaterials[$item.Rod]
                if (-not $rodEntry) { throw "GregTech material '$($item.Rod)' was not found" }
                $rodRgb = Convert-HexToRgb $rodEntry.Colour
                $result = Convert-CoilToWire -Coil $coil -RodMask $rodMask -CoilRgb $coilRgb -RodRgb $rodRgb
                $bitmap = $result.Bitmap
                $note = "rod $($result.RodTones) tone(s), coil $($result.CoilTones) tone(s)"
            }
            finally { $coil.Dispose() }
        }
        elseif ($item.Mode -eq 'stamp') {
            $baseId = $MagneticWires[$item.Id]
            $basePath = Join-Path $PackItemDir ($baseId + '.png')
            if (-not (Test-Path -LiteralPath $basePath)) { throw "missing $basePath -- run this script for the plain wires first" }
            $base = Read-Bitmap $basePath
            $mark = Read-Bitmap (Join-Path (Join-Path $GtItemMasks $MagneticOverlay[0]) $MagneticOverlay[1])
            try {
                $bitmap = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                for ($y = 0; $y -lt 16; $y++) {
                    for ($x = 0; $x -lt 16; $x++) {
                        $stamp = $mark.GetPixel($x, $y)
                        $pixel = if ($stamp.A -gt 0) { $stamp } else { $base.GetPixel($x, $y) }
                        $bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($pixel.A, $pixel.R, $pixel.G, $pixel.B))
                    }
                }
                $stamped = 0
                for ($y = 0; $y -lt 16; $y++) {
                    for ($x = 0; $x -lt 16; $x++) {
                        if ($mark.GetPixel($x, $y).A -gt 0) { $stamped++ }
                    }
                }
                $note = "stamped $stamped px onto $baseId"
            }
            finally { $base.Dispose(); $mark.Dispose() }
        }
        elseif ($item.Mode -eq 'sample') {
            $sourcePath = Join-Path $GtDump ('fine_' + (Get-MaterialKey $gtMaterials (($item.Id -replace '_fine_wire$', ''))) + '_wire.png')
            $source = Read-Bitmap $sourcePath
            try {
                $factor = Assert-Clean8x $source 'fine wire render'
                $bitmap = Get-Sampled $source $factor
                $note = "sampled ${factor}x"
            }
            finally { $source.Dispose() }
        }
        else {
            throw 'no GregTech source'
        }

        if ($WhatIf) {
            $scratch = Join-Path $env:TEMP ('whatif-' + $item.Id + '.png')
            $bitmap.Save($scratch, [System.Drawing.Imaging.ImageFormat]::Png)
            $bytes = (Get-Item -LiteralPath $scratch).Length
            $md5 = (Get-FileHash -LiteralPath $scratch -Algorithm MD5).Hash
            Remove-Item -LiteralPath $scratch -Force
            $bitmap.Dispose()
            '{0,-28} would write {1,5} B  {2}  ({3})' -f $item.Id, $bytes, $md5, $note
        }
        else {
            Backup-File $target ('modern_industrialization/textures/item/' + $item.Id + '.png')
            Save-Bitmap $bitmap $target
            $bitmap.Dispose()
            $bytes = (Get-Item -LiteralPath $target).Length
            $md5 = (Get-FileHash -LiteralPath $target -Algorithm MD5).Hash
            '{0,-28} {1,5} B  {2}  ({3})' -f $item.Id, $bytes, $md5, $note
            $written++
        }
    }
    catch {
        $failures += "$($item.Id) : $($_.Exception.Message)"
        "!! $($item.Id) : $($_.Exception.Message)"
    }
}

if ($failures.Count -gt 0) {
    "WIRE PORT FAILED: $($failures.Count) item(s)"
    exit 1
}
"WIRE PORT DONE: $written item(s) written from GregTech's $Kind art"
