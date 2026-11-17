# HUD / recipe integrated checkpoint

The production game is frozen at `cca4deefa219392ba9c75681fb4ea1a5775775ee` in the
independent detached checkout `E:/code/huzz-game/LanternKeeper_candidates/2026_11_18_integrated_0339`.
Both verification tools make their own imported snapshots and isolated user directories.
Tracked checkout files remained clean before and after verification. Later diagnostic-tool
changes in the main checkout are not part of this source package.

`release/release.json`: **ok=true**, 103/103 root tests, seven component groups, 95/95
scene smoke cases, main scene 300 frames, Windows export, extracted real EXE startup,
default ANGLE rendering and ordinary WM_CLOSE shutdown passed. Lint and validation
have zero errors/warnings. Smoke has two informational early endings: the old timed
projectile freed itself, and fuzz input activated the main menu quit action. These are
not claimed to have exercised the remainder of their 120-frame smoke windows.

The player ZIP has no added diagnostic override. Actual EXE startup used Dummy audio,
so it does not verify real audio hardware, sustained frame rates or natural completion.
The later external performance harness is a separate experiment, not part of this gate.

| Package | Bytes | SHA256 |
|---|---:|---|
| Windows | 91,743,916 | `226ba45a5cf571030cbcfc37f24910eadfb22790a0cb819df4cf64d02cf84606` |
| Godot source | 168,390,883 | `b55c209dffdc4374322f445dc7fe0532e04d6e61c253d0b4630a31eed1dd9277` |

Both ZIPs were copied without modification into the main project's
`build/release_reports/20261118_033820_18652/` and independently hashed again.
`release/delivery_links.json` records those paths; original report paths remain valid.

`ui/report.json`: 12 states at 1280×720 and 1920×1080, 11 actual interaction chains per
size. Layout passed; **visual_acceptance_passed=false**. The two upgraded-card images
are actual controlled application captures, not generated images or natural-leveling proof.
The full 24-frame set remains in `build/reports/ui_suite/20261118_033831_18968/`.
Real values, focus, original five-point semantics and recipe tooltips remain functional.

This checkpoint includes the flower metadata cache, HUD local progress shading/font,
upgrade focus corners/count badge and the recipe layout adjustment (point display height
34→30px, recipe icon 24px, effect digits still 18px). Rejected result-statistics textures
are absent. The original full-reference visual mismatch remains, including the documented
font ROI metric regression. No commercial-final or platform-publication claim is made.

Raw logs and JSON were copied unchanged. `raw_manifest.json` lists their exact hashes;
the local `.gitattributes` disables line-ending conversion for this evidence directory.
