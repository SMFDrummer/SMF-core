<#
.SYNOPSIS
    Moves the one-off diagnostic scripts out of tools/ into tools/.ignore/.

.DESCRIPTION
    AGENT.md calls these throwaways: `_probe-*`, `_diag*`, `_read-*`, `_check-*`, `_analyze-*`,
    `_verify-*`. They are NOT deleted here. Each one still holds the numbers that were measured when
    it last ran -- pixel coordinates, tone counts, frame indices, palette members -- and those numbers
    are the only record of why a texture looks the way it does. Deleting them throws that away.

    Two waves so far: the eleven original probes plus the superseded `_cleanup-oneoffs.ps1` stub
    (2026-11-14 04:13), and the seventeen scripts that surveyed GregTech's 434 bucket renders
    against MI's 72 (2026-11-14 04:50, superseded by tools/port-buckets.ps1).

    Rules this script enforces on itself:

      * It owns exactly the list in $OneOffs. Nothing is found by wildcard, so a builder that happens
        to start with an underscore can never be swept up. This is the one script in tools/ that
        touches files it did not produce; it only ever MOVES them, never rewrites them, and never
        writes anywhere near the resource pack.
      * Before anything moves, every other *.ps1 in tools/ is read and searched for the file name. A
        hit means a live script still depends on it -- that file is skipped and the dependent named.
      * Each one-off is also inspected for how it finds its inputs. A script that joins `$PSScriptRoot`
        would silently resolve against tools\ instead of the repo root once moved, so those are tagged
        BROKEN with the one-line fix; absolute paths and bare relative paths survive the move untouched.
      * Every file is copied to %TEMP%\quarantine-oneoffs-before\tools\ first -- "tools" as its own
        directory level, so the backup path carries the source root -- then SHA256-compared twice,
        and only then removed from tools/.
      * Dry run is the default. -Apply is what writes.
      * tools/.ignore/README.md is written once and never rewritten, so notes added later survive.

    Never moved: the vanilla tiles under tools/_vanilla, the palette caches the circuit builders seed
    themselves from, the reference frames build-not-gate.ps1 throws over, and the source caches.
    See $KeepInPlace.

.PARAMETER Apply
    Actually quarantine the files. Without it the script only reports the plan.

.PARAMETER List
    Print the two lists and exit.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/quarantine-oneoffs.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/quarantine-oneoffs.ps1 -Apply
#>
[CmdletBinding()]
param(
    [switch] $Apply,
    [switch] $List
)

$ErrorActionPreference = 'Stop'

# Locate tools/ without relying on the working directory, and do it BEFORE StrictMode so that reading the
# automatic variables can never be the thing that throws. $MyInvocation.MyCommand.Path is the script file
# for -File runs and for dot-sourcing alike; $PSScriptRoot alone covers -File on PS 3+.
$SelfPath = $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($SelfPath)) {
    $scriptRoot = $PSScriptRoot
    if (-not [string]::IsNullOrWhiteSpace($scriptRoot)) {
        $SelfPath = Join-Path $scriptRoot $MyInvocation.MyCommand.Name
    }
}
if ([string]::IsNullOrWhiteSpace($SelfPath)) {
    throw 'cannot locate this script file; run it with -File so tools/ can be resolved'
}
$SelfPath   = [System.IO.Path]::GetFullPath($SelfPath)
$ToolsDir   = [System.IO.Path]::GetDirectoryName($SelfPath)
$Quarantine = Join-Path $ToolsDir '.ignore'
$BackupDir  = Join-Path (Join-Path $env:TEMP 'quarantine-oneoffs-before') 'tools'
$Manifest   = Join-Path $Quarantine 'README.md'

Set-StrictMode -Version Latest

