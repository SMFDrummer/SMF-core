# SUPERSEDED -- this stub is quarantined on the next -Apply run.
#
# While the 2026-11-14 quarantine work was being laid out, this file briefly held the real script. The
# permanent tool is tools/quarantine-oneoffs.ps1: it carries the $OneOffs list, the inbound-reference
# scan, the SHA256 double check and the tools/.ignore/README.md manifest.
#
# This stub is listed in that script's $OneOffs, so running
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/quarantine-oneoffs.ps1 -Apply
# moves it into tools/.ignore/ along with the eleven probes. Nothing reads it.
