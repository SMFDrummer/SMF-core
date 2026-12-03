param(
  [switch]$WhatIf
)

# modern_industrialization:config_card  <-  gtceu:machine_memory_card
#
# "Completely transplant the GregTech texture" -- shape AND colour come from GT, no MI
# palette lookup. Then a looping chase animation runs over the four coloured bands that
# sit on the grey card body.
#
# Source: the only machine_memory_card.png in the Refreshed tree is the 128x128 root
# export. Verified to be a clean 8x nearest-neighbour upscale (0 / 256 blocks uneven),
# so sampling each block's top-left corner recovers the native 16x16 losslessly.
#
# The GregTech-Modern tree also ships a native 16x16 machine_memory_card.png, but its
# transparent pixels are (255,255,255,0) while Refreshed's are (0,0,0,0) and the visible
# art differs too -- the same two-different-artworks situation as mv_cadmium_battery.
# Refreshed wins, as everywhere else in this pack. Do not "optimise" this by swapping in
# the native file.
#
# Band detection is measured, not hard-coded: a cell counts as a band when it is
# chromatic (chroma >= 8) AND does not touch transparency. That second condition is what
# excludes the orange trim painted along the card's silhouette; the trim is chromatic but
# every one of its cells has a transparent 8-neighbour. The result is 4 bands of
# 1 / 3 / 3 / 3 cells, matching the description exactly.

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$gtR  = Join-Path $repo '.refer\GregTech_Refreshed_v0.7_Modern\assets\gtceu\machine_memory_card.png'
$gtN  = Join-Path $repo '.refer\GregTech-Modern-1.21\src\main\resources\assets\gtceu\textures\item\machine_memory_card.png'
$dst  = Join-Path $repo 'run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item\config_card.png'
$bak  = Join-Path $env:TEMP 'card-before'

$Scale      = 8
$FrameCount = 16
$Frametime  = 3          # 16 * 3 = 48 ticks = 2.4s, same cycle length as the breathing set
$ChromaMin  = 8
$OpaqueMin  = 16
$Strength   = 0.30       # lift toward white at a band's own peak. Kept in the same
                         # conservative range as the breathing set -- the whole sprite
                         # lighting up at once reads far brighter than one band at a time.
$BellHalf   = 2          # a band peaks at frame 4b+2 and is lit for peak-1 .. peak+1
                         # (with BellHalf 2 the cosine reaches exactly 0 at +/-2, so the
                         #  bell covers 3 frames; peaks 4 apart leave a dark frame between
                         #  passes, which reads as a light travelling band to band)

# --- load and downsample -----------------------------------------------------
$big = New-Object System.Drawing.Bitmap($gtR)
$W = [int]($big.Width / $Scale); $H = [int]($big.Height / $Scale)
$g = New-Object 'System.Drawing.Color[,]' $W, $H
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) { $g[$x, $y] = $big.GetPixel($x * $Scale, $y * $Scale) }
}
$big.Dispose()

# --- detect the coloured bands ----------------------------------------------
$bandCell = @{}
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $c = $g[$x, $y]
    if ($c.A -le $OpaqueMin) { continue }
    $mx = [math]::Max($c.R, [math]::Max($c.G, $c.B))
    $mn = [math]::Min($c.R, [math]::Min($c.G, $c.B))
    if (($mx - $mn) -lt $ChromaMin) { continue }
    $onEdge = $false
    for ($dy = -1; $dy -le 1 -and -not $onEdge; $dy++) {
      for ($dx = -1; $dx -le 1; $dx++) {
        $nx = $x + $dx; $ny = $y + $dy
        if ($nx -lt 0 -or $nx -ge $W -or $ny -lt 0 -or $ny -ge $H) { $onEdge = $true; break }
        if ($g[$nx, $ny].A -le $OpaqueMin) { $onEdge = $true; break }
      }
    }
    if ($onEdge) { continue }
    $bandCell["$x,$y"] = $true
  }
}
if ($bandCell.Count -eq 0) { throw 'no band cells detected' }

# --- group into 8-connected components --------------------------------------
$seen = @{}
$comps = @()
foreach ($k in $bandCell.Keys) {
  if ($seen.ContainsKey($k)) { continue }
  $stack = New-Object System.Collections.Stack
  $stack.Push($k)
  $comp = @()
  while ($stack.Count -gt 0) {
    $cur = $stack.Pop()
    if ($seen.ContainsKey($cur)) { continue }
    $seen[$cur] = $true; $comp += $cur
    $q = $cur -split ','
    $cx = [int]$q[0]; $cy = [int]$q[1]
    for ($dy = -1; $dy -le 1; $dy++) {
      for ($dx = -1; $dx -le 1; $dx++) {
        if ($dx -eq 0 -and $dy -eq 0) { continue }
        $nk = "$($cx + $dx),$($cy + $dy)"
        if ($bandCell.ContainsKey($nk) -and -not $seen.ContainsKey($nk)) { $stack.Push($nk) }
      }
    }
  }
  # every cell of a component lies on one anti-diagonal, so x+y identifies the band
  $q0 = $comp[0] -split ','
  $comps += [pscustomobject]@{ Diag = ([int]$q0[0] + [int]$q0[1]); Cells = $comp }
}
$comps = @($comps | Sort-Object Diag)

$peakFrame = @()
for ($b = 0; $b -lt $comps.Count; $b++) { $peakFrame += (4 * $b + 2) }
if ($peakFrame[$comps.Count - 1] -ge $FrameCount) { throw 'band count does not fit the frame budget' }

