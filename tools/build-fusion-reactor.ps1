# Ports the GregTech fusion reactor face onto MI's fusion reactor controller.
#
# GT draws the controller face in two layers: `overlay_front` (a 16x16 screen plate, 144 opaque
# pixels, 34 greys) and `overlay_front_emissive` (a 16x64 strip, 4 frames of 22/23/27/28 cyan
# pixels that pulse). GT stacks them with a `cube_2_layer` model; MI's machine model has exactly one
# sprite per slot, so the emissive frame is composited onto the plate here and the finished sheet is
# what MI renders.
#
# Outputs (resource pack, `modern_industrialization` namespace):
#   textures/block/machines/fusion_reactor/overlay_front.png        16x16  plate + emissive frame 0
#   textures/block/machines/fusion_reactor/overlay_front_active.png  16x64  four frames, same order
#   textures/block/machines/fusion_reactor/overlay_front_active.png.mcmeta   frametime 8 (GT's own)
#   models/block/fusion_reactor.json   MI's model with `"casing": "ev"` -> `"casing": "fusion_casing"`
#
# The casing model itself (`assets/modern_industrialization/models/machine_casing/fusion_casing.json`)
# ships in the mod jar, because MI never registers a casing by that name -- see SMFCore's
# `MachineCasings.createBlockImitation` call and MultiblockMachinesFusionCasingMixin.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-fusion-reactor.ps1 [-Name <id>] [-WhatIf]

param(
    [string[]] $Name,
    [switch] $WhatIf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

$RepoRoot = Split-Path -Parent $PSScriptRoot
$GtRoot = Join-Path $RepoRoot '.refer/GregTech-Modern-1.21/src/main/resources/assets/gtceu'
$MiGenerated = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/generated/resources/assets/modern_industrialization'
$PackRoot = Join-Path $RepoRoot 'run/resourcepacks/GregTech-Refreshed-SMF/assets/modern_industrialization'
$BackupRoot = Join-Path $env:TEMP 'fusion-reactor-before'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Utf8Read = New-Object System.Text.UTF8Encoding($false)

$Table = [ordered]@{
    'fusion_reactor' = @{
        Ns = 'modern_industrialization'
        TextureDir = 'textures/block/machines/fusion_reactor'
        ModelPath = 'models/block/fusion_reactor.json'
        GtFront = 'textures/block/multiblock/fusion_reactor/overlay_front.png'
        Md5Front = 'C0D12FDCC54FA91D2D579A641ABB2487'
        SizeFront = 366
        GtEmissive = 'textures/block/multiblock/fusion_reactor/overlay_front_emissive.png'
        Md5Emissive = '14866C3A2E6CD0C6254BCD8327B96153'
        SizeEmissive = 387
        Frames = 4
        FrameTime = 8
        ModelMd5 = '6DA30B616DFA563B994AB7926577E373'
        CasingFrom = '"casing": "ev"'
        CasingTo = '"casing": "fusion_casing"'
    }
}

$wanted = if ($Name) { $Name } else { @($Table.Keys) }
foreach ($id in $wanted) {
    if (-not $Table.Contains($id)) { throw "unknown entry '$id'; known: $(@($Table.Keys) -join ', ')" }
}

$errors = New-Object System.Collections.Generic.List[string]

function Assert-File {
    param([string] $Path, [string] $Md5, [long] $Size, [string] $What)
    if (-not (Test-Path $Path)) { throw "$What not found: $Path" }
    $item = Get-Item $Path
    if ($item.Length -ne $Size) { throw "$What is $($item.Length) B, expected $Size B ($Path)" }
    $hash = (Get-FileHash $Path -Algorithm MD5).Hash
    if ($hash -ne $Md5) { throw "$What MD5 is $hash, expected $Md5 ($Path)" }
}

function Backup-File {
    param([string] $Path, [string] $Relative)
    if (-not (Test-Path $Path)) { return }
    $dest = Join-Path (Join-Path $BackupRoot 'pack') $Relative
    if (Test-Path $dest) { return }
    $parent = Split-Path -Parent $dest
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    Copy-Item $Path $dest -Force
}

function New-CompositedFrame {
    param([System.Drawing.Bitmap] $Plate, [System.Drawing.Bitmap] $Emissive, [int] $FrameIndex)
    $out = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt 16; $y++) {
        for ($x = 0; $x -lt 16; $x++) {
            $under = $Plate.GetPixel($x, $y)
            $over = $Emissive.GetPixel($x, ($FrameIndex * 16) + $y)
            if ($over.A -eq 0) {
                $out.SetPixel($x, $y, $under)
                continue
            }
            $sa = $over.A / 255.0
            $ba = $under.A / 255.0
            $r = [int][math]::Round(($over.R * $sa) + ($under.R * $ba * (1.0 - $sa)))
            $g = [int][math]::Round(($over.G * $sa) + ($under.G * $ba * (1.0 - $sa)))
            $b = [int][math]::Round(($over.B * $sa) + ($under.B * $ba * (1.0 - $sa)))
            $a = [int][math]::Round(255.0 * ($sa + ($ba * (1.0 - $sa))))
            $out.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $r, $g, $b))
        }
    }
    return $out
}

