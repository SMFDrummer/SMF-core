# port-smfcore-annealed-copper.ps1 -- GregTech's art onto smfcore's own annealed copper items.
#
# Scope: this script owns exactly two files under
#   src/main/resources/assets/smfcore/textures/item
# and nothing else. It never touches the resource pack (run/resourcepacks/...), never touches
# smfcore's block textures, and never touches any other item -- the two names below are an explicit
# list, there is no wildcard anywhere in this file. tools/port-smfcore-cobalt.ps1 is the sibling for
# the cobalt family and this script deliberately does not overlap it: no id appears in both.
#
# The two, and why they need different treatment
# ----------------------------------------------
#   annealed_copper_rod
#       GregTech ships this one as a real sprite. The 128x128 file in
#       .refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu is a clean 8x nearest-neighbour upscale
#       of the 16x16 art (Test-Clean8x proves it per pixel: every 8x8 block is one flat colour), so
#       sampling at (x*8, y*8) recovers the original losslessly. Shape and shading both come from
#       GregTech; the 8 shades are already baked in:
#           732B1A 8C4329 A6613D BF8453 DBAD6D EFBE78 F3D1A1 F7E5CB
#       Note the silhouette changes: smfcore's current rod is 52 opaque, GregTech's is 44. That is
#       intended -- the point of the mapping is that smfcore's rod becomes GregTech's rod.
#
#   annealed_copper_large_plate
#       GregTech has no 16x16 large plate. Its "large plate" is the dense plate *mask* under
#       material_sets/<set>/plate_dense{, _secondary, _overlay}.png, tinted at runtime, and its
#       double-ingot/large-plate art only exists as the preview render. So this one is a white model
#       times a palette, the same recipe the pack already ran for every other MI material
#       (tools/port-double-ingots.ps1, tools/port-large-plates.ps1):
#
#         white model = the pack's own modern_industrialization:aluminum_large_plate.png. That is
#                       the sprite the player actually sees, because the pack overrides MI's art.
#                       It supplies the alpha mask (the shape, 97 opaque) and the luminance field
#                       (the shading, 8 shades).
#         palette     = the shades of modern_industrialization:annealed_copper_plate.png, i.e. the
#                       annealed copper plate colour ramp the pack already ships:
#                           692718 823F27 8F5435 9C6C44 C29A61 EFBE78 F3D1A1 F7E5CB
#                       That file is the pack's port of GregTech's own annealed_copper_plate, and
#                       the two palettes are in fact identical shade for shade -- the script asserts
#                       that on every run (see $ExpectPalette), so if either side drifts the run
#                       aborts instead of silently painting with the wrong ramp.
#         result      = every opaque pixel is normalised across the white model and linearly
#                       interpolated into the palette, so smfcore's plate inherits the aluminum
#                       sprite's exact lighting and only its hue changes.
#
#       Interpolation, not nearest-rank. The white model carries 8 distinct shades while the palette
#       has 8 entries, so a rank lookup would collapse the two together and flatten the light; the
#       measured difference is rank 7 colours vs. interpolated 8, and interpolation is what
#       tools/port-double-ingots.ps1 / port-large-plates.ps1 do for every material already in the
#       pack. Keeping the same maths is what makes smfcore's plate sit next to the ported MI plates
#       without a seam.
#
#       The silhouette changes here too: smfcore's current large plate is 142 opaque (a rectangle),
#       the aluminum white model is 97 (a diamond). Intended, as with the rod.
#
# Reporting contract
# ------------------
#   (no switch)  writes the two PNGs, backing each original up first
#   -List        pure report: what each target is built from and what is on disk right now
#   -WhatIf      pure report: the same, plus the byte/opaque/colour counts that would be written
#   -Restore     puts the two originals back from the backup directory and removes nothing
# None of -List / -WhatIf create the backup directory or touch a file.
#
# Backup root: %TEMP%\port-smfcore-annealed-copper-before\<path relative to the repo root>, so a
# restore can never guess wrong about which src/ tree a file came from.

