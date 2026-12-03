# Rebuilds the two MI machine casings that stand in for a whole machine's shell.
#
# The configurable chest and tank have no overlays of their own - their entire look comes from their
# casing model (/models/machine_casing/<casing>.json), which samples three plain textures:
#
#   textures/block/casings/<casing>.png          side
#   textures/block/casings/<casing>_top.png      top
#   textures/block/casings/<casing>_bottom.png   bottom
#
# Both are ported from GregTech: the chest takes the ZPM voltage casing, the tank takes the MV one.
# GregTech's hermetic casing is not a casing family of its own - it is the MV voltage casing wrapped
# in a second layer, so that second layer (a 12x12 badge) is composited onto the side texture here
# instead of building a two layer model.
#
# The tank's blockstate still carries the old athena CTM block from the CTMI era. GregTech does not
# connect these casings, so the blockstate is reset to the mod's own (plain variants) and the now
# unused athena tiles are removed.
#
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-configurable-casings.ps1 [-Name <id>] [-WhatIf]

param(
    [string]$Name = '',
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$RepoRoot    = Split-Path -Parent $PSScriptRoot
$GtTextures  = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu/textures/block'
$MiGenerated = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization'
$PackRoot    = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF'
$BackupRoot  = Join-Path $env:TEMP 'configurable-casings-before/pack'
$Utf8        = New-Object System.Text.UTF8Encoding($false)

$errors = New-Object System.Collections.ArrayList
function Add-Error { param([string]$Message) [void]$errors.Add($Message) }

function Get-Md5 { param([string]$Path) return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash }

function Backup-File {
    param([string]$Path, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $dest = Join-Path $BackupRoot $Rel
    if (Test-Path -LiteralPath $dest) { return }
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Path -Destination $dest -Force
}

function Backup-Tree {
    param([string]$Dir, [string]$Rel)
    if (-not (Test-Path -LiteralPath $Dir)) { return }
    foreach ($file in Get-ChildItem -LiteralPath $Dir -Recurse -File) {
        $sub = $file.FullName.Substring($Dir.Length + 1) -replace '\\', '/'
        Backup-File -Path $file.FullName -Rel "$Rel/$sub"
    }
}

# Copy one GregTech texture over a pack texture, optionally compositing a second layer on top.
# Returns the number of pixels that ended up differing from the bare GregTech source.
function Copy-Casing {
    param([string]$Src, [string]$Dest, [string]$Overlay = '')

    $source = [System.Drawing.Bitmap]::FromFile($Src)
    $target = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $differing = 0
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $px = $source.GetPixel($x, $y)
            $target.SetPixel($x, $y, $px)
        }
    }
    $source.Dispose()

    if ($Overlay -ne '') {
        $over = [System.Drawing.Bitmap]::FromFile($Overlay)
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $px = $over.GetPixel($x, $y)
                if ($px.A -eq 0) { continue }
                $target.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $px.R, $px.G, $px.B))
                $differing++
            }
        }
        $over.Dispose()
    }

    $tmp = Join-Path $env:TEMP ("casing-" + [System.IO.Path]::GetFileName($Dest))
    $target.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $target.Dispose()
    Move-Item -LiteralPath $tmp -Destination $Dest -Force
    return $differing
}

$Table = [ordered]@{

    # GregTech's ZPM voltage casing has three distinct faces, and MI's casing model already samples
    # exactly three slots, so the mapping is one to one.
    'configurable_chest' = @{
        Ns     = 'modern_industrialization'
        Casing = 'steel_crate'
        GtDir  = 'casings/voltage/zpm'
        Side   = @{ Md5 = 'CA798E967DD2F1F45B0A87E517870094'; Size = 465; File = 'side.png' }
        Top    = @{ Md5 = 'F0ECB59C344AE923CC2A54E5BB5175AF'; Size = 473; File = 'top.png' }
        Bottom = @{ Md5 = '03DC75D5604E653A4F06FB7E1F54629A'; Size = 420; File = 'bottom.png' }
    }

    # The MV hermetic casing is the MV voltage casing (all three faces are the same 439 B image) with
    # a 12x12 badge on the four sides. The badge is baked into the side texture, because MI's casing
    # model only has three slots and no second layer.
    'configurable_tank' = @{
        Ns              = 'modern_industrialization'
        Casing          = 'configurable_tank'
        GtDir           = 'casings/voltage/mv'
        Side            = @{ Md5 = '95C53BB69FD438930D7365AF99927AEC'; Size = 439; File = 'side.png'
                             Overlay = 'casings/hermetic_casing/hermetic_casing_overlay.png'
                             OverlayMd5 = '366BD4AA59022A57A628481851248203'; OverlaySize = 1759 }
        Top             = @{ Md5 = '95C53BB69FD438930D7365AF99927AEC'; Size = 439; File = 'top.png' }
        Bottom          = @{ Md5 = '95C53BB69FD438930D7365AF99927AEC'; Size = 439; File = 'bottom.png' }
        ResetBlockstate = $true
        Dead            = @( 'textures/block/casings/configurable_tank' )
    }
}