function Get-OpaqueCount {
    param([System.Drawing.Bitmap] $Bitmap, [int] $Y0, [int] $Y1)
    $count = 0
    for ($y = $Y0; $y -lt $Y1; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            if ($Bitmap.GetPixel($x, $y).A -gt 0) { $count++ }
        }
    }
    return $count
}

function Save-Png {
    param([System.Drawing.Bitmap] $Bitmap, [string] $Path, [string] $Relative)
    $temp = Join-Path $env:TEMP ('smf-' + [System.IO.Path]::GetFileName($Path))
    $Bitmap.Save($temp, [System.Drawing.Imaging.ImageFormat]::Png)
    Backup-File -Path $Path -Relative $Relative
    if ($WhatIf) {
        Remove-Item $temp -Force
        Write-Host "   [whatif] would write $Relative"
        return
    }
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    Move-Item $temp $Path -Force
}

Write-Host "Porting the GregTech fusion reactor face"
if ($WhatIf) { Write-Host "   (dry run: nothing will be written)" }

foreach ($id in $wanted) {
    $spec = $Table[$id]
    $frontPath = Join-Path $GtRoot $spec.GtFront
    $emissivePath = Join-Path $GtRoot $spec.GtEmissive
    Assert-File -Path $frontPath -Md5 $spec.Md5Front -Size $spec.SizeFront -What "GT overlay_front for $id"
    Assert-File -Path $emissivePath -Md5 $spec.Md5Emissive -Size $spec.SizeEmissive -What "GT overlay_front_emissive for $id"

    $bmpPlate = [System.Drawing.Bitmap]::FromFile($frontPath)
    $bmpEmissive = [System.Drawing.Bitmap]::FromFile($emissivePath)
    try {
        if ($bmpPlate.Width -ne 16 -or $bmpPlate.Height -ne 16) { throw "GT plate is $($bmpPlate.Width)x$($bmpPlate.Height), expected 16x16" }
        if ($bmpEmissive.Width -ne 16 -or $bmpEmissive.Height -ne ($spec.Frames * 16)) {
            throw "GT emissive is $($bmpEmissive.Width)x$($bmpEmissive.Height), expected 16x$($spec.Frames * 16)"
        }

        $plateOpaque = Get-OpaqueCount -Bitmap $bmpPlate -Y0 0 -Y1 16

        # Idle face: the plate with the first glow frame on it.
        $bmpIdle = New-CompositedFrame -Plate $bmpPlate -Emissive $bmpEmissive -FrameIndex 0
        $idleOpaque = Get-OpaqueCount -Bitmap $bmpIdle -Y0 0 -Y1 16
        if ($idleOpaque -lt $plateOpaque) {
            $errors.Add("${id}: the composed idle face lost pixels (plate $plateOpaque, output $idleOpaque)")
        }

        # Running face: every glow frame, stacked the way MI expects an animated sprite.
        $stripHeight = 16 * $spec.Frames
        $bmpStrip = New-Object System.Drawing.Bitmap(16, $stripHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $frameOpaque = New-Object 'int[]' $spec.Frames
        for ($frame = 0; $frame -lt $spec.Frames; $frame++) {
            $bmpFrame = New-CompositedFrame -Plate $bmpPlate -Emissive $bmpEmissive -FrameIndex $frame
            for ($y = 0; $y -lt 16; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    $bmpStrip.SetPixel($x, ($frame * 16) + $y, $bmpFrame.GetPixel($x, $y))
                }
            }
            $frameOpaque[$frame] = Get-OpaqueCount -Bitmap $bmpFrame -Y0 0 -Y1 16
            $bmpFrame.Dispose()
        }

        for ($frame = 0; $frame -lt $spec.Frames; $frame++) {
            if ($frameOpaque[$frame] -lt $plateOpaque) {
                $errors.Add("${id}: active frame $frame lost pixels (plate $plateOpaque, frame $($frameOpaque[$frame]))")
            }
        }

        $identicalFrames = 0
        for ($frame = 1; $frame -lt $spec.Frames; $frame++) {
            $same = $true
            for ($y = 0; $y -lt 16 -and $same; $y++) {
                for ($x = 0; $x -lt 16; $x++) {
                    if ($bmpStrip.GetPixel($x, $y).ToArgb() -ne $bmpStrip.GetPixel($x, ($frame * 16) + $y).ToArgb()) { $same = $false; break }
                }
            }
            if ($same) { $identicalFrames++ }
        }
        if ($identicalFrames -gt 0) {
            $errors.Add("${id}: $identicalFrames active frame(s) are identical to frame 0 -- the glow would not move")
        }

        $textureDir = Join-Path $PackRoot $spec.TextureDir
        Save-Png -Bitmap $bmpIdle -Path (Join-Path $textureDir 'overlay_front.png') -Relative "$($spec.Ns)/$($spec.TextureDir)/overlay_front.png"
        Save-Png -Bitmap $bmpStrip -Path (Join-Path $textureDir 'overlay_front_active.png') -Relative "$($spec.Ns)/$($spec.TextureDir)/overlay_front_active.png"
        $bmpIdle.Dispose()
        $bmpStrip.Dispose()

        # GT ships frametime 8 without interpolation; MI's own file says 2 with interpolation, which
        # would smear the cyan pulse into a blur.
        $mcmetaPath = Join-Path $textureDir 'overlay_front_active.png.mcmeta'
        $mcmeta = "{`n  `"animation`": {`n    `"frametime`": $($spec.FrameTime)`n  }`n}`n"
        Backup-File -Path $mcmetaPath -Relative "$($spec.Ns)/$($spec.TextureDir)/overlay_front_active.png.mcmeta"
        if ($WhatIf) {
            Write-Host "   [whatif] would write $($spec.Ns)/$($spec.TextureDir)/overlay_front_active.png.mcmeta"
        } else {
            [System.IO.File]::WriteAllText($mcmetaPath, $mcmeta, $Utf8)
        }
        Write-Host ("   {0}: plate {1} px, idle {2} px, four frames {3} px" -f $id, $plateOpaque, $idleOpaque, ($frameOpaque -join '/'))
    } finally {
        $bmpPlate.Dispose()
        $bmpEmissive.Dispose()
    }

    # Controller model: MI's own file, with the casing swapped. Everything else stays byte-identical.
    $modelSource = Join-Path $MiGenerated $spec.ModelPath
    Assert-File -Path $modelSource -Md5 $spec.ModelMd5 -Size 486 -What "MI model for $id"
    $modelText = [System.IO.File]::ReadAllText($modelSource, $Utf8Read)
    if (-not $modelText.Contains($spec.CasingFrom)) {
        throw "MI model for $id no longer contains $($spec.CasingFrom); the casing was renamed upstream"
    }
    $modelOut = $modelText.Replace($spec.CasingFrom, $spec.CasingTo)
    $modelPath = Join-Path $PackRoot $spec.ModelPath
    Backup-File -Path $modelPath -Relative "$($spec.Ns)/$($spec.ModelPath)"
    if ($WhatIf) {
        Write-Host "   [whatif] would write $($spec.Ns)/$($spec.ModelPath) with casing fusion_casing"
    } else {
        $parent = Split-Path -Parent $modelPath
        if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        [System.IO.File]::WriteAllText($modelPath, $modelOut, $Utf8)
    }
}

