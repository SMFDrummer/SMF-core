Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$repo   = 'D:\IdeaProjects\SMF-core'
$target = "$repo\run\resourcepacks\GregTech-Refreshed-SMF\assets\modern_industrialization\textures\item\diesel_jetpack.png"
$src16  = "$repo\tools\_jetpack_gt16.png"
$mi16   = "$repo\.refer\Modern-Industrialization-1.21.x\src\main\resources\assets\modern_industrialization\textures\item\diesel_jetpack.png"

$FrameCount = 12

$bmp = New-Object System.Drawing.Bitmap($target)
Write-Host "target sheet: $($bmp.Width)x$($bmp.Height)  (expect 16x192)"
Write-Host ""

function Px($b, $x, $y) { $b.GetPixel($x, $y) }

# ---- 1. frame 0 must equal the GT source exactly ----
$src = New-Object System.Drawing.Bitmap($src16)
$diff = 0
for ($y = 0; $y -lt 16; $y++) {
  for ($x = 0; $x -lt 16; $x++) {
    $a = Px $bmp $x $y
    $b = Px $src $x $y
    if ($a.R -ne $b.R -or $a.G -ne $b.G -or $a.B -ne $b.B -or $a.A -ne $b.A) { $diff++ }
  }
}
Write-Host "[1] frame 0 vs GT source : differing pixels = $diff   $(if ($diff -eq 0) {'PASS'} else {'FAIL'})"
$src.Dispose()

# ---- 2. silhouette identical in every frame ----
$silDiff = 0
for ($f = 1; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $a = Px $bmp $x $y
      $b = Px $bmp $x ($f * 16 + $y)
      if (($a.A -le 16) -ne ($b.A -le 16)) { $silDiff++ }
    }
  }
}
Write-Host "[2] silhouette across frames : differing alpha = $silDiff   $(if ($silDiff -eq 0) {'PASS'} else {'FAIL'})"

# ---- 3. which cells change, and are they exactly the blues ----
$changed = @{}
for ($f = 1; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $a = Px $bmp $x $y
      $b = Px $bmp $x ($f * 16 + $y)
      if ($a.R -ne $b.R -or $a.G -ne $b.G -or $a.B -ne $b.B) { $changed["$x,$y"] = $true }
    }
  }
}
$expect = @{}
for ($y = 0; $y -lt 16; $y++) {
  for ($x = 0; $x -lt 16; $x++) {
    $c = Px $bmp $x $y
    if ($c.A -gt 16 -and ($c.B - $c.R) -ge 30) { $expect["$x,$y"] = $true }
  }
}
$extra   = @($changed.Keys | Where-Object { -not $expect.ContainsKey($_) })
$missing = @($expect.Keys | Where-Object { -not $changed.ContainsKey($_) })
Write-Host "[3] animated cells = $($changed.Count)  expected (blue) = $($expect.Count)"
Write-Host "    unexpected movers : $($extra.Count) $(if ($extra.Count) { '(' + ($extra -join ' ') + ')' })"
Write-Host "    never moved       : $($missing.Count) $(if ($missing.Count) { '(' + ($missing -join ' ') + ')' })"

# ---- 4. every casing cell frozen at frame 0 value ----
$casDiff = 0
for ($f = 1; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      if ($expect.ContainsKey("$x,$y")) { continue }
      $a = Px $bmp $x $y
      $b = Px $bmp $x ($f * 16 + $y)
      if ($a.R -ne $b.R -or $a.G -ne $b.G -or $a.B -ne $b.B -or $a.A -ne $b.A) { $casDiff++ }
    }
  }
}
Write-Host "[4] non-blue cells frozen : differing pixels = $casDiff   $(if ($casDiff -eq 0) {'PASS'} else {'FAIL'})"

# ---- 5. no colour outside the GT palette ----
$palette = @{}
for ($y = 0; $y -lt 16; $y++) {
  for ($x = 0; $x -lt 16; $x++) {
    $c = Px $bmp $x $y
    $palette['{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A] = $true
  }
}
$foreign = @{}
for ($f = 0; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $c = Px $bmp $x ($f * 16 + $y)
      $k = '{0},{1},{2},{3}' -f $c.R, $c.G, $c.B, $c.A
      if (-not $palette.ContainsKey($k)) { $foreign[$k] = $true }
    }
  }
}
Write-Host "[5] frames use only frame-0 colours : foreign = $($foreign.Count)   $(if ($foreign.Count -eq 0) {'PASS'} else {'(expected: blends) ' + ($foreign.Count)})"

# ---- 6. loop closes: last frame == frame 1 (raised cosine) ----
$loopDiff = 0
for ($y = 0; $y -lt 16; $y++) {
  for ($x = 0; $x -lt 16; $x++) {
    $a = Px $bmp $x (1 * 16 + $y)
    $b = Px $bmp $x (11 * 16 + $y)
    if ($a.R -ne $b.R -or $a.G -ne $b.G -or $a.B -ne $b.B) { $loopDiff++ }
  }
}
Write-Host "[6] loop closure frame1==frame11 : differing pixels = $loopDiff   $(if ($loopDiff -eq 0) {'PASS'} else {'FAIL'})"

# ---- 7. blue tone behaviour at the peak ----
Write-Host ""
Write-Host "[7] blue tone trace (bright (0,209,252) at (7,7); deep (0,167,252) at (6,7)):"
foreach ($pt in @(@(7,7), @(6,7), @(2,3), @(2,14))) {
  $x = $pt[0]; $y = $pt[1]
  $row = "    ($x,$y): "
  for ($f = 0; $f -lt $FrameCount; $f++) {
    $c = Px $bmp $x ($f * 16 + $y)
    $row += ('{0:X2}{1:X2}{2:X2} ' -f $c.R, $c.G, $c.B)
  }
  Write-Host $row
}

# ---- 8. report distinct animated tones ----
$tones = @{}
for ($f = 0; $f -lt $FrameCount; $f++) {
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $c = Px $bmp $x ($f * 16 + $y)
      if ($c.A -gt 16 -and ($c.B - $c.R) -ge 30) { $tones['{0},{1},{2}' -f $c.R, $c.G, $c.B] = $true }
    }
  }
}
Write-Host ""
Write-Host "[8] distinct blue tones across all frames: $($tones.Count)"
Write-Host "    $(($tones.Keys | Sort-Object) -join '  ')"

$bmp.Dispose()
