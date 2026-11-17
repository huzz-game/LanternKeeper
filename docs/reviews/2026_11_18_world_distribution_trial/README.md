# Distribution-only world trial: rejected

The candidate changes only `ground_leaf_sample` in `living_meadow.gdshader` from
production commit `07314cd`. It staggers rows, separates width and horizontal
placement randomness, and replaces horizontal probability bands with coarse
world-space density groups. Existing A/B texture bytes, texture sampling count,
flower mask, light, soil, actors, obstacles, scene structure and HUD remain unchanged.
Production was never modified.

An initial offline snapshot omitted the UID utility preloaded by an existing test.
That frozen dependency was added before engine execution; complete snapshot lint
then returned zero errors and warnings. No failure was bypassed in the engine.
The preparation manifest records this correction and all frozen source hashes.

One bounded import and two independent graphical capture processes completed
normally without engine warnings, script/shader errors, or exit leaks. Both used
Godot 4.7.2 Compatibility/ANGLE, Dummy audio, seed 1117, fixed 60 FPS and the existing
world capture fixture at 1672×941. Each produced gameplay plus four tree/rock
occlusion frames. Short isolated user directories avoided the long-path problem
seen in unrelated Photo verification. These captures are not performance or
natural progression measurements.

The coordinator directly inspected both gameplay frames and candidate tree-front.
The row staggering is visible, but the same small isolated leaf stamp still repeats
and the flower fringe remains disconnected. This does not sufficiently address
the approved reference's varied, connected low vegetation. The candidate is
**rejected for production**, rather than accepted merely for changing the distribution.
No 1280 capture, scrolling test, full validation, performance sampling or export
was pursued after the visual rejection. The other seven recorded frames are retained
without claiming that the coordinator individually inspected them.

The unchanged full-frame reference is
`docs/production/reference/world_view_target.png`, SHA256
`ac9cafa8283eba9aa1cc4b85242bb261b03f3fcb24ead0e457755e1af2ca82b2`.
Default comparison used 100% coverage, without registration, crop, color transform,
exclusions or threshold changes:

| Version | MAE | SSIM | Decision |
|---|---:|---:|---|
| Current baseline | 23.046687 | 0.486878 | mismatch |
| Distribution candidate | 23.040421 | 0.486934 | mismatch |

The tiny numerical change is not a meaningful visual acceptance result or a
completion percentage. This source is newer than the earlier readonly world
archive; its score must not be attributed solely to this candidate by comparing
against that older archive. Only the new baseline/candidate pair forms this trial.

`manifest.json` pins original captured PNGs, full logs, reports, shader bytes and
preparation tools. Tools are path-sensitive snapshots; restore under the documented
`build/world_distribution` location before use, never run against this archive.
The next visual task should address leaf silhouette/visible scale and connected
fringe placement explicitly; repeating density noise alone is not justified.

Earlier rejected work remains available outside the production repository:

- `E:/code/huzz-game/LanternKeeper_candidates/2026_11_18_leaf_art_only/readme.md`:
  alternate A/B textures reduced A alpha coverage by about 25% and did not connect
  the fringe. Do not repeat that asset replacement as if it were untested.
- `E:/code/huzz-game/LanternKeeper_candidates/2026_11_18_distribution_d1/engine_review.md`:
  A-only coarse probability changes had little visual benefit; B was unchanged.
  The present trial additionally changes row offsets and B probability, and is
  also rejected. None of these candidates has entered production.
