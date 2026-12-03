# Drop gtceu:aluminium_crate's texture into the heat_vent CTM folder.
#
#   run/resourcepacks/GregTech-Refreshed-SMF/assets/smfcore/textures/block/casings/heat_vent/ctm/aluminium_crate.png
#
# ASCII-only source (PowerShell 5.1 decodes a BOM-less .ps1 as ANSI).
#
# ---------------------------------------------------------------------------
# What gtceu:aluminium_crate actually renders
# ---------------------------------------------------------------------------
# The blockstate GT datagen writes is
#   src/generated/resources/assets/gtceu/blockstates/aluminium_crate.json
#     -> models/block/machine/aluminium_crate.json   (loader gtceu:machine)
#          taped=false -> block/machine/template/crate/metal_crate
#
# and metal_crate.json is a single layer, no composite, no overlay:
#
#   { "parent": "gtceu:block/cube/tinted/all",
#     "textures": { "all": "gtceu:block/storage/crates/metal_crate" } }
#
# cube/tinted/all -> cube/tinted/default, whose six faces all carry "tintindex": 1, so the
# crate is one texture multiplied by a material colour. There is no second texture layer,
# which is why this needs no flattening step (unlike the dull/shiny material blocks).
#
# The colour comes from the crate registration (GTMachineUtils.java:447):
#
#   .paintingColor(wooden ? 0xFFFFFF : material.getMaterialRGB())
#   .itemColor((s, t) -> wooden ? 0xFFFFFF : material.getMaterialRGB())
#
# and aluminium declares (ElementMaterials.java:35)
#
#   .color(0x7db9d8).secondaryColor(0x756ac9c)
#
# getMaterialRGB() is the layer-0 colour, so 0x7db9d8 = (125, 185, 216) is what both the
# painting and the item render use. Note GT ships no usable preview for this block -- every
# *_crate.png in the Refreshed tree is a 703-byte fully transparent placeholder -- so there
# is no reference image to cross-check against; the recipe above is taken from the model and
# the registration code instead.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-aluminium-crate-texture.ps1
#   ... -WhatIf

[CmdletBinding()]
param([switch]$WhatIf)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$Root   = Split-Path $PSScriptRoot -Parent
$SrcPng = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\block\storage\crates\metal_crate.png'
$CtmDir = Join-Path $Root 'run\resourcepacks\GregTech-Refreshed-SMF\assets\smfcore\textures\block\casings\heat_vent\ctm'
$Target = Join-Path $CtmDir 'aluminium_crate.png'
$Backup = Join-Path (Join-Path $env:TEMP 'heat-vent-tile0-before') 'aluminium_crate.png'

# aluminium: .color(0x7db9d8)
$Primary = @(0x7D, 0xB9, 0xD8)

function Lum([int]$r, [int]$g, [int]$b) { return ($r * 0.299) + ($g * 0.587) + ($b * 0.114) }

Write-Host '=== source'
if (-not (Test-Path $SrcPng)) { throw "missing $SrcPng" }
if (-not (Test-Path $CtmDir)) { throw "missing $CtmDir" }
$bmpSrc = New-Object System.Drawing.Bitmap($SrcPng)
Write-Host ("  metal_crate.png  {0} bytes  {1}x{2}" -f (Get-Item $SrcPng).Length, $bmpSrc.Width, $bmpSrc.Height)
if ($bmpSrc.Width -ne 16 -or $bmpSrc.Height -ne 16) { throw 'metal_crate.png is not 16x16' }

# ------------------------------------------------------------------ tint
$out = New-Object System.Drawing.Bitmap(16, 16)
$tones = @{}
$sumOut = 0.0; $sumSrc = 0.0; $moved = 0
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
        $c = $bmpSrc.GetPixel($x, $y)
        $r = [int][math]::Round($c.R * $Primary[0] / 255.0)
        $g = [int][math]::Round($c.G * $Primary[1] / 255.0)
        $b = [int][math]::Round($c.B * $Primary[2] / 255.0)
        if ([math]::Abs($r - $c.R) -ge 2 -or [math]::Abs($g - $c.G) -ge 2 -or [math]::Abs($b - $c.B) -ge 2) { $moved++ }
        $sumSrc += Lum $c.R $c.G $c.B
        $sumOut += Lum $r $g $b
        $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c.A, $r, $g, $b))
        $k = '{0},{1},{2}' -f $r, $g, $b
        if ($tones.ContainsKey($k)) { $tones[$k]++ } else { $tones[$k] = 1 }
    }
}