param(
    [string[]]$Name = @(),
    [switch]$Restore,
    [switch]$WhatIf,
    [switch]$List
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$RepoRoot   = Split-Path -Parent $PSScriptRoot
$ModAssets  = Join-Path $RepoRoot 'src/main/resources/assets/smfcore'
$ItemDir    = Join-Path $ModAssets 'textures/item'
$GtRoot     = Join-Path $RepoRoot '.refer/GregTech_Refreshed_v0.7_Modern/assets/gtceu'
# The white model and the palette source both live in the pack: that is the art the player sees for
# modern_industrialization:aluminum_large_plate / annealed_copper_plate in game. Read-only for us.
$MiItemDir  = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization/textures/item'
$BackupRoot = Join-Path $env:TEMP 'port-smfcore-annealed-copper-before'

$Size  = 16
$Scale = 8

# ---------------------------------------------------------------------------------------------------
# The two. Mode decides how the target is built:
#   Down  - clean 8x nearest-neighbour downsample of a GregTech item sprite
#   White - white model (the pack's aluminum sprite) x a palette, by normalised luminance
# ---------------------------------------------------------------------------------------------------
$Table = [ordered]@{
    'annealed_copper_rod'         = @{ Mode = 'Down';  Gt = 'annealed_copper_rod.png'; Dir = 'item' }
    'annealed_copper_large_plate' = @{ Mode = 'White'; White = 'aluminum_large_plate.png'; Palette = 'annealed_copper_plate.png'; Dir = 'item' }
}

# The annealed copper plate ramp, dark to light. Both sources must produce exactly this, in this
# order, or the run aborts: the pack copy and GregTech's own copy are two independent witnesses and a
# disagreement means one of them was re-ported behind our back.
$ExpectPalette = @('692718', '823F27', '8F5435', '9C6C44', 'C29A61', 'EFBE78', 'F3D1A1', 'F7E5CB')

# ---------------------------------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------------------------------
function Get-Lum {
    param($c)
    return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
}

function Get-Colour {
    param([int]$A, [int]$R, [int]$G, [int]$B)
    return [System.Drawing.Color]::FromArgb($A, $R, $G, $B)
}

function Count-Opaque {
    param([System.Drawing.Bitmap]$Bmp)
    $n = 0
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            if ($Bmp.GetPixel($x, $y).A -ne 0) { $n++ }
        }
    }
    return $n
}

function Get-ColourCount {
    param([System.Drawing.Bitmap]$Bmp)
    $seen = @{}
    for ($y = 0; $y -lt $Bmp.Height; $y++) {
        for ($x = 0; $x -lt $Bmp.Width; $x++) {
            $c = $Bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $seen.ContainsKey($k)) { $seen[$k] = $true }
        }
    }
    return $seen.Count
}

function Test-Clean8x {
    # True only when every 8x8 block of the 128x128 sheet is one flat colour, i.e. the sheet is a
    # nearest-neighbour upscale of a real 16x16 sprite and sampling recovers it losslessly. This is
    # the guard against treating a hand-drawn 128x128 as an upscale and destroying it.
    param([System.Drawing.Bitmap]$Bmp)
    if ($Bmp.Width -ne ($Size * $Scale) -or $Bmp.Height -ne ($Size * $Scale)) { return $false }
    $bad = 0
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $ref = $Bmp.GetPixel($x * $Scale, $y * $Scale)
            for ($dy = 0; $dy -lt $Scale; $dy++) {
                for ($dx = 0; $dx -lt $Scale; $dx++) {
                    $c = $Bmp.GetPixel($x * $Scale + $dx, $y * $Scale + $dy)
                    if ($c.ToArgb() -ne $ref.ToArgb()) { $bad++ }
                }
            }
        }
    }
    return ($bad -eq 0)
}

function Get-Downsampled {
    param([System.Drawing.Bitmap]$Bmp)
    $out = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $Size; $y++) {
        for ($x = 0; $x -lt $Size; $x++) {
            $out.SetPixel($x, $y, $Bmp.GetPixel($x * $Scale, $y * $Scale))
        }
    }
    return $out
}

function Get-Ramp {
    # Every distinct opaque colour of the reference sprite, ordered dark to light. The reference here
    # is a real 16x16 sprite (the pack's annealed copper plate), not a 128x128 preview, so every
    # pixel is read: there is nothing to sample past.
    param([System.Drawing.Bitmap]$Ref)
    $acc = @{}
    for ($y = 0; $y -lt $Ref.Height; $y++) {
        for ($x = 0; $x -lt $Ref.Width; $x++) {
            $c = $Ref.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $k = "$($c.R),$($c.G),$($c.B)"
            if (-not $acc.ContainsKey($k)) { $acc[$k] = @($c.R, $c.G, $c.B) }
        }
    }
    $list = @($acc.Values)
    $ordered = @($list | Sort-Object { Get-Lum (Get-Colour 255 $_[0] $_[1] $_[2]) })
    return $ordered
}

function Get-PaletteHex {
    param($Ramp)
    return @($Ramp | ForEach-Object { '{0:X2}{1:X2}{2:X2}' -f $_[0], $_[1], $_[2] })
}

