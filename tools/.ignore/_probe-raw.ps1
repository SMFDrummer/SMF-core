# One-shot probe: icon set / ore property / secondary colour for the raw-block materials.
$ErrorActionPreference = 'Stop'
$dir = Join-Path $PSScriptRoot '..\.refer\GregTech-Modern-1.21\src\main\java\com\gregtechceu\gtceu\common\data\materials'
$dir = (Resolve-Path $dir).Path
$files = Get-ChildItem $dir -Filter '*.java'
$names = 'antimony', 'iridium', 'lead', 'nickel', 'platinum', 'silver', 'tin', 'titanium', 'tungsten', 'uranium'

foreach ($n in $names) {
    $hit = $null
    foreach ($f in $files) {
        $txt = [System.IO.File]::ReadAllText($f.FullName)
        $m = [regex]::Match($txt, 'new Material\.Builder\(GTCEu\.id\("' + $n + '"\)\)(?<body>[\s\S]*?)\.buildAndRegister\(\)')
        if ($m.Success) { $hit = [pscustomobject]@{ File = $f.Name; Body = ($m.Groups['body'].Value -replace '\s+', ' ') }; break }
    }
    if ($null -eq $hit) { '   {0,-9} NOT FOUND' -f $n; continue }

    $icon = [regex]::Match($hit.Body, '\.iconSet\(MaterialIconSet\.([A-Z0-9_]+)\)')
    $iconName = if ($icon.Success) { $icon.Groups[1].Value } else { 'dull(default)' }
    $ore = if ($hit.Body -match '\.ore\(|OreProperty|PropertyKey\.ORE') { 'yes' } else { 'no' }
    $sec = [regex]::Match($hit.Body, '\.secondaryColor\(0x([0-9a-fA-F]+)\)')
    $secText = if ($sec.Success) { '#' + $sec.Groups[1].Value } else { '-' }
    '   {0,-9} {1,-26} icon {2,-16} ore {3,3}  secondary {4}' -f $n, $hit.File, $iconName, $ore, $secText
}