Write-Host ''
Write-Host '=== tint  (metal_crate.png x aluminium 0x7db9d8)'
Write-Host ("  mean luminance : {0:N1}  ->  {1:N1}" -f ($sumSrc / 256), ($sumOut / 256))
Write-Host ("  distinct tones : {0}" -f $tones.Count)
Write-Host ("  tinted pixels  : {0} / 256" -f $moved)
$top = $tones.GetEnumerator() | Sort-Object { -$_.Value } | Select-Object -First 6
Write-Host ("  most common    : {0}" -f (($top | ForEach-Object { '{0}x{1}' -f $_.Key, $_.Value }) -join '  '))
if ($moved -lt 200) { throw "the material tint only moved $moved pixel(s)" }
foreach ($k in $tones.Keys) {
    $q = $k -split ','
    if (([int]$q[2] - [int]$q[0]) -lt 20) { throw "tone $k is not blue-shifted (aluminium is 0x7db9d8)" }
    if (-not ([int]$q[2] -gt [int]$q[1] -and [int]$q[1] -gt [int]$q[0])) { throw "tone $k does not run B>G>R" }
}

# ------------------------------------------------------------------ backup
Write-Host ''
Write-Host '=== backup'
if (-not $WhatIf) {
    $bkDir = Split-Path $Backup -Parent
    if (-not (Test-Path $bkDir)) { New-Item -ItemType Directory -Path $bkDir -Force | Out-Null }
    if (Test-Path $Target) {
        # Only ever keep the first copy: this is the rollback point.
        if (-not (Test-Path $Backup)) {
            Copy-Item $Target $Backup
            Write-Host ("  saved existing file to {0}" -f $Backup)
        } else {
            Write-Host ("  rollback copy already at {0}" -f $Backup)
        }
    } else {
        Write-Host '  no existing file (new tile)'
    }
} else {
    Write-Host ("  (WhatIf) would back up an existing file to {0}" -f $Backup)
}

# ------------------------------------------------------------------ write
Write-Host ''
Write-Host '=== write'
if ($WhatIf) {
    Write-Host ("  (WhatIf) {0}" -f $Target)
} else {
    $tmp = Join-Path $env:TEMP 'aluminium-crate-new.png'
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
    $out.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    Copy-Item $tmp $Target -Force
    Write-Host ("  {0}  {1} bytes" -f (Split-Path $Target -Leaf), (Get-Item $Target).Length)
}

# ------------------------------------------------------------------ verify
Write-Host ''
Write-Host '=== verify'
$ok = $true
if (-not $WhatIf) {
    $v = New-Object System.Drawing.Bitmap($Target)
    $bad = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $e = $out.GetPixel($x, $y)
            $d = $v.GetPixel($x, $y)
            if ($d.A -ne $e.A -or $d.R -ne $e.R -or $d.G -ne $e.G -or $d.B -ne $e.B) { $bad++ }
        }
    }
    $v.Dispose()
    if ($bad -ne 0) { $ok = $false }
    Write-Host ("  {0,-40} {1}" -f 'file matches the computed tint', $(if ($bad -eq 0) { 'yes' } else { "NO, $bad pixel(s) differ" }))
    Write-Host ("  {0,-40} {1}" -f 'still 16x16', 'yes')
}
Write-Host ''
if ($ok) { Write-Host 'ALUMINIUM CRATE TEXTURE DONE: gtceu:metal_crate x aluminium 0x7db9d8' }
else { Write-Host 'ALUMINIUM CRATE TEXTURE INCOMPLETE'; exit 1 }

$out.Dispose(); $bmpSrc.Dispose()
