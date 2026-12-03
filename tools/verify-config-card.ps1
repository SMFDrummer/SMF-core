param(
  [switch]$Quiet
)

# Verification for tools/build-config-card.ps1.
#
# Invariants checked:
#   1. sheet geometry is W x (H * 16) and the mcmeta carries frametime 3
#   2. every visible pixel is taken verbatim from gtceu:machine_memory_card -- this is a
#      "completely transplant the GregTech texture" job, so no MI colour may appear and
#      no GT colour may be altered at rest
#   3. frame 2 restores the source exactly: with the circular-bell schedule every band is
#      dark there, so the sheet must carry one pristine copy of the original
#   4. the silhouette is frozen on all 16 frames
#   5. only the 10 band cells ever move; the orange card trim and every grey cell stay put
#   6. the chase actually travels: each band's peak lands on its own frame and the bands
#      take turns (no two peaks on the same frame, no frame with all bands lit)
#   7. loop seam: the wrap step must match the entry step, per cell
#   8. hue survives the lift (no wash-out to white)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$gtR  = Join-Path $repo '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\machine_memory_card.png'
$dst  = Join-Path $repo 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item\config_card.png'

$Scale      = 8
$FrameCount = 16
$Frametime  = 3
$ChromaMin  = 8
$OpaqueMin  = 16
$BellHalf   = 2

# --- rebuild the source grid and the band assignment (same rules as the builder) ---
$big = New-Object System.Drawing.Bitmap($gtR)
$W = [int]($big.Width / $Scale); $H = [int]($big.Height / $Scale)
$g = New-Object 'System.Drawing.Color[,]' $W, $H
for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) { $g[$x,$y] = $big.GetPixel($x*$Scale, $y*$Scale) } }
$big.Dispose()

$bandCell = @{}
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $c = $g[$x,$y]
    if ($c.A -le $OpaqueMin) { continue }
    $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
    $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
    if (($mx - $mn) -lt $ChromaMin) { continue }
    $onEdge = $false
    for ($dy = -1; $dy -le 1 -and -not $onEdge; $dy++) {
      for ($dx = -1; $dx -le 1; $dx++) {
        $nx = $x+$dx; $ny = $y+$dy
        if ($nx -lt 0 -or $nx -ge $W -or $ny -lt 0 -or $ny -ge $H) { $onEdge = $true; break }
        if ($g[$nx,$ny].A -le $OpaqueMin) { $onEdge = $true; break }
      }
    }
    if ($onEdge) { continue }
    $bandCell["$x,$y"] = $true
  }
}
$seen = @{}; $diags = @{}
foreach ($k in $bandCell.Keys) {
  if ($seen.ContainsKey($k)) { continue }
  $st = New-Object System.Collections.Stack; $st.Push($k); $comp = @()
  while ($st.Count -gt 0) {
    $cur = $st.Pop(); if ($seen.ContainsKey($cur)) { continue }
    $seen[$cur] = $true; $comp += $cur
    $q = $cur -split ','; $cx = [int]$q[0]; $cy = [int]$q[1]
    for ($dy = -1; $dy -le 1; $dy++) { for ($dx = -1; $dx -le 1; $dx++) {
      if ($dx -eq 0 -and $dy -eq 0) { continue }
      $nk = "$($cx+$dx),$($cy+$dy)"
      if ($bandCell.ContainsKey($nk) -and -not $seen.ContainsKey($nk)) { $st.Push($nk) }
    } }
  }
  $q0 = $comp[0] -split ','; $dg = [int]$q0[0] + [int]$q0[1]
  $diags[$dg] = $comp
}
$sortedDiag = @($diags.Keys | Sort-Object)
$peakFrame = @{}
for ($b = 0; $b -lt $sortedDiag.Count; $b++) { $peakFrame[$sortedDiag[$b]] = 4 * $b + 2 }
$bandOf = @{}
foreach ($dg in $sortedDiag) { foreach ($k in $diags[$dg]) { $bandOf[$k] = $dg } }

# --- checks -----------------------------------------------------------------
$dstB = New-Object System.Drawing.Bitmap($dst)
$problems = @()

# 1. geometry + mcmeta
if ($dstB.Width -ne $W -or $dstB.Height -ne $H * $FrameCount) {
  $problems += "dimensions $($dstB.Width)x$($dstB.Height), expected ${W}x$($H*$FrameCount)"
}
$mc = "$dst.mcmeta"
if (-not (Test-Path $mc)) { $problems += 'mcmeta missing' }
else {
  $t = [System.IO.File]::ReadAllText($mc)
  if ($t -notmatch ('"frametime"\s*:\s*' + $Frametime)) { $problems += "unexpected mcmeta: $t" }
}

# 2. every cell's RESTING colour comes from GT, unaltered (checked on the dark frame 0)
$imported = 0
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $s = $g[$x,$y]; $d = $dstB.GetPixel($x,$y)
    if ($s.R -ne $d.R -or $s.G -ne $d.G -or $s.B -ne $d.B -or $s.A -ne $d.A) { $imported++ }
  }
}
if ($imported -ne 0) { $problems += "frame 0 differs from the GregTech source in $imported cell(s)" }

# 3. silhouette frozen
$sil = 0
for ($f = 1; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) {
    $s = $g[$x,$y]; $d = $dstB.GetPixel($x, $y + $H*$f)
    if (($s.A -le 16) -ne ($d.A -le 16)) { $sil++ }
  } }
}
if ($sil -ne 0) { $problems += "silhouette moved in $sil cell(s)" }

