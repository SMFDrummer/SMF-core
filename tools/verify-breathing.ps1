param(
  [string[]]$Name,
  [switch]$Quiet
)

# Verification for tools/build-breathing.ps1. Re-checks every invariant that has
# actually broken during this feature's development:
#   - the sheet geometry and the mcmeta
#   - frame 0 being byte-identical to the pre-animation original
#   - the silhouette and all non-animated cells being frozen on every frame
#   - the loop seam (see note 5 below -- "last frame == frame 0" is the WRONG test)
#   - the animated cells really moving, peaking at the mid frame, and keeping hue
#   - quantum_sword specifically: the crossguard, grip and pommel must not move

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$orig = Join-Path $env:TEMP 'breathing-before'
$dst  = Join-Path $repo 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item'

$FrameCount = 12
$Frametime  = 4
$ChromaMin  = 8
$OpaqueMin  = 16
$BladeMinT  = -4

$Table = [ordered]@{
  'quantum_sword'              = [pscustomobject]@{ Mode = 'blade' }
  'quantum_helmet'             = [pscustomobject]@{ Mode = 'colour' }
  'quantum_chestplate'         = [pscustomobject]@{ Mode = 'colour' }
  'quantum_leggings'           = [pscustomobject]@{ Mode = 'colour' }
  'quantum_boots'              = [pscustomobject]@{ Mode = 'colour' }
  'he_mox_fuel_rod'            = [pscustomobject]@{ Mode = 'colour' }
  'he_mox_fuel_rod_double'     = [pscustomobject]@{ Mode = 'colour' }
  'he_mox_fuel_rod_quad'       = [pscustomobject]@{ Mode = 'colour' }
  'he_mox_fuel_rod_depleted'   = [pscustomobject]@{ Mode = 'colour' }
  'he_uranium_fuel_rod'        = [pscustomobject]@{ Mode = 'colour' }
  'he_uranium_fuel_rod_double' = [pscustomobject]@{ Mode = 'colour' }
  'he_uranium_fuel_rod_quad'   = [pscustomobject]@{ Mode = 'colour' }
  'he_uranium_fuel_rod_depleted' = [pscustomobject]@{ Mode = 'colour' }
  'le_mox_fuel_rod'            = [pscustomobject]@{ Mode = 'colour' }
  'le_mox_fuel_rod_double'     = [pscustomobject]@{ Mode = 'colour' }
  'le_mox_fuel_rod_quad'       = [pscustomobject]@{ Mode = 'colour' }
  'le_mox_fuel_rod_depleted'   = [pscustomobject]@{ Mode = 'colour' }
  'le_uranium_fuel_rod'        = [pscustomobject]@{ Mode = 'colour' }
  'le_uranium_fuel_rod_double' = [pscustomobject]@{ Mode = 'colour' }
  'le_uranium_fuel_rod_quad'   = [pscustomobject]@{ Mode = 'colour' }
  'le_uranium_fuel_rod_depleted' = [pscustomobject]@{ Mode = 'colour' }
  'uranium_fuel_rod'           = [pscustomobject]@{ Mode = 'colour' }
  'uranium_fuel_rod_double'    = [pscustomobject]@{ Mode = 'colour' }
  'uranium_fuel_rod_quad'      = [pscustomobject]@{ Mode = 'colour' }
  'uranium_fuel_rod_depleted'  = [pscustomobject]@{ Mode = 'colour' }
  'cadmium_control_rod'        = [pscustomobject]@{ Mode = 'colour' }
}

if ($Name) {
  foreach ($n in $Name) { if (-not $Table.Contains($n)) { throw "unknown texture '$n'" } }
}
$targets = if ($Name) { $Name } else { @($Table.Keys) }

if (-not (Test-Path $orig)) { throw "pre-animation originals missing: $orig" }

function Get-Lum($r, $g, $b) { [int]($r * 0.299 + $g * 0.587 + $b * 0.114) }

$failCount = 0
$rows = @()

