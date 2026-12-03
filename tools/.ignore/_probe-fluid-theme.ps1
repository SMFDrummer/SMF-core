# Probe: pull every GregTech material's tint colour (Material.getMaterialRGB(), i.e. the value
# FluidBuilder.determineColor() feeds into the fluid tint) straight out of the material sources,
# then compare it with the colour measured off the Refreshed bucket dump.
# Read-only; writes only to %TEMP%.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root = Split-Path -Parent $PSScriptRoot
$MatDir = Join-Path $Root '.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\data\materials'
$OutDir = Join-Path $env:TEMP 'fluid-theme-probe'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$Rows = @()
foreach ($f in @(Get-ChildItem -LiteralPath $MatDir -File -Filter '*.java')) {
    $text = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
    # every `new Material.Builder(GTCEu.id("name"))` ... up to `buildAndRegister()`
    $rx = [regex]'(?s)new Material\.Builder\(GTCEu\.id\("([a-z0-9_]+)"\)\)(.*?)\.buildAndRegister\(\)'
    foreach ($m in $rx.Matches($text)) {
        $id = $m.Groups[1].Value
        $body = $m.Groups[2].Value
        $rgb = ''
        $cm = [regex]::Match($body, '\.color\(0x([0-9A-Fa-f]{6,8})\)')
        if ($cm.Success) {
            $hex = $cm.Groups[1].Value
            if ($hex.Length -eq 8) { $hex = $hex.Substring(2) }   # ARGB -> RGB
            $rgb = $hex.ToUpperInvariant()
        }
        $kind = @()
        if ($body -match '\.gas\(') { $kind += 'gas' }
        if ($body -match '\.plasma\(') { $kind += 'plasma' }
        if ($body -match '\.molten\(') { $kind += 'molten' }
        if ($body -match '\.liquid\(') { $kind += 'liquid' }
        $Rows += [pscustomobject]@{ Id = $id; Rgb = $rgb; Kinds = ($kind -join '+'); File = $f.Name }
    }
}
Write-Output ("materials parsed = {0}" -f $Rows.Count)
Write-Output ("with an explicit .color() = {0}" -f @($Rows | Where-Object { $_.Rgb -ne '' }).Count)
$Rows | Sort-Object Id | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $OutDir 'gt-material-colors.csv')

# --- cross-check against the bucket dump
$buckets = @{}
foreach ($r in (Import-Csv (Join-Path $env:TEMP 'fluid-map-probe\gt-fluid-themes.csv'))) { $buckets[$r.Id] = $r }
$mat = @{}
foreach ($r in $Rows) { $mat[$r.Id] = $r }

Write-Output ''
Write-Output '=== GT bucket theme colour vs GT material colour (fluids present in both) ==='
$same = 0; $diff = 0; $rows = @()
foreach ($id in ($buckets.Keys | Sort-Object)) {
    if (-not $mat.ContainsKey($id)) { continue }
    if ($mat[$id].Rgb -eq '') { continue }
    if ($buckets[$id].Rgb -eq '') { continue }
    $mr = [Convert]::ToInt32($mat[$id].Rgb.Substring(0, 2), 16)
    $mg = [Convert]::ToInt32($mat[$id].Rgb.Substring(2, 2), 16)
    $mb = [Convert]::ToInt32($mat[$id].Rgb.Substring(4, 2), 16)
    $parts = $buckets[$id].Rgb -split ','
    $d = [Math]::Abs($mr - [int]$parts[0]) + [Math]::Abs($mg - [int]$parts[1]) + [Math]::Abs($mb - [int]$parts[2])
    if ($d -le 24) { $same++ } else { $diff++ }
    $rows += [pscustomobject]@{ Id = $id; Mat = $mat[$id].Rgb; Bucket = $buckets[$id].Rgb; Delta = $d }
}
Write-Output ("  close (<=24 total delta) = {0} ; far = {1}" -f $same, $diff)
Write-Output '  worst 20:'
$rows | Sort-Object Delta -Descending | Select-Object -First 20 | ForEach-Object {
    Write-Output ("      {0,-34} mat={1}  bucket={2}  d={3}" -f $_.Id, $_.Mat, $_.Bucket, $_.Delta)
}
$rows | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $OutDir 'theme-compare.csv')

# --- which GT fluids have a colour but no bucket, and vice versa
$matOnly = @($mat.Keys | Where-Object { -not $buckets.ContainsKey($_) -and $mat[$_].Rgb -ne '' })
$bucketOnly = @($buckets.Keys | Where-Object { -not $mat.ContainsKey($_) })
Write-Output ''
Write-Output ("GT materials with colour but no bucket = {0}" -f $matOnly.Count)
Write-Output ("GT buckets with no material           = {0}   ({1})" -f $bucketOnly.Count, (($bucketOnly | Sort-Object) -join ' '))

# --- the 9 buckets with no liquid band: what colour does the material give us?
Write-Output ''
Write-Output '=== buckets with no liquid cells -> material colour fallback ==='
foreach ($id in @('diesel', 'hydro_cracked_propane', 'hydro_cracked_propene', 'light_fuel', 'naphtha', 'steam_cracked_propane', 'steam_cracked_propene', 'sulfuric_light_fuel', 'sulfuric_naphtha')) {
    $v = if ($mat.ContainsKey($id) -and $mat[$id].Rgb -ne '') { $mat[$id].Rgb } else { 'MISSING' }
    Write-Output ("  {0,-28} material={1}" -f $id, $v)
}
Write-Output ''
Write-Output ("DONE -> {0}" -f $OutDir)