# The whole contract of this script. Add a name only after reading the file and deciding it holds no
# rule a builder still needs.
#
# Entries 1-11 are the probes the user pointed at on 2026-11-14. The twelfth is the superseded stub of
# THIS script, written while this one was being laid out; it carries a header saying so and nothing
# reads it. Listed here so the same -Apply run sweeps it up instead of leaving a dead file in tools/.
$OneOffs = @(
    '_probe-wall.ps1',
    '_probe-hull.ps1',
    '_probe-raw.ps1',
    '_diag.ps1',
    '_diag2.ps1',
    '_read-user-frame.ps1',
    '_read-or-gate.ps1',
    '_read-opamp.ps1',
    '_check-gt-match.ps1',
    '_analyze-qubit.ps1',
    '_verify-jetpack.ps1',
    '_cleanup-oneoffs.ps1',
    # 2026-11-14, the bucket survey. Seventeen throwaway scripts that measured GregTech's 434 bucket
    # renders against MI's 72: the two alpha masks, the fixed 118-cell body, the 28 liquid cells,
    # the per-mask white model, the rank-invariance test that killed the rank-mapping idea, and the
    # template MD5s now quoted in AGENT.md. port-buckets.ps1 carries every number they produced,
    # so they move here rather than get deleted -- they are the record of why the body was left alone.
    '_probe-bucket-ref.ps1',
    '_probe-buckets-2.ps1',
    '_probe-bucket-body.ps1',
    '_probe-bucket-census.ps1',
    '_probe-bucket-rank.ps1',
    '_probe-bucket-liquid.ps1',
    '_probe-bucket-alpha.ps1',
    '_probe-bucket-ascii.ps1',
    '_probe-bucket-bodyrank.ps1',
    '_probe-bucket-const.ps1',
    '_probe-bucket-decide.ps1',
    '_probe-bucket-layout.ps1',
    '_probe-bucket-mirror.ps1',
    '_probe-bucket-rankmatch.ps1',
    '_probe-bucket-same.ps1',
    '_probe-bucket-templates.ps1',
    '_probe-bucket-whitemodel.ps1',
    # 2026-11-14, the fluid survey. Eight scripts that worked out how GregTech builds a fluid still
    # (white model through the MaterialIconSet parent chain, times material colour, except for
    # customStill which turns tint off), which of MI's 72 fluids have a counterpart (44, of which 23
    # custom still and 21 tinted), and why frame counts have to stay MI's own. port-fluids.ps1 carries
    # every number they produced; they move rather than get deleted, same reason as the bucket set.
    '_probe-fluid-map.ps1',
    '_probe-fluid-tpl.ps1',
    '_probe-fluid-tpl-similarity.ps1',
    '_probe-fluid-theme.ps1',
    '_probe-fluid-table.ps1',
    '_probe-fluid-plan.ps1',
    '_probe-fluid-decisions.ps1',
    '_probe-fluid-final.ps1'
)

# Read by live builders, or the measured artifact itself. Display only -- printed by -List; nothing here
# is ever filtered against, because $OneOffs is the only list that drives movement.
$KeepInPlace = @(
    '_vanilla/                      source tiles for build-glass-ctm, build-plain-faces, build-trash-can,'
    '                               port-batteries, port-blades, port-ores'
    '_palette_*.png                 palette cache each build-*.ps1 seeds itself from'
    '_analog_circuit_palette.png    build-analog-circuit.ps1'
    '_ref_not_gate_frame0.png       build-not-gate.ps1 throws without it'
    '_ref_and_gate_frame0.png       build-gates.ps1 reference frame'
    '_ref_or_gate_frame0.png        build-gates.ps1 reference frame'
    '_src_qubit.png                 build-qubit-ripple.ps1 source cache'
    '_jetpack_gt16.png              the measured 128->16 downsample of gtceu:advanced_electric_jetpack'
)

# Deliberately not touched, and not in the user's list of eleven either: the javap dumps
# _mi_ShapeSelection.java, _mi_LargeTank.java and _mi_renderer.txt. No script reads them, they are not
# build inputs, and they back the field-offset claims in AGENT.md. Reported, never moved.

if ($List) {
    Write-Host 'one-offs to quarantine (tools/ -> tools/.ignore/):'
    foreach ($n in $OneOffs) { Write-Host "  $n" }
    Write-Host ''
    Write-Host 'stays in tools/:'
    foreach ($n in $KeepInPlace) { Write-Host "  $n" }
    exit 0
}