foreach ($n in $targets) {
  $mode = $Table[$n].Mode
  $srcB = New-Object System.Drawing.Bitmap((Join-Path $orig "$n.png"))
  $dstB = New-Object System.Drawing.Bitmap((Join-Path $dst  "$n.png"))
  $w = $srcB.Width; $h = $srcB.Height
  $problems = @()

  # ---- 1. sheet geometry -----------------------------------------------------
  if ($dstB.Width -ne $w -or $dstB.Height -ne $h * $FrameCount) {
    $problems += "dimensions $($dstB.Width)x$($dstB.Height), expected ${w}x$($h*$FrameCount)"
  }

  # ---- build the animated-cell set -------------------------------------------
  $anim = @{}
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $srcB.GetPixel($x, $y)
      if ($c.A -le $OpaqueMin) { continue }
      if ($mode -eq 'all') { $anim["$x,$y"] = $true; continue }
      if ($mode -eq 'blade') { if (($x - $y) -ge $BladeMinT) { $anim["$x,$y"] = $true }; continue }
      $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
      $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
      if (($mx - $mn) -ge $ChromaMin) { $anim["$x,$y"] = $true }
    }
  }
  if ($anim.Count -eq 0) { $problems += 'no animated cells computed' }

  # ---- 2. frame 0 identical to the original ----------------------------------
  $f0 = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $s = $srcB.GetPixel($x, $y); $d = $dstB.GetPixel($x, $y)
      if ($s.R -ne $d.R -or $s.G -ne $d.G -or $s.B -ne $d.B -or $s.A -ne $d.A) { $f0++ }
    }
  }
  if ($f0 -ne 0) { $problems += "frame 0 differs from original in $f0 cell(s)" }

  # ---- 3 & 4. silhouette and frozen cells, across every frame ----------------
  $sil = 0; $frozen = 0
  for ($f = 1; $f -lt $FrameCount; $f++) {
    for ($y = 0; $y -lt $h; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        $s = $srcB.GetPixel($x, $y)
        $d = $dstB.GetPixel($x, ($y + $h * $f))
        if (($s.A -le 16) -ne ($d.A -le 16)) { $sil++ }
        if (-not $anim.ContainsKey("$x,$y")) {
          if ($s.R -ne $d.R -or $s.G -ne $d.G -or $s.B -ne $d.B -or $s.A -ne $d.A) { $frozen++ }
        }
      }
    }
  }
  if ($sil -ne 0)    { $problems += "silhouette moved in $sil cell(s)" }
  if ($frozen -ne 0) { $problems += "$frozen non-animated cell(s) changed (must stay frozen)" }

  # ---- 5. loop seam ----------------------------------------------------------
  # A cosine sampled at f/12 does NOT end equal to frame 0: s(11) = 0.0670, s(0) = 0.
  # That is CORRECT, because s is periodic and s(12) == s(0), so the wrap 11 -> 0
  # carries exactly the same delta as 0 -> 1. Demanding "frame 11 == frame 0" is the
  # wrong test and flags a seamless animation as broken. Test the deltas instead.
  $seam = @()
  foreach ($k in $anim.Keys) {
    $p = $k -split ','
    $px = [int]$p[0]; $py = [int]$p[1]
    $lum = @()
    for ($f = 0; $f -lt $FrameCount; $f++) {
      $c = $dstB.GetPixel($px, $py + $h * $f)
      $lum += (Get-Lum $c.R $c.G $c.B)
    }
    $entry = [math]::Abs($lum[1] - $lum[0])
    $wrap  = [math]::Abs($lum[0] - $lum[$FrameCount - 1])
    if ([math]::Abs($wrap - $entry) -gt 1) { $seam += "$k entry=$entry wrap=$wrap" }
  }
  if ($seam.Count -gt 0) {
    $problems += "loop seam: $($seam.Count) cell(s) where wrap step != entry step; e.g. $($seam[0])"
  }

  # ---- 6 & 7. movement at the peak frame, and hue retention ------------------
  $moved = 0; $worstHue = 999.0; $peakLift = 0; $liftSum = 0
  foreach ($k in $anim.Keys) {
    $p = $k -split ','
    $px = [int]$p[0]; $py = [int]$p[1]
    $a = $srcB.GetPixel($px, $py)
    $z = $dstB.GetPixel($px, $py + $h * 6)
    if ($a.R -ne $z.R -or $a.G -ne $z.G -or $a.B -ne $z.B) { $moved++ }
    $ca = [math]::Max($a.R, [math]::Max($a.G, $a.B)) - [math]::Min($a.R, [math]::Min($a.G, $a.B))
    $cz = [math]::Max($z.R, [math]::Max($z.G, $z.B)) - [math]::Min($z.R, [math]::Min($z.G, $z.B))
    if ($ca -ge $ChromaMin) {
      $r = $cz / $ca
      if ($r -lt $worstHue) { $worstHue = $r }
    }
    $d = (Get-Lum $z.R $z.G $z.B) - (Get-Lum $a.R $a.G $a.B)
    $liftSum += $d
    if ($d -gt $peakLift) { $peakLift = $d }
  }
  if ($moved -ne $anim.Count) { $problems += "only $moved / $($anim.Count) animated cells moved at the peak frame" }
  if ($worstHue -lt 0.30)     { $problems += "hue washed out: worst chroma retention $([math]::Round($worstHue*100))%" }

  # ---- 8. mcmeta -------------------------------------------------------------
  $mc = Join-Path $dst "$n.png.mcmeta"
  if (-not (Test-Path $mc)) { $problems += 'mcmeta missing' }
  else {
    $txt = [System.IO.File]::ReadAllText($mc)
    if ($txt -notmatch ('"frametime"\s*:\s*' + $Frametime)) { $problems += "unexpected mcmeta: $txt" }
  }

  # ---- 9. quantum_sword: hilt really frozen ----------------------------------
  if ($n -eq 'quantum_sword') {
    $hiltMoved = 0; $hiltCells = 0
    for ($y = 0; $y -lt $h; $y++) {
      for ($x = 0; $x -lt $w; $x++) {
        if (($x - $y) -ge $BladeMinT) { continue }        # blade, skip
        $s = $srcB.GetPixel($x, $y)
        if ($s.A -le $OpaqueMin) { continue }
        $hiltCells++
        for ($f = 1; $f -lt $FrameCount; $f++) {
          $d = $dstB.GetPixel($x, ($y + $h * $f))
          if ($s.R -ne $d.R -or $s.G -ne $d.G -or $s.B -ne $d.B) { $hiltMoved++; break }
        }
      }
    }
    if ($hiltMoved -ne 0) {
      $problems += "$hiltMoved of $hiltCells hilt cell(s) (crossguard/grip/pommel) moved"
    }
    if (-not $Quiet) { Write-Host ("      hilt : $hiltCells cells, all frozen  |  blade : $($anim.Count) cells") }
  }

  $tag = if ($problems.Count -eq 0) { 'PASS' } else { 'FAIL' }
  if ($problems.Count -gt 0) { $failCount++ }

  if (-not $Quiet) {
    Write-Host ("{0,-30} anim={1,-4} hueKeep={2,4:P0} peakLift={3,3} avgLift={4,3}  {5}" -f `
      $n, $anim.Count, $worstHue, $peakLift, [int]($liftSum / [math]::Max(1, $anim.Count)), $tag)
  } elseif ($problems.Count -gt 0) {
    Write-Host ("{0,-30} FAIL" -f $n)
  }
  foreach ($p in $problems) { Write-Host "      ! $p" }

  $rows += [pscustomobject]@{ Name = $n; Cells = $anim.Count; PeakLift = $peakLift; HueKeep = $worstHue }
  $srcB.Dispose(); $dstB.Dispose()
}

Write-Host ''
if ($failCount -eq 0) {
  Write-Host "ALL $($targets.Count) TEXTURE(S) VERIFIED"
} else {
  Write-Host "$failCount of $($targets.Count) FAILED"
  exit 1
}