if (-not $WhatIf) {
    Write-Host ""
    Write-Host "Verifying"
    foreach ($id in $wanted) {
        $spec = $Table[$id]
        $textureDir = Join-Path $PackRoot $spec.TextureDir

        $idlePath = Join-Path $textureDir 'overlay_front.png'
        $activePath = Join-Path $textureDir 'overlay_front_active.png'
        $mcmetaPath = Join-Path $textureDir 'overlay_front_active.png.mcmeta'
        $modelPath = Join-Path $PackRoot $spec.ModelPath

        foreach ($needed in @($idlePath, $activePath, $mcmetaPath, $modelPath)) {
            if (-not (Test-Path $needed)) { $errors.Add("${id}: missing $($needed.Replace($PackRoot, '<pack>'))") }
        }
        if ($errors.Count -gt 0) { continue }

        $bmpCheckIdle = [System.Drawing.Bitmap]::FromFile($idlePath)
        $bmpCheckActive = [System.Drawing.Bitmap]::FromFile($activePath)
        try {
            if ($bmpCheckIdle.Width -ne 16 -or $bmpCheckIdle.Height -ne 16) {
                $errors.Add("${id}: idle face is $($bmpCheckIdle.Width)x$($bmpCheckIdle.Height), expected 16x16")
            }
            if ($bmpCheckActive.Width -ne 16 -or $bmpCheckActive.Height -ne (16 * $spec.Frames)) {
                $errors.Add("${id}: active strip is $($bmpCheckActive.Width)x$($bmpCheckActive.Height), expected 16x$(16 * $spec.Frames)")
            }
            $idleOpaque = Get-OpaqueCount -Bitmap $bmpCheckIdle -Y0 0 -Y1 16
            if ($idleOpaque -lt 144) {
                $errors.Add("${id}: idle face kept only $idleOpaque opaque pixels, the GT plate alone needs 144")
            }
            $cyan = 0
            for ($y = 0; $y -lt $bmpCheckIdle.Height; $y++) {
                for ($x = 0; $x -lt $bmpCheckIdle.Width; $x++) {
                    $px = $bmpCheckIdle.GetPixel($x, $y)
                    if ($px.A -gt 0 -and $px.R -lt 120 -and $px.G -gt 200 -and $px.B -gt 200) { $cyan++ }
                }
            }
            if ($cyan -eq 0) { $errors.Add("${id}: the glow frame is missing from the idle face (no cyan pixel survived)") }
        } finally {
            $bmpCheckIdle.Dispose()
            $bmpCheckActive.Dispose()
        }

        $mcmetaText = [System.IO.File]::ReadAllText($mcmetaPath, $Utf8Read)
        if ($mcmetaText -notmatch "`"frametime`"\s*:\s*$($spec.FrameTime)") {
            $errors.Add("${id}: the animation mcmeta does not say frametime $($spec.FrameTime)")
        }
        if ($mcmetaText -match 'interpolate') {
            $errors.Add("${id}: the animation mcmeta still interpolates, GT's pulse does not")
        }

        $modelText = [System.IO.File]::ReadAllText($modelPath, $Utf8Read)
        if (-not $modelText.Contains('"casing": "fusion_casing"')) {
            $errors.Add("${id}: the model does not point at the fusion_casing casing")
        }
        if ($modelText -match 'athena') { $errors.Add("${id}: the model still goes through athena") }
        if ($modelText -notmatch 'modern_industrialization:machine') {
            $errors.Add("${id}: the model lost MI's machine loader")
        }
        foreach ($slot in @('front', 'front_active')) {
            if ($modelText -notmatch "`"$slot`"\s*:") { $errors.Add("${id}: the model is missing its '$slot' slot") }
        }
    }
}

Write-Host ""
if ($errors.Count -gt 0) {
    foreach ($message in $errors) { Write-Host "  ERROR $message" -ForegroundColor Red }
    Write-Host "FUSION REACTOR FAILED"
    exit 1
}
Write-Host "FUSION REACTOR DONE: $(@($wanted).Count) controller(s) now wear the GregTech face"
exit 0