function Get-Sha256 {
    param([Parameter(Mandatory = $true)][string] $Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

# ---------------------------------------------------------------- reference scan

# Every other .ps1 in tools/, read once. A one-off is safe to move only when no live script names it.
# This file itself is skipped by full path: it lists all twelve names in $OneOffs, so scanning it would
# mark every entry INBOUND -- a silent, wrong "nothing to do" instead of the real plan.
$live = @{}
foreach ($f in (Get-ChildItem -LiteralPath $ToolsDir -Filter '*.ps1' -File)) {
    if ($OneOffs -contains $f.Name) { continue }
    if ([System.IO.Path]::GetFullPath($f.FullName) -eq $SelfPath) { continue }
    $live[$f.Name] = [System.IO.File]::ReadAllText($f.FullName)
}
Write-Host ("scanned {0} live script(s) in tools/ for references" -f $live.Count)
Write-Host ''

$plan = New-Object 'System.Collections.Generic.List[object]'
foreach ($name in $OneOffs) {
    $src   = Join-Path $ToolsDir $name
    $state = 'move'
    $note  = ''

    if (-not (Test-Path -LiteralPath $src)) {
        if (Test-Path -LiteralPath (Join-Path $Quarantine $name)) {
            $state = 'done'; $note = 'already in tools/.ignore/'
        } else {
            $state = 'missing'; $note = 'gone from both tools/ and tools/.ignore/'
        }
    } else {
        $hits = @()
        foreach ($k in ($live.Keys | Sort-Object)) {
            if ($live[$k] -match [regex]::Escape($name)) { $hits += $k }
        }
        if ($hits.Count -gt 0) {
            $state = 'skip'
            $note  = 'INBOUND: named by ' + ($hits -join ', ')
        } else {
            # How does it find its inputs, and would that still work one level down?
            #   $PSScriptRoot  -> resolves against tools/.ignore/ instead of tools/  -> BROKEN
            #   Mandatory arg  -> it never ran unattended; needs its argument re-supplied
            #   no paths       -> nothing to break
            #   absolute path  -> immune
            #   bare relative  -> resolved against the working directory, so run it from the repo root
            $body = [System.IO.File]::ReadAllText($src)
            $mand = [regex]::Match($body, '\[Parameter\(Mandatory\s*=\s*\$true\)\][^$\r\n]*\$(\w+)')
            if ($body -match '\$PSScriptRoot') {
                $note = 'BROKEN after move -- joins $PSScriptRoot; fix to (Split-Path -Parent $PSScriptRoot)'
            } elseif ($mand.Success) {
                $note = ('needs -{0} <value> -- re-supply the argument it always took' -f $mand.Groups[1].Value)
            } elseif ($body -notmatch 'Resolve-Path|Join-Path|\.refer|resourcepacks|\$repo|\.png') {
                $note = 'no path access -- kept for its notes, not for re-running'
            } elseif ($body -match '[A-Za-z]:\\') {
                $note = 'absolute paths -- unaffected by the move'
            } else {
                $note = 'cwd-relative -- run it from the repo root, same as before'
            }
        }
    }
    $plan.Add([pscustomobject]@{ Name = $name; State = $state; Note = $note }) | Out-Null
}

Write-Host 'plan:'
foreach ($p in $plan) {
    Write-Host ("  {0,-24} {1,-8} {2}" -f $p.Name, $p.State, $p.Note)
}
Write-Host ''

$movable = @($plan | Where-Object { $_.State -eq 'move' })
if (-not $Apply) {
    Write-Host ("DRY RUN: {0} file(s) would move to {1}" -f $movable.Count, $Quarantine)
    Write-Host ("         backup would go to {0}" -f $BackupDir)
    Write-Host '         re-run with -Apply to write.'
    exit 0
}

# ---------------------------------------------------------------- apply

if ($movable.Count -eq 0) {
    Write-Host 'nothing to move.'
    exit 0
}

New-Item -ItemType Directory -Path $BackupDir  -Force | Out-Null
New-Item -ItemType Directory -Path $Quarantine -Force | Out-Null

$moved = New-Object 'System.Collections.Generic.List[object]'
foreach ($p in $movable) {
    $src = Join-Path $ToolsDir   $p.Name
    $bak = Join-Path $BackupDir  $p.Name
    $dst = Join-Path $Quarantine $p.Name

    # A previous run may already have left a copy here. Never overwrite it silently: if it differs, the
    # older bytes are what "before" actually meant, so park them under a numbered name and keep both.
    if (Test-Path -LiteralPath $bak) {
        $n = 1
        $older = Join-Path $BackupDir ('{0}.prev{1}' -f $p.Name, $n)
        while (Test-Path -LiteralPath $older) {
            $n++
            $older = Join-Path $BackupDir ('{0}.prev{1}' -f $p.Name, $n)
        }
        Move-Item -LiteralPath $bak -Destination $older
        Write-Host ("  kept earlier backup as {0}" -f (Split-Path -Leaf $older))
    }

    Copy-Item -LiteralPath $src -Destination $bak -Force
    $hSrc = Get-Sha256 -Path $src
    if ($hSrc -ne (Get-Sha256 -Path $bak)) { throw "$($p.Name): backup hash mismatch, nothing moved" }

    Copy-Item -LiteralPath $src -Destination $dst -Force
    if ($hSrc -ne (Get-Sha256 -Path $dst)) { throw "$($p.Name): quarantine hash mismatch, source kept" }

    Remove-Item -LiteralPath $src -Force
    $bytes = (Get-Item -LiteralPath $dst).Length
    $moved.Add([pscustomobject]@{ Name = $p.Name; Sha256 = $hSrc; Bytes = $bytes; Note = $p.Note }) | Out-Null
    Write-Host ("  moved {0,-24} {1}  {2} bytes" -f $p.Name, $hSrc.Substring(0, 16), $bytes)
}

if (-not (Test-Path -LiteralPath $Manifest)) {
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add('# tools/.ignore - quarantined one-off scripts')
    $lines.Add('')
    $lines.Add('Written once by `tools/quarantine-oneoffs.ps1`. Edit freely; that script never')
    $lines.Add('rewrites this file, so anything added here survives later runs.')
    $lines.Add('')
    $lines.Add(('- quarantined: {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm')))
    $lines.Add('- backup:      %TEMP%\quarantine-oneoffs-before\tools\')
    $lines.Add('- reason:      one-shot probes, kept rather than deleted. Each still carries the')
    $lines.Add('  coordinates, tone counts and frame indices measured when it last ran -- the only')
    $lines.Add('  record of why a texture looks the way it does. Nothing here is a build input, so')
    $lines.Add('  the resource pack is byte-identical with or without this directory.')
    $lines.Add('')
    $lines.Add('| file | sha256 | bytes | revive note |')
    $lines.Add('| --- | --- | --- | --- |')
    foreach ($m in $moved) {
        $lines.Add(('| {0} | `{1}` | {2} | {3} |' -f $m.Name, $m.Sha256, $m.Bytes, $m.Note))
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Manifest, ($lines -join "`r`n"), $enc)
    Write-Host ''
    Write-Host "manifest written: $Manifest"
} else {
    Write-Host ''
    Write-Host "manifest kept as-is: $Manifest"
}

$flagged = @($moved | Where-Object { $_.Note -like 'BROKEN*' })
if ($flagged.Count -gt 0) {
    Write-Host ''
    Write-Host 'reaching back through $PSScriptRoot -- will NOT resolve from tools/.ignore/:'
    foreach ($f in $flagged) { Write-Host ("  {0}" -f $f.Name) }
    Write-Host 'fix, one line each: $PSScriptRoot -> (Split-Path -Parent $PSScriptRoot)'
}

Write-Host ''
Write-Host ("quarantined {0} file(s); backup at {1}" -f $moved.Count, $BackupDir)
Write-Host 'the pack is untouched -- none of these were build inputs.'