Write-Host 'source       : gtceu:machine_memory_card (128x128 root export -> 8x downsample)'
Write-Host ("bands        : {0}  sizes {1}" -f $comps.Count, (($comps | ForEach-Object { $_.Cells.Count }) -join ' / '))
foreach ($i in 0..($comps.Count - 1)) {
  $s = @($comps[$i].Cells | Sort-Object { [int]($_ -split ',')[1] }, { [int]($_ -split ',')[0] })
  $cols = @()
  foreach ($k in $s) {
    $q = $k -split ','
    $c = $g[[int]$q[0], [int]$q[1]]
    $cols += ('({0},{1},{2})' -f $c.R, $c.G, $c.B)
  }
  Write-Host ("  band {0}  diag={1,2}  peak frame {2,2}  {3}" -f $i, $comps[$i].Diag, $peakFrame[$i], ($s -join ' '))
  Write-Host ("           tones {0}" -f ($cols -join ' '))
}
Write-Host ("frames       : {0} x frametime {1} = {2} ticks = {3}s" -f $FrameCount, $Frametime, ($FrameCount * $Frametime), [math]::Round($FrameCount * $Frametime / 20.0, 1))
Write-Host ("lift         : toward white, {0} at each band's own peak" -f $Strength)
Write-Host ''

if ($WhatIf) {
  Write-Host '[WhatIf] no file written'
  foreach ($i in 0..($comps.Count - 1)) {
    Write-Host ("  band {0} peak colours:" -f $i)
    foreach ($k in $comps[$i].Cells) {
      $q = $k -split ','
      $c = $g[[int]$q[0], [int]$q[1]]
      $nr = [int][math]::Round($c.R + (255 - $c.R) * $Strength)
      $ng = [int][math]::Round($c.G + (255 - $c.G) * $Strength)
      $nb = [int][math]::Round($c.B + (255 - $c.B) * $Strength)
      Write-Host ("    ({0,2},{1,2})  ({2,3},{3,3},{4,3}) -> ({5,3},{6,3},{7,3})" -f [int]$q[0], [int]$q[1], $c.R, $c.G, $c.B, $nr, $ng, $nb)
    }
  }
  exit 0
}

# --- render ------------------------------------------------------------------
$sheet = New-Object System.Drawing.Bitmap($W, ($H * $FrameCount), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($f = 0; $f -lt $FrameCount; $f++) {
  # per-cell lift for this frame
  $lift = @{}
  for ($b = 0; $b -lt $comps.Count; $b++) {
    # circular distance: the cycle is periodic, so a band whose peak sits near frame 0
    # would otherwise lose the rise that falls on the last frames of the sheet
    $d = [math]::Abs($f - $peakFrame[$b])
    if ($d -gt $FrameCount / 2) { $d = $FrameCount - $d }
    $s = 0.0
    if ($d -le $BellHalf) { $s = (1.0 + [math]::Cos([math]::PI * $d / $BellHalf)) / 2.0 }
    if ($s -le 0) { continue }
    foreach ($k in $comps[$b].Cells) { $lift[$k] = $s }
  }
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $c = $g[$x, $y]
      $k = "$x,$y"
      if (-not $lift.ContainsKey($k)) {
        # untouched: copy the raw ARGB so colour stored inside transparent pixels survives
        $sheet.SetPixel($x, ($y + $H * $f), [System.Drawing.Color]::FromArgb($c.A, $c.R, $c.G, $c.B))
        continue
      }
      $s = $lift[$k] * $Strength
      $nr = [int][math]::Round($c.R + (255 - $c.R) * $s)
      $ng = [int][math]::Round($c.G + (255 - $c.G) * $s)
      $nb = [int][math]::Round($c.B + (255 - $c.B) * $s)
      $sheet.SetPixel($x, ($y + $H * $f), [System.Drawing.Color]::FromArgb($c.A, $nr, $ng, $nb))
    }
  }
}

if (-not (Test-Path $bak)) { New-Item -ItemType Directory -Path $bak -Force | Out-Null }
$bakPath = Join-Path $bak 'config_card.png'
if ((Test-Path $dst) -and -not (Test-Path $bakPath)) { Copy-Item $dst $bakPath -Force }

$tmp = "$dst.new"
$sheet.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
$sheet.Dispose()
Move-Item -LiteralPath $tmp -Destination $dst -Force

$json = '{"animation":{"frametime":' + $Frametime + '}}'
$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText("$dst.mcmeta", $json, $enc)

# report how Refreshed differs from the native file, for the record
$nat = New-Object System.Drawing.Bitmap($gtN)
$opaqueDiff = 0; $clearDiff = 0
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $a = $g[$x, $y]; $b2 = $nat.GetPixel($x, $y)
    if ($a.A -le $OpaqueMin) {
      if ($b2.A -gt $OpaqueMin) { $clearDiff++ }
      continue
    }
    if ($a.R -ne $b2.R -or $a.G -ne $b2.G -or $a.B -ne $b2.B) { $opaqueDiff++ }
  }
}
$nat.Dispose()

$fi = Get-Item $dst
Write-Host ("wrote {0}  ({1} bytes, {2}x{3})" -f (Split-Path $dst -Leaf), $fi.Length, $W, ($H * $FrameCount))
Write-Host ("mcmeta : {0}" -f $json)
Write-Host ("backup : {0}" -f $bakPath)
Write-Host ("note   : Refreshed vs GregTech-Modern native -- {0} visible cell(s) differ, {1} cell(s) differ in opacity" -f $opaqueDiff, $clearDiff)