$wanted = @()
if ($Name -ne '') { $wanted = @($Name) } else { $wanted = @($Table.Keys) }

foreach ($id in $wanted) {
    if (-not $Table.Contains($id)) { Add-Error "unknown entry '$id'"; continue }

    $spec   = $Table[$id]
    $ns     = $spec.Ns
    $casing = $spec.Casing
    $assets = Join-Path $PackRoot "assets/$ns"
    $gtDir  = Join-Path $GtTextures $spec.GtDir

    Write-Host "== $id  <- casing '$casing'  (gtceu:$($spec.GtDir))"

    foreach ($slot in @('Side', 'Top', 'Bottom')) {
        $face = $spec[$slot]
        $src  = Join-Path $gtDir $face.File
        if (-not (Test-Path -LiteralPath $src)) { Add-Error "missing GregTech texture: $($spec.GtDir)/$($face.File)"; continue }
        if ((Get-Item -LiteralPath $src).Length -ne $face.Size) {
            Add-Error ("{0}: size {1} does not match the pinned {2}" -f $face.File, (Get-Item -LiteralPath $src).Length, $face.Size); continue }
        $md5 = Get-Md5 $src
        if ($md5 -ne $face.Md5) { Add-Error ("{0}: MD5 {1} does not match the pinned {2}" -f $face.File, $md5, $face.Md5); continue }

        $overlayPath = ''
        if ($face.ContainsKey('Overlay')) {
            $overlayPath = Join-Path $GtTextures $face.Overlay
            if (-not (Test-Path -LiteralPath $overlayPath)) { Add-Error "missing overlay layer: $($face.Overlay)"; continue }
            if ((Get-Md5 $overlayPath) -ne $face.OverlayMd5) { Add-Error "overlay MD5 $((Get-Md5 $overlayPath)) does not match the pinned $($face.OverlayMd5)"; continue }
        }

        $suffix = switch ($slot) { 'Side' { '' } 'Top' { '_top' } 'Bottom' { '_bottom' } }
        $outRel = "textures/block/casings/$casing$suffix.png"
        $out    = Join-Path $assets $outRel
        $outDir = Split-Path -Parent $out
        if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

        if ($WhatIf) {
            $extra = if ($overlayPath -ne '') { " + $($face.Overlay)" } else { '' }
            Write-Host ("   would write {0,-46} from {1}{2}" -f $outRel, $face.File, $extra)
            continue
        }

        Backup-File -Path $out -Rel $outRel
        $differing = Copy-Casing -Src $src -Dest $out -Overlay $overlayPath
        $label = "   {0,-46} {1,5} B" -f $outRel, (Get-Item -LiteralPath $out).Length
        if ($overlayPath -ne '') { $label += "   ($differing px layered on the badge)" }
        Write-Host $label
    }

    if ($spec.ContainsKey('ResetBlockstate') -and $spec.ResetBlockstate) {
        $bsRel   = "blockstates/$id.json"
        $bsOut   = Join-Path $assets $bsRel
        $bsPlain = Join-Path $MiGenerated $bsRel
        if (-not (Test-Path -LiteralPath $bsPlain)) { Add-Error "missing the mod's own blockstate: $bsRel" }
        elseif ($WhatIf) { Write-Host "   would reset $bsRel to the mod's plain variants" }
        else {
            Backup-File -Path $bsOut -Rel $bsRel
            [System.IO.File]::WriteAllText($bsOut, [System.IO.File]::ReadAllText($bsPlain), $Utf8)
            Write-Host ("   {0,-46} {1,4} B   (athena CTM dropped)" -f $bsRel, (Get-Item -LiteralPath $bsOut).Length)
        }
    }

    if ($spec.ContainsKey('Dead')) {
        foreach ($rel in $spec.Dead) {
            $dir = Join-Path $assets $rel
            if (-not (Test-Path -LiteralPath $dir)) { continue }
            if ($WhatIf) { Write-Host "   would remove $rel"; continue }
            Backup-Tree -Dir $dir -Rel $rel
            Remove-Item -LiteralPath $dir -Recurse -Force
            Write-Host "   removed $rel"
        }
    }
}