function Get-WhiteModelled {
    # The white model supplies BOTH the alpha mask and the luminance field; only the hue is replaced.
    # Every opaque pixel's luminance is normalised across the whole sprite and then linearly
    # interpolated into the palette. Interpolation (not a nearest-rank lookup) matters: a rank
    # lookup would quantise the model's light back into a handful of flat steps.
    param([System.Drawing.Bitmap]$White, $Ramp)

    $min = [double]::MaxValue
    $max = [double]::MinValue
    $field = New-Object 'double[]' ($White.Width * $White.Height)
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            $l = Get-Lum $c
            $field[$y * $White.Width + $x] = $l
            if ($l -lt $min) { $min = $l }
            if ($l -gt $max) { $max = $l }
        }
    }
    $span = $max - $min
    if ($span -le 0) { $span = 1.0 }
    $n = @($Ramp).Count
    $last = $n - 1
    if ($last -lt 1) { $last = 1 }

    $out = New-Object System.Drawing.Bitmap($White.Width, $White.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $White.Height; $y++) {
        for ($x = 0; $x -lt $White.Width; $x++) {
            $c = $White.GetPixel($x, $y)
            if ($c.A -eq 0) {
                $out.SetPixel($x, $y, (Get-Colour 0 0 0 0))
                continue
            }
            $t = ($field[$y * $White.Width + $x] - $min) / $span
            $pos = $t * $last
            $lo = [int][math]::Floor($pos)
            if ($lo -lt 0) { $lo = 0 }
            if ($lo -gt $last) { $lo = $last }
            $hi = [int][math]::Min($lo + 1, $last)
            $f = $pos - $lo
            $a = $Ramp[$lo]
            $b = $Ramp[$hi]
            $out.SetPixel($x, $y, (Get-Colour 255 (
                [int][math]::Round($a[0] + ($b[0] - $a[0]) * $f)) (
                [int][math]::Round($a[1] + ($b[1] - $a[1]) * $f)) (
                [int][math]::Round($a[2] + ($b[2] - $a[2]) * $f))))
        }
    }
    return $out
}

function Backup-File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rel = $Path.Substring($RepoRoot.Length).TrimStart('\', '/')
    $dest = Join-Path $BackupRoot $rel
    $parent = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    if (Test-Path -LiteralPath $dest) { return }   # keep the first copy, never overwrite the baseline
    Copy-Item -LiteralPath $Path -Destination $dest
}

function Save-Png {
    # Write-then-replace. Move-Item -Force onto an existing file in the same directory throws
    # "Cannot create a file when that file already exists" on Windows often enough to matter on
    # reruns, so the replacement goes through File.Copy(..., $true) and the temp is cleaned up.
    param([System.Drawing.Bitmap]$Bmp, [string]$Path)
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $tmp = "$Path.new"
    $Bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    [System.IO.File]::Copy($tmp, $Path, $true)
    Remove-Item -LiteralPath $tmp -Force
}

# ---------------------------------------------------------------------------------------------------
# target selection
# ---------------------------------------------------------------------------------------------------
$all = @($Table.Keys)
$wanted = $all
if (@($Name).Count -gt 0) {
    $picked = @()
    foreach ($n in @($Name)) {
        if (-not $Table.Contains($n)) {
            throw "unknown name '$n'; expected one of: $($all -join ', ')"
        }
        $picked += $n
    }
    $wanted = $picked
}

