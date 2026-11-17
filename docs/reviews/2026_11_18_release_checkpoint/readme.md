# Verified technical checkpoint, 2026-11-18

The frozen production snapshot passed the complete Windows release gate. This is a technical checkpoint, not commercial or visual sign-off. See release.json for exact source and artifact manifests.

- Root tests: 92/92; seven component groups passed; smoke: 91/91 with two retained informational findings.
- Actual delivered ZIP was extracted outside the project; headless startup and rendered startup/default ANGLE/normal WM_CLOSE shutdown passed with zero diagnostics. Dummy audio excludes real audio hardware certification.
- Windows archive: 90,062,768 bytes, SHA256 b79942993eef4ca9790900aa608735cb1f19e55771f98ac605663cb1592d7d85.
- Godot source archive: 97,026,984 bytes, SHA256 c7b736e958c7c4d246f5a5cc56a3037b7f5ef89ef8f1dbf867b4c30766207e64.
- Original artifacts remain in build/release_reports/20261118_005240_11972/. This archive retains raw reports and log bytes, not binary ZIPs.
- This snapshot contains the local pursuit fix, settings slider mapping and result footer improvements. It predates save schema v3/per-map bloom records and the explicit gamepad ui_accept mapping. Experimental batch shadows are not included.
- Strict reference-image acceptance, pressure 60 FPS, ten-depth natural progression and real platform integration remain incomplete. The goal must not be marked complete from this checkpoint.
