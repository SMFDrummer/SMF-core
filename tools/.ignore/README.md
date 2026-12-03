# tools/.ignore - quarantined one-off scripts

Written once by `tools/quarantine-oneoffs.ps1`. Edit freely; that script never
rewrites this file, so anything added here survives later runs.

- quarantined: 2026-11-14 04:13
- backup:      %TEMP%\quarantine-oneoffs-before\tools\
- reason:      one-shot probes, kept rather than deleted. Each still carries the
  coordinates, tone counts and frame indices measured when it last ran -- the only
  record of why a texture looks the way it does. Nothing here is a build input, so
  the resource pack is byte-identical with or without this directory.

| file | sha256 | bytes | revive note |
| --- | --- | --- | --- |
| _probe-wall.ps1 | `1C5B1AA198DE27AEE150A50BCBFF6C21F86459FFBA38355441BF4B8E9701E949` | 5091 | needs -Base <value> -- re-supply the argument it always took |
| _probe-hull.ps1 | `56D93FA5B1E9BE9A3A045B3A073A721A58323D7D8ACB81339B5E03E732DD630F` | 1045 | absolute paths -- unaffected by the move |
| _probe-raw.ps1 | `D0BBB6AD017938D21C894B1B4FBEFE6F0AA7E3FFCB89318854DDC68C4E775467` | 1424 | BROKEN after move -- joins $PSScriptRoot; fix to (Split-Path -Parent $PSScriptRoot) |
| _diag.ps1 | `C6503290B8A8303362DF5B3810DD2FAC97CB2DC787DFF579AE33BEDC4FAD96B8` | 668 | BROKEN after move -- joins $PSScriptRoot; fix to (Split-Path -Parent $PSScriptRoot) |
| _diag2.ps1 | `1DCBAA7C93F238307D0A0C6EFDAFFED58EA3B90043E281BF5EF202B85709AF4E` | 1321 | cwd-relative -- run it from the repo root, same as before |
| _read-user-frame.ps1 | `C9A4CD78452897E32706A942645A3107053B1F90107CEC33908A76BFA3C3BA87` | 1473 | cwd-relative -- run it from the repo root, same as before |
| _read-or-gate.ps1 | `A63F9FD245371C41B9CD8E4A71862FE7E00762A8C7FC1917FD01F7840EE7BC7D` | 2113 | cwd-relative -- run it from the repo root, same as before |
| _read-opamp.ps1 | `19099044D2A53B8CC86A785D653F3A796FC5DBD6E0B13C63CBCCD7D615AAC9E3` | 1513 | cwd-relative -- run it from the repo root, same as before |
| _check-gt-match.ps1 | `BC9443FE4C5C9E9861CCCA9E8B2EE4AA9B81D8D02B92152B2E1D323D34E2E7A0` | 1275 | cwd-relative -- run it from the repo root, same as before |
| _analyze-qubit.ps1 | `BC1C0D92EB54CED5694ECF5B2389A5AACBCBA78A430D4629765596C92F96FFDC` | 2004 | cwd-relative -- run it from the repo root, same as before |
| _verify-jetpack.ps1 | `F7DED0C99E836413A89F9598C2677AAD588B0F2F0B32C5911D8403098EA68C0E` | 5032 | absolute paths -- unaffected by the move |
| _cleanup-oneoffs.ps1 | `335391C365B60069005B040DB70F186D56B01AC8019D63327013AC2FBCAE8CE6` | 579 | no path access -- kept for its notes, not for re-running |