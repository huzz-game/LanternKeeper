# Production enemy shared material — 2026-11-18

Production commit: `d002ab1` (`perf(enemy): share flash material across pooled enemies`).
The coordinator selected the five-file shared-material-only option after the archived three-way comparison. No shadow batching component was merged.

## Result and scope

- Each pooled enemy now shares `enemy_instance_flash.tres`; flash and reveal-edge values are per-sprite instance uniforms.
- The four rendering calls are the only script changes. Reversing those four substitutions reproduces the exact pre-merge enemy script bytes, preserving current avoidance/AI behavior.
- Original eight-point Polygon2D shadows, absolute z=-1, and collision configuration remain unchanged. The dispatcher removed redundant inherited scene overrides; runtime inspection verifies identical effective mover and shadow properties.
- Shared repo changes belonging to UI, save, and gameplay threads were preserved. The later coordinator upgrade-preview work was not recopied into the frozen comparisons.

## Production validation

The live production repository passed import, lint (0 errors/warnings), validate (0 errors/warnings), scene inspection, and 98/98 root tests. Exact raw output and test counts are in `reports_production/`.

After the UI rank-pip commit `cee99b4e422b7b0cd83c9668f5f91b3b996d443e`, one stable 1,316-file worktree snapshot was frozen. The candidate uses this snapshot. The baseline derives from the same snapshot by restoring only the two pre-merge enemy files and omitting the three new material resources. Both therefore contain identical UI/save/AI sources apart from the four rendering calls. Full source fingerprints are archived; the snapshot is a worktree snapshot, not a claim that all files equal that Git commit.

Both snapshots were imported separately and ran the actual configured main scene under Godot 4.7.2 Compatibility/ANGLE with Dummy audio and fixed 60 FPS. Ten real start_run/menu cycles per side reused the same world and all 184 resident enemy objects: 180 active in each run, 0 active in each menu. First and tenth cycles were captured. All six full-frame RGBA comparisons have zero differing pixels, with no masks, crops, scaling or tolerance. Eight PNGs are 1280×720 and nonblank. This dense 180-enemy layout is a controlled verification fixture, not ordinary gameplay spawning.

`final_verification.json` verifies unchanged snapshot source manifests, byte-identical live owned files versus the tested candidate, identical runtime mover/shadow settings, lifecycle invariants and pixel results. Committed source was compared with the verified candidate allowing only Git CRLF/LF normalization.

The latest strict release verifier rechecked all ten production/import/visual logs, rejecting shader/script errors, warnings and bare resource/object leak markers even with exit code zero. `strict_log_recheck.json` separately records rechecking all nine existing performance logs and the earlier production logs using this stricter checker. No performance runs were repeated for this merge.

## Performance interpretation

The decision evidence remains in `../2026_11_18_three_way_render_results/readme.md` (archive commit `5115e07`, preparation `faee619`). Those nine samples belong to frozen commit `7b86c137652904895803f31a74ef1be00d916472`, editor executable, Compatibility/ANGLE, Dummy audio, stress 180, seed 1117, uncapped/VSync off. They are not measurements of this later production snapshot and are not release or device 60 FPS validation.

Arithmetic mean of three per-run frame means: baseline 20.5594 ms, shared-only 18.6281 ms, shared-plus-batched 18.7443 ms. Shared-only reduced mean frame time about 9.4% and draw calls about 25.3% in that fixture. The batch option's extra complexity was not justified by total frame-time results. Neither option establishes 60 FPS. Fixed-60 visual checks here establish correctness only.

## Evidence

`before/` and `after/` contain exact tested owned source bytes. `reports_visual/` contains raw lifecycle JSON, unmodified PNGs, engine logs and pixel comparisons. `probe/` and runner scripts preserve the measurement procedure; helper names retain the historical shadow_batch_probe path but no batch component exists on either merged comparison side. `verifier/` records the stricter verifier used. `archive_sha256.json` hashes every archived evidence file except itself, with text conversion disabled by `.gitattributes`.