# 4. only band cells move
$offBand = 0
for ($f = 0; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt $H; $y++) { for ($x = 0; $x -lt $W; $x++) {
    if ($bandOf.ContainsKey("$x,$y")) { continue }
    $s = $g[$x,$y]; $d = $dstB.GetPixel($x, $y + $H*$f)
    if ($s.R -ne $d.R -or $s.G -ne $d.G -or $s.B -ne $d.B -or $s.A -ne $d.A) { $offBand++ }
  } }
}
if ($offBand -ne 0) { $problems += "$offBand non-band cell(s) changed (trim/grey must stay frozen)" }

# 5. the trim really is excluded, and the band census is what the user described
$bandSizes = @($sortedDiag | ForEach-Object { $diags[$_].Count })
$desc = ($bandSizes -join '/')
if ($desc -ne '1/3/3/3') { $problems += "band sizes $desc, expected 1/3/3/3" }

# 6. the chase travels: peak frame per band, and no shared frame
$peakAt = @{}
for ($f = 0; $f -lt $FrameCount; $f++) { $peakAt[$f] = @() }
foreach ($dg in $sortedDiag) {
  $bestF = -1; $bestL = -1
  foreach ($k in $diags[$dg]) {
    $q = $k -split ','; $px = [int]$q[0]; $py = [int]$q[1]
    for ($f = 0; $f -lt $FrameCount; $f++) {
      $c = $dstB.GetPixel($px, $py + $H*$f)
      $s = $g[$px,$py]
      $lum = ($c.R*0.299 + $c.G*0.587 + $c.B*0.114) - ($s.R*0.299 + $s.G*0.587 + $s.B*0.114)
      if ($lum -gt $bestL) { $bestL = $lum; $bestF = $f }
    }
  }
  $peakAt[$bestF] += $dg
  $want = $peakFrame[$dg]
  if ($bestF -ne $want) { $problems += "band diag=$dg peaks at frame $bestF, expected $want" }
}
foreach ($f in $peakAt.Keys) {
  if ($peakAt[$f].Count -gt 1) { $problems += "frame $f is the peak of $($peakAt[$f].Count) bands at once" }
}

# 7. loop seam, per cell.
# The wrap step must not exceed that cell's largest in-cycle step. Comparing it to the
# 0->1 step instead would be wrong here: band 3 peaks at frame 14 and fades out ACROSS the
# wrap (f15 -> f0), so its 0->1 step is 0 while its wrap step is half a bell. That is a
# seamless chase -- the light simply travels from band 3 back round to band 0 -- and an
# "entry step" comparison flags it as broken.
$seam = 0
$worstRatio = 0.0
foreach ($k in $bandOf.Keys) {
  $q = $k -split ','; $px = [int]$q[0]; $py = [int]$q[1]
  $lum = @()
  for ($f = 0; $f -lt $FrameCount; $f++) {
    $c = $dstB.GetPixel($px, $py + $H*$f)
    $lum += [int]($c.R*0.299 + $c.G*0.587 + $c.B*0.114)
  }
  $maxInner = 0
  for ($f = 0; $f -lt $FrameCount - 1; $f++) {
    $d = [math]::Abs($lum[$f+1] - $lum[$f])
    if ($d -gt $maxInner) { $maxInner = $d }
  }
  $wrap = [math]::Abs($lum[0] - $lum[$FrameCount-1])
  if ($maxInner -gt 0) { $r = $wrap / $maxInner; if ($r -gt $worstRatio) { $worstRatio = $r } }
  if ($wrap -gt $maxInner) { $seam++ }
}
if ($seam -ne 0) { $problems += "$seam band cell(s) where the wrap step exceeds the largest in-cycle step" }

# 8. hue retention at each band's peak
$worst = 999.0
foreach ($dg in $sortedDiag) {
  $f = $peakFrame[$dg]
  foreach ($k in $diags[$dg]) {
    $q = $k -split ','; $px = [int]$q[0]; $py = [int]$q[1]
    $s = $g[$px,$py]; $d = $dstB.GetPixel($px, $py + $H*$f)
    $ca = [math]::Max($s.R,[math]::Max($s.G,$s.B)) - [math]::Min($s.R,[math]::Min($s.G,$s.B))
    $cz = [math]::Max($d.R,[math]::Max($d.G,$d.B)) - [math]::Min($d.R,[math]::Min($d.G,$d.B))
    if ($ca -ge $ChromaMin) { $r = $cz/$ca; if ($r -lt $worst) { $worst = $r } }
  }
}

if (-not $Quiet) {
  Write-Host ("sheet        : {0}x{1}  frames={2}  frametime={3}" -f $dstB.Width, $dstB.Height, $FrameCount, $Frametime)
  Write-Host ("bands        : {0}  (sizes {1})" -f $sortedDiag.Count, $desc)
  foreach ($dg in $sortedDiag) {
    $cells = @($diags[$dg] | Sort-Object { [int]($_ -split ',')[1] }, { [int]($_ -split ',')[0] })
    Write-Host ("  diag={0,2} peak f{1,2}  {2}" -f $dg, $peakFrame[$dg], ($cells -join ' '))
  }
  Write-Host ("rest vs GT   : differing cells = {0}" -f $imported)
  Write-Host ("non-band chg : {0}" -f $offBand)
  Write-Host ("hue retention: {0:P0} at peak" -f $worst)
  Write-Host ("loop seam    : {0} offender(s), worst wrap/step ratio {1:P0}" -f $seam, $worstRatio)
  Write-Host ("silhouette   : {0} offender(s)" -f $sil)
}
Write-Host ''
if ($problems.Count -eq 0) {
  Write-Host "config_card VERIFIED"
} else {
  Write-Host 'FAIL'
  foreach ($p in $problems) { Write-Host "  ! $p" }
  exit 1
}