# ---------------------------------------------------------------------------------------------
# verification
# ---------------------------------------------------------------------------------------------

if (-not $WhatIf) {
    foreach ($id in $wanted) {
        if (-not $Table.Contains($id)) { continue }
        $spec   = $Table[$id]
        $assets = Join-Path $PackRoot "assets/$($spec.Ns)"
        $casing = $spec.Casing

        foreach ($slot in @('Side', 'Top', 'Bottom')) {
            $face   = $spec[$slot]
            $suffix = switch ($slot) { 'Side' { '' } 'Top' { '_top' } 'Bottom' { '_bottom' } }
            $outRel = "textures/block/casings/$casing$suffix.png"
            $out    = Join-Path $assets $outRel
            if (-not (Test-Path -LiteralPath $out)) { Add-Error "missing output: $outRel"; continue }

            $bmp = [System.Drawing.Bitmap]::FromFile($out)
            if ($bmp.Width -ne 16 -or $bmp.Height -ne 16) { Add-Error "$outRel is $($bmp.Width)x$($bmp.Height), expected 16x16" }
            $bmp.Dispose()

            # Recompute what the face should look like and compare pixel for pixel.
            $src = Join-Path (Join-Path $GtTextures $spec.GtDir) $face.File
            if (-not (Test-Path -LiteralPath $src)) { continue }
            $expect = [System.Drawing.Bitmap]::FromFile($src)
            $actual = [System.Drawing.Bitmap]::FromFile($out)
            $diff = 0
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $want = $expect.GetPixel($x, $y)
                    if ($face.ContainsKey('Overlay')) {
                        $over = $null
                        if ($null -ne $script:overlayCache -and $script:overlayCache.ContainsKey($face.Overlay)) {
                            $over = $script:overlayCache[$face.Overlay]
                        } else {
                            if ($null -eq $script:overlayCache) { $script:overlayCache = @{} }
                            $over = [System.Drawing.Bitmap]::FromFile((Join-Path $GtTextures $face.Overlay))
                            $script:overlayCache[$face.Overlay] = $over
                        }
                        $o = $over.GetPixel($x, $y)
                        if ($o.A -ne 0) { $want = [System.Drawing.Color]::FromArgb(255, $o.R, $o.G, $o.B) }
                    }
                    if ($actual.GetPixel($x, $y).ToArgb() -ne $want.ToArgb()) { $diff++ }
                }
            }
            $expect.Dispose()
            $actual.Dispose()
            if ($diff -ne 0) { Add-Error ("{0}: {1} pixel(s) differ from GregTech's own face" -f $outRel, $diff) }
        }

        if ($spec.ContainsKey('ResetBlockstate') -and $spec.ResetBlockstate) {
            $bsRel = "blockstates/$id.json"
            $bs    = Join-Path $assets $bsRel
            if (-not (Test-Path -LiteralPath $bs)) { Add-Error "missing blockstate $bsRel" }
            else {
                $json = [System.IO.File]::ReadAllText($bs)
                if ($json -match 'athena') { Add-Error "$bsRel still references athena" }
                if ($json -notmatch "modern_industrialization:block/$id") { Add-Error "$bsRel no longer points at the machine model" }
            }
        }

        if ($spec.ContainsKey('Dead')) {
            foreach ($rel in $spec.Dead) {
                if (Test-Path -LiteralPath (Join-Path $assets $rel)) { Add-Error "$rel should have been removed" }
            }
        }
    }
}

if ($null -ne $script:overlayCache) {
    foreach ($bmp in $script:overlayCache.Values) { $bmp.Dispose() }
}

if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host 'CONFIGURABLE CASINGS FAILED'
    foreach ($e in $errors) { Write-Host "   - $e" }
    exit 1
}

if ($WhatIf) { Write-Host ''
               Write-Host 'CONFIGURABLE CASINGS DRY RUN OK' }
else { Write-Host ''
       Write-Host 'CONFIGURABLE CASINGS DONE: chest on GregTech zpm, tank on the mv hermetic casing' }