if ($Restore) {
    if (-not (Test-Path -LiteralPath $BackupRoot)) { throw "nothing to restore from: $BackupRoot does not exist" }
    $restored = 0
    foreach ($id in $wanted) {
        $spec = $Table[$id]
        $dest = Join-Path $ItemDir "$id.png"
        $rel  = $dest.Substring($RepoRoot.Length).TrimStart('\', '/')
        $save = Join-Path $BackupRoot $rel
        if (-not (Test-Path -LiteralPath $save)) { Write-Host ("  skip {0}: no copy in the backup" -f $id); continue }
        Copy-Item -LiteralPath $save -Destination $dest -Force
        Write-Host ("  restored {0}  {1} B" -f $id, (Get-Item -LiteralPath $dest).Length)
        $restored++
    }
    Write-Host ""
    Write-Host ("PORT-SMF CORE ANNEALED COPPER RESTORED: {0} file(s)" -f $restored)
    return
}

# ---------------------------------------------------------------------------------------------------
# -List
# ---------------------------------------------------------------------------------------------------
if ($List) {
    Write-Host ("PORT-SMF CORE ANNEALED COPPER -- plan ({0} file(s))" -f $wanted.Count)
    Write-Host "  mod assets : $ModAssets"
    Write-Host "  gt sprite  : $GtRoot"
    Write-Host "  pack item  : $MiItemDir"
    Write-Host ('  palette    : {0}  (annealed copper plate, dark to light)' -f ($ExpectPalette -join ' '))
    Write-Host "  backup     : $BackupRoot"
    Write-Host ""
    foreach ($id in $wanted) {
        $spec = $Table[$id]
        $dest = Join-Path $ItemDir "$id.png"
        $mode = $spec.Mode
        if ($mode -eq 'Down') {
            $src = Join-Path $GtRoot $spec.Gt
            $size = 'missing'
            if (Test-Path -LiteralPath $src) {
                $b = New-Object System.Drawing.Bitmap($src)
                $size = "$($b.Width)x$($b.Height)"
                $b.Dispose()
            }
            Write-Host ("  {0,-30} {1,-5} sprite={2} ({3}) -> {4}" -f $id, $mode, $spec.Gt, $size, $dest.Substring($ModAssets.Length + 1))
        } else {
            Write-Host ("  {0,-30} {1,-5} white<-{2} palette<-{3} -> {4}" -f $id, $mode, $spec.White, $spec.Palette, $dest.Substring($ModAssets.Length + 1))
        }
        if (Test-Path -LiteralPath $dest) {
            $b = New-Object System.Drawing.Bitmap($dest)
            Write-Host ("  {0,-30}       now {1}x{2} opaque={3} colours={4} {5} B" -f '', $b.Width, $b.Height, (Count-Opaque $b), (Get-ColourCount $b), (Get-Item -LiteralPath $dest).Length)
            $b.Dispose()
        } else {
            Write-Host ("  {0,-30}       now <absent>" -f '')
        }
    }
    return
}

# ---------------------------------------------------------------------------------------------------
# palette guard: read both witnesses before writing anything
#
# The pack's annealed_copper_plate and GregTech's own annealed_copper_plate are two independent
# witnesses for the same ramp. Both are checked against $ExpectPalette up front, so a re-port on
# either side aborts the run instead of painting with a ramp that drifted.
# ---------------------------------------------------------------------------------------------------
$packPalettePath = Join-Path $MiItemDir 'annealed_copper_plate.png'
$gtPalettePath   = Join-Path $GtRoot 'annealed_copper_plate.png'

function Test-Palette {
    param([string]$Label, [System.Drawing.Bitmap]$Bmp)
    $ramp = Get-Ramp $Bmp
    $hexes = Get-PaletteHex $ramp
    $want = @($ExpectPalette)
    if (@($hexes).Count -ne $want.Count) {
        throw "$Label has $(@($hexes).Count) shades, expected $($want.Count) ($($hexes -join ' '))"
    }
    for ($i = 0; $i -lt $want.Count; $i++) {
        if ($hexes[$i] -ne $want[$i]) {
            throw "$Label shade $i is $($hexes[$i]), expected $($want[$i]) -- the annealed copper ramp drifted (got: $($hexes -join ' '))"
        }
    }
    return $hexes
}

if (-not (Test-Path -LiteralPath $packPalettePath)) { throw "pack palette source missing: $packPalettePath" }
if (-not (Test-Path -LiteralPath $gtPalettePath)) { throw "gt palette source missing: $gtPalettePath" }

$packBmp = New-Object System.Drawing.Bitmap($packPalettePath)
try {
    $packHexes = Test-Palette 'pack annealed_copper_plate' $packBmp
} finally {
    $packBmp.Dispose()
}

$gtSheet = New-Object System.Drawing.Bitmap($gtPalettePath)
$gtSmall = $null
try {
    if (-not (Test-Clean8x $gtSheet)) { throw "gtceu:annealed_copper_plate is not a clean ${Scale}x upscale" }
    $gtSmall = Get-Downsampled $gtSheet
    $gtHexes = Test-Palette 'gtceu:annealed_copper_plate' $gtSmall
} finally {
    if ($gtSmall) { $gtSmall.Dispose() }
    $gtSheet.Dispose()
}

Write-Host ('  palette   : pack {0}' -f ($packHexes -join ' '))
Write-Host ('              gtceu {0}  (identical: {1})' -f ($gtHexes -join ' '), ((($packHexes -join ',') -eq ($gtHexes -join ','))))

# ---------------------------------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------------------------------
Write-Host ""
$done = 0
$errors = New-Object System.Collections.Generic.List[string]

foreach ($id in $wanted) {
    $spec = $Table[$id]
    $dest = Join-Path $ItemDir "$id.png"
    Write-Host ("[{0}]  mode={1}" -f $id, $spec.Mode)

    $result = $null
    $note = ''

    if ($spec.Mode -eq 'Down') {
        $src = Join-Path $GtRoot $spec.Gt
        if (-not (Test-Path -LiteralPath $src)) { $errors.Add("${id}: sprite missing: $($spec.Gt)"); continue }
        $sheet = New-Object System.Drawing.Bitmap($src)
        try {
            $before = (Get-Item -LiteralPath $src).Length
            if (-not (Test-Clean8x $sheet)) {
                $errors.Add("${id}: $($spec.Gt) is not a clean ${Scale}x upscale")
                continue
            }
            $result = Get-Downsampled $sheet
            $note = "clean ${Scale}x downsample"
            Write-Host ("   GT sprite : {0}  {1} B  {2}x{3}" -f $spec.Gt, $before, $sheet.Width, $sheet.Height)
        } finally {
            $sheet.Dispose()
        }
    } else {
        $whiteSrc = Join-Path $MiItemDir $spec.White
        if (-not (Test-Path -LiteralPath $whiteSrc)) { $errors.Add("${id}: white model missing: $($spec.White)"); continue }
        $paletteSrc = Join-Path $MiItemDir $spec.Palette
        if (-not (Test-Path -LiteralPath $paletteSrc)) { $errors.Add("${id}: palette source missing: $($spec.Palette)"); continue }

        $white = New-Object System.Drawing.Bitmap($whiteSrc)
        $pal   = New-Object System.Drawing.Bitmap($paletteSrc)
        try {
            if ($white.Width -ne $Size -or $white.Height -ne $Size) {
                $errors.Add("${id}: white model $($spec.White) is $($white.Width)x$($white.Height), expected ${Size}x${Size}")
                continue
            }
            $ramp = Get-Ramp $pal
            $hexes = Get-PaletteHex $ramp
            if ((@($hexes) -join ',') -ne (@($ExpectPalette) -join ',')) {
                $errors.Add("${id}: palette from $($spec.Palette) is $($hexes -join ' '), expected $($ExpectPalette -join ' ')")
                continue
            }
            $result = Get-WhiteModelled $white $ramp
            $note = "white model $($spec.White), palette from $($spec.Palette) ($(@($ramp).Count) shades)"
            Write-Host ("   palette   : {0}  {1} shades  {2}" -f $spec.Palette, @($ramp).Count, ($hexes -join ' '))
            Write-Host ("   white     : {0} opaque={1} colours={2}" -f $spec.White, (Count-Opaque $white), (Get-ColourCount $white))
        } finally {
            $pal.Dispose()
            $white.Dispose()
        }
    }

    if ($result -eq $null) { $errors.Add("${id}: nothing produced"); continue }

    try {
        $op = Count-Opaque $result
        $co = Get-ColourCount $result
        if ($op -le 0) { $errors.Add("${id}: produced a fully transparent sprite"); continue }
        if ($result.Width -ne $Size -or $result.Height -ne $Size) { $errors.Add("${id}: produced $($result.Width)x$($result.Height)"); continue }

        if ($WhatIf) {
            Write-Host ("   would write {0}  opaque={1} colours={2}  ({3})" -f $dest.Substring($ModAssets.Length + 1), $op, $co, $note)
        } else {
            Backup-File -Path $dest
            Save-Png -Bmp $result -Path $dest
            Write-Host ("   wrote     : {0}  {1} B  opaque={2} colours={3}  ({4})" -f $dest.Substring($ModAssets.Length + 1), (Get-Item -LiteralPath $dest).Length, $op, $co, $note)
        }
        $done++
    } finally {
        $result.Dispose()
    }
}

Write-Host ""
if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host ("  x " + $e) }
    Write-Host ""
    Write-Host ("PORT-SMF CORE ANNEALED COPPER FAILED: {0} problem(s), {1} file(s) written" -f $errors.Count, $done)
    exit 1
}

if ($WhatIf) {
    Write-Host ("PORT-SMF CORE ANNEALED COPPER DONE: {0} file(s) would write, 0 problems" -f $done)
} else {
    Write-Host ("PORT-SMF CORE ANNEALED COPPER DONE: {0} file(s) written, 0 problems" -f $done)
}
Write-Host ("  into : src\main\resources\assets\smfcore")
Write-Host ("  backup: {0}" -f $BackupRoot)
