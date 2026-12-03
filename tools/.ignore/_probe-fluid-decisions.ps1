# Probe: build the full MI<->GT fluid decision table.
# Read-only. Emits %TEMP%\fluid-final\fluid-decisions.csv
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $env:TEMP 'fluid-final'
New-Item -ItemType Directory -Force $OutDir | Out-Null
$MiFluids = Join-Path $RepoRoot '.refer/Modern-Industrialization-1.21.x/src/main/java/aztech/modern_industrialization/MIFluids.java'
$MiJar = (Get-ChildItem 'D:\.env\.gradle\caches\modules-2\files-2.1\aztech\Modern-Industrialization' -Recurse -File -Filter 'Modern-Industrialization-*.jar' |
    Where-Object { $_.Name -notmatch 'sources' } | Sort-Object Length -Descending)[0].FullName
$GtTable = Import-Csv (Join-Path $OutDir 'gt-fluids.csv')
$GtById = @{}
foreach ($r in $GtTable) { $GtById[$r.Id] = $r }

# ---- MI fluid definitions ----
$text = [System.IO.File]::ReadAllText($MiFluids, [System.Text.Encoding]::UTF8)
$rx = [regex]::new('fluid\("([^"]+)",\s*"([^"]+)",\s*0x([0-9a-fA-F]{8})\s*([^;]*)\)\s*;')
$mi = @()
foreach ($m in $rx.Matches($text)) {
    $id = $m.Groups[2].Value
    $argb = $m.Groups[3].Value
    $rest = $m.Groups[4].Value
    $fam = 'WATER'
    if ($rest -match 'FluidTexture\.\w+') { $fam = ($Matches[0] -replace 'FluidTexture\.', '').ToUpper() }
    elseif ($rest -match 'STEAM_LIKE') { $fam = 'STEAM' }
    elseif ($rest -match 'PLASMA_LIKE') { $fam = 'PLASMA' }
    elseif ($rest -match 'LAVA_LIKE') { $fam = 'LAVA' }
    $gas = $false
    if ($rest -match ',\s*true\s*$') { $gas = $true }
    $opName = 'DEFAULT'
    if ($rest -match 'LOW_OPACITY') { $opName = 'LOW_180' }
    elseif ($rest -match 'NEAR_OPACITY') { $opName = 'NEAR_240' }
    elseif ($rest -match 'MEDIUM_OPACITY') { $opName = 'MEDIUM_230' }
    elseif ($rest -match 'FULL_OPACITY') { $opName = 'FULL_255' }
    $mi += [pscustomobject]@{
        Id = $id; Fam = $fam; Gas = $gas; OpName = $opName
        R = [Convert]::ToInt32($argb.Substring(2, 2), 16)
        G = [Convert]::ToInt32($argb.Substring(4, 2), 16)
        B = [Convert]::ToInt32($argb.Substring(6, 2), 16)
    }
}
Write-Output ("MI fluids = {0}" -f $mi.Count)

# ---- MI still stats: alpha per fluid + frames ----
$still = @{}
$zip = [System.IO.Compression.ZipFile]::OpenRead($MiJar)
foreach ($e in $zip.Entries) {
    if ($e.FullName -match '^assets/modern_industrialization/textures/fluid/([a-z0-9_]+)_still\.png$') {
        $id = $Matches[1]
        $ms = New-Object System.IO.MemoryStream
        $s = $e.Open(); $s.CopyTo($ms); $s.Close()
        $tmp = Join-Path $env:TEMP ("_mi_still_$id.png")
        [System.IO.File]::WriteAllBytes($tmp, $ms.ToArray())
        $ms.Dispose()
        $b = New-Object System.Drawing.Bitmap($tmp)
        $hist = @{}
        for ($y = 0; $y -lt $b.Height; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $a = $b.GetPixel($x, $y).A
                $k = [string]$a
                if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
            }
        }
        $still[$id] = [pscustomobject]@{ Frames = [int]($b.Height / 16); AlphaHist = $hist; Bytes = [int]$e.Length }
        $b.Dispose()
        Remove-Item -LiteralPath $tmp -Force
    }
}
$zip.Dispose()
Write-Output ("MI stills = {0}" -f $still.Count)

