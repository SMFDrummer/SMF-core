param(
  [string]$Name,
  [switch]$All,
  [switch]$WhatIf
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$src  = Join-Path $repo '.refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization\textures\item'
$dst  = Join-Path $repo 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item'
$bak  = Join-Path $env:TEMP 'breathing-before'

$FrameCount = 12
$Frametime  = 4
$ChromaMin  = 8      # census proved every non-neutral tone has chroma >= 43, so this is unambiguous
$OpaqueMin  = 16

# quantum_sword only: the blade runs along the anti-diagonal, so t = x - y measures
# position along the sword and u = x + y measures position across it. Straightening
# the sprite that way gives a clean width profile:
#
#   t = 15 .. -4   width 1-4    blade (purple zigzag + its dark grey shading)
#   t = -5 .. -7   width 7-8    crossguard -- bulges to twice the blade's width
#   t = -8 .. -15  width 1-4    grip and pommel -- every cell neutral, zero purple
#
# The material seam falls exactly where the purple stops, so "blade" == "t >= this".
$BladeMinT = -4

# Owned by this script only. Do NOT fold these into any other tool's mapping table --
# a shared table will regenerate items another tool owns and overwrite hand edits.
#
# Mode 'colour' : only the chromatic (saturated) cells breathe. Used where the coloured
#                 core sits inside a neutral shell that must stay put.
# Mode 'all'    : every opaque cell breathes.
# Mode 'blade'  : quantum_sword. Purple cells plus the greys that share the blade with
#                 them breathe; the crossguard, grip and pommel stay frozen.
#                 Strength is halved relative to the armour/fuel-rod pass -- the whole
#                 sprite lights up at once here, so the same amount reads far brighter.
$Table = [ordered]@{
  'quantum_sword'              = [pscustomobject]@{ Mode = 'blade';  Strength = 0.175 }
  'quantum_helmet'             = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'quantum_chestplate'         = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'quantum_leggings'           = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'quantum_boots'              = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_mox_fuel_rod'            = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_mox_fuel_rod_double'     = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_mox_fuel_rod_quad'       = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_mox_fuel_rod_depleted'   = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_uranium_fuel_rod'        = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_uranium_fuel_rod_double' = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_uranium_fuel_rod_quad'   = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'he_uranium_fuel_rod_depleted' = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_mox_fuel_rod'            = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_mox_fuel_rod_double'     = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_mox_fuel_rod_quad'       = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_mox_fuel_rod_depleted'   = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_uranium_fuel_rod'        = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_uranium_fuel_rod_double' = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_uranium_fuel_rod_quad'   = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'le_uranium_fuel_rod_depleted' = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'uranium_fuel_rod'           = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'uranium_fuel_rod_double'    = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'uranium_fuel_rod_quad'      = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'uranium_fuel_rod_depleted'  = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
  'cadmium_control_rod'        = [pscustomobject]@{ Mode = 'colour'; Strength = 0.225 }
}

if ($All) { $targets = @($Table.Keys) }
elseif ($Name) {
  if (-not $Table.Contains($Name)) { throw "this script does not own '$Name'" }
  $targets = @($Name)
} else { throw 'pass -Name <texture> or -All' }

if (-not (Test-Path $bak)) { New-Item -ItemType Directory -Path $bak -Force | Out-Null }

function Get-Lum($r, $g, $b) { [int]($r * 0.299 + $g * 0.587 + $b * 0.114) }

$rows = @()

foreach ($n in $targets) {
  $spec = $Table[$n]
  $srcPath = Join-Path $src "$n.png"
  $dstPath = Join-Path $dst "$n.png"

  $bmp = New-Object System.Drawing.Bitmap($srcPath)
  $w = $bmp.Width; $h = $bmp.Height

  # --- pick the cells that breathe -------------------------------------------
  $anim = @{}
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      if ($c.A -le $OpaqueMin) { continue }
      if ($spec.Mode -eq 'all') { $anim["$x,$y"] = $true; continue }
      if ($spec.Mode -eq 'blade') {
        # keep the blade (purple plus the dark grey shading woven through it);
        # drop the crossguard, grip and pommel, which all sit at t <= -5
        if (($x - $y) -ge $BladeMinT) { $anim["$x,$y"] = $true }
        continue
      }
      $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
      $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
      if (($mx - $mn) -ge $ChromaMin) { $anim["$x,$y"] = $true }
    }
  }
  if ($anim.Count -eq 0) { throw "$n : no animated cells found" }

  # --- rest vs peak statistics of the animated cells --------------------------
  $restLum = @(); $peakLum = @(); $restTones = @{}
  foreach ($k in $anim.Keys) {
    $p = $k -split ','
    $c = $bmp.GetPixel([int]$p[0], [int]$p[1])
    $restTones['{0},{1},{2}' -f $c.R, $c.G, $c.B] = $true
    $restLum += (Get-Lum $c.R $c.G $c.B)
    $pr = [int][math]::Round($c.R + (255 - $c.R) * $spec.Strength)
    $pg = [int][math]::Round($c.G + (255 - $c.G) * $spec.Strength)
    $pb = [int][math]::Round($c.B + (255 - $c.B) * $spec.Strength)
    $peakLum += (Get-Lum $pr $pg $pb)
  }
  $rmin = ($restLum | Measure-Object -Minimum).Minimum
  $rmax = ($restLum | Measure-Object -Maximum).Maximum
  $pmin = ($peakLum | Measure-Object -Minimum).Minimum
  $pmax = ($peakLum | Measure-Object -Maximum).Maximum

  # --- render the sheet -------------------------------------------------------
  $sheet = New-Object System.Drawing.Bitmap($w, ($h * $FrameCount), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  for ($f = 0; $f -lt $FrameCount; $f++) {
    $s = (1.0 - [math]::Cos(2.0 * [math]::PI * $f / $FrameCount)) / 2.0
    for ($y = 0; $y -lt $h; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        $c = $bmp.GetPixel($x, $y)
        if (-not $anim.ContainsKey("$x,$y")) {
          # untouched: copy the raw ARGB so colour stored inside transparent pixels survives
          $sheet.SetPixel($x, ($y + $h * $f), [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
          continue
        }
        $nr = [int][math]::Round($c.R + (255 - $c.R) * $s * $spec.Strength)
        $ng = [int][math]::Round($c.G + (255 - $c.G) * $s * $spec.Strength)
        $nb = [int][math]::Round($c.B + (255 - $c.B) * $s * $spec.Strength)
        $sheet.SetPixel($x, ($y + $h * $f), [System.Drawing.Color]::FromArgb($c.A, $nr, $ng, $nb))
      }
    }
  }

  if ($WhatIf) {
    Write-Host ("  [WhatIf] {0,-30} anim={1,-4} tones={2,-3} rest {3}-{4} -> peak {5}-{6}" -f $n, $anim.Count, $restTones.Count, $rmin, $rmax, $pmin, $pmax)
  } else {
    # keep the pristine pre-animation copy: only write it if it is not there yet, so
    # re-running at a different strength never clobbers the rollback to the original
    $bakPath = Join-Path $bak "$n.png"
    if ((Test-Path $dstPath) -and -not (Test-Path $bakPath)) { Copy-Item $dstPath $bakPath -Force }
    $tmp = "$dstPath.new"
    $sheet.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $sheet.Dispose()
    Move-Item -LiteralPath $tmp -Destination $dstPath -Force

    $json = '{"animation":{"frametime":' + $Frametime + '}}'
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText("$dstPath.mcmeta", $json, $enc)

    Write-Host ("  {0,-30} anim={1,-4} tones={2,-3} rest {3}-{4} -> peak {5}-{6}" -f $n, $anim.Count, $restTones.Count, $rmin, $rmax, $pmin, $pmax)
  }
  $bmp.Dispose()

  $rows += [pscustomobject]@{
    Name = $n; Cells = $anim.Count; Tones = $restTones.Count
    RestMin = $rmin; RestMax = $rmax; PeakMin = $pmin; PeakMax = $pmax
  }
}

Write-Host ''
Write-Host ("{0} file(s) {1}" -f $rows.Count, $(if ($WhatIf) { 'previewed' } else { 'written with ' + $FrameCount + ' frames, frametime ' + $Frametime }))
if (-not $WhatIf) {
  Write-Host "backups : $bak"
  Write-Host "cycle   : $($FrameCount * $Frametime) ticks = $([math]::Round($FrameCount * $Frametime / 20.0, 1))s"
}