# ---- alias table (MI id -> GT id) ----
$Alias = @{
    'crude_oil'                         = 'oil'
    'acetylene'                         = 'ethenone'
    'biodiesel'                         = 'bio_diesel'
    'boosted_diesel'                    = 'cetane_boosted_diesel'
    'heavy_water'                       = 'distilled_water'
    'heavy_water_steam'                 = 'steam'
    'high_pressure_heavy_water'         = 'distilled_water'
    'high_pressure_heavy_water_steam'   = 'steam'
    'high_pressure_steam'               = 'steam'
    'high_pressure_water'               = 'distilled_water'
    'molten_redstone'                   = 'redstone'
    'nylon'                             = 'polycaprolactam'
    'plant_oil'                         = 'seed_oil'
    'cryofluid'                         = 'pcb_coolant'
    'diethyl_ether'                     = 'ethyl_tertbutyl_ether'
    'styrene_butadiene'                 = 'raw_styrene_butadiene_rubber'
    'sugar_solution'                    = 'sugar'
    'synthetic_oil'                     = 'oil'
    'synthetic_rubber'                  = 'styrene_butadiene_rubber'
    'sulfuric_crude_oil'                = 'sulfuric_naphtha'
    'raw_synthetic_oil'                 = 'oil'
    'shale_oil'                         = 'oil'
    'raw_biodiesel'                     = 'bio_diesel'
    'chromium_hydrochloric_solution'    = 'hydrochloric_acid'
    'manganese_sulfuric_solution'       = 'sulfuric_acid'
    'platinum_sulfuric_solution'        = 'sulfuric_acid'
    'purified_platinum_sulfuric_solution' = 'sulfuric_acid'
    'acrylic_acid'                      = 'acetic_acid'
    'acrylic_glue'                      = 'glue'
    'styrene_butadiene_rubber'          = 'styrene_butadiene_rubber'
    'steam_cracked_heavy_fuel'          = 'severely_steam_cracked_heavy_fuel'
    'steam_cracked_light_fuel'          = 'severely_steam_cracked_light_fuel'
    'steam_cracked_naphtha'             = 'severely_steam_cracked_naphtha'
    'uu_matter'                         = 'uu_matter'
    'helium_plasma'                     = 'helium_plasma'
}

$rows = @()
foreach ($f in $mi) {
    $gtId = $f.Id
    $how = 'exact'
    if (-not $GtById.ContainsKey($gtId)) {
        if ($Alias.ContainsKey($f.Id)) { $gtId = $Alias[$f.Id]; $how = 'alias' } else { $gtId = $null; $how = 'none' }
    }
    $g = if ($gtId -and $GtById.ContainsKey($gtId)) { $GtById[$gtId] } else { $null }
    $st = $still[$f.Id]
    $alphaVals = ($st.AlphaHist.Keys | Sort-Object { [int]$_ }) -join '/'
    $rows += [pscustomobject]@{
        MiId        = $f.Id
        Fam         = $f.Fam
        Gas         = $f.Gas
        OpName      = $f.OpName
        MiRgb       = "$($f.R),$($f.G),$($f.B)"
        MiFrames    = $st.Frames
        MiAlpha     = $alphaVals
        Match       = $how
        GtId        = $gtId
        GtColor     = ($(if ($g) { $g.Color } else { '' }))
        GtKinds     = ($(if ($g) { $g.Kinds } else { '' }))
        GtStillSrc  = ($(if ($g) { $g.StillSource } else { '' }))
        GtStillFrm  = ($(if ($g) { $g.StillFrames } else { 0 }))
        GtBucket    = ($(if ($g) { $g.BucketKind } else { '' }))
        GtBucketRgb = ($(if ($g) { $g.BucketBright } else { '' }))
    }
}
$rows | Sort-Object MiId | Export-Csv (Join-Path $OutDir 'fluid-decisions.csv') -NoTypeInformation -Encoding UTF8

Write-Output ''
Write-Output '== match summary =='
$rows | Group-Object Match | ForEach-Object { "  {0,-8} : {1}" -f $_.Name, $_.Count }
Write-Output ''
Write-Output '== still source summary =='
$rows | Group-Object GtStillSrc | Sort-Object Count -Descending | ForEach-Object { "  {0,-16} : {1}" -f $_.Name, $_.Count }
Write-Output ''
Write-Output '== frame compatibility (MI frames vs GT still frames) =='
$rows | Group-Object { "MI$($_.MiFrames) -> GT$($_.GtStillFrm)" } | Sort-Object Name | ForEach-Object { "  {0,-18} : {1}" -f $_.Name, $_.Count }
Write-Output ''
Write-Output '== MI alpha per family =='
$rows | Group-Object { "$($_.Fam)/$($_.OpName)" } | Sort-Object Name | ForEach-Object {
    $al = ($_.Group | ForEach-Object { $_.MiAlpha } | Sort-Object -Unique) -join ' '
    "  {0,-22} n={1,-3} alpha={2}" -f $_.Name, $_.Count, $al
}
Write-Output ''
Write-Output '== unresolved (no GT counterpart) =='
$rows | Where-Object { $_.Match -eq 'none' } | ForEach-Object { "  {0,-34} fam={1,-7} rgb={2}" -f $_.MiId, $_.Fam, $_.MiRgb }
