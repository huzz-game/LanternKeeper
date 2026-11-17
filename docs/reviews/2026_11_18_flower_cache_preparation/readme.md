# Flower metadata cache: preparation and adoption

2026-11-18. The adopted runtime change is only `game/bloom/bloom_field.gd`.
It caches coordinate-derived meadow/cave hashes, jitter, flower frame and random
size factor during `reset()`. Both map variants are prepared, preserving live
`cave` switching. PackedFloat64Array keeps the original size-factor precision.
The extra packed payload is 180,224 bytes per 64 by 64 grid, excluding containers.

Growth, cell center, base size/variation, stride, light, clock, sway, tint, draw
order, collision, RNG and gameplay are unchanged. Grid dimensions are initialized
by `reset()`, as with the existing progress and mask arrays. No new textures or
nodes are introduced. The existing script UID is retained.

The candidate was built from the runtime after `4b4715d` in a complete isolated
source copy. Lint/full validation had zero errors and warnings, root tests were
103/103, and the main scene ran 300 frames without diagnostics. Six controlled
states at two resolutions produced twelve pairs with zero changed RGBA pixels,
full coverage and no masks; the PNG SHA256 values also match. These cover both
map styles, grid reset from 64 to 23, cell size 32 to 47, view/light/time changes,
and changed base size, variation and stride. They are optimization regressions,
not proof of original-reference visual acceptance or natural progression.

The first capture helper omitted the normal audio drain and reported resources
at exit. `failed_initial_shutdown/` preserves that exact helper/log/result. The
revised helper awaits AudioManager.shutdown(); both final variants exited cleanly.

The independent six-run uninstrumented experiment is at
`build/flower_cache_performance/samples_20261118_030511/`. B/C, C/B, B/C order,
ten-second warmup, twenty-second samples and sixty-second process limits were
preserved. Intel UHD630, ANGLE, 1280x720, editor executable, Dummy audio, uncapped
and VSync disabled; GPU timing unavailable. All six runs and pool/source checks
passed; no failed or previous samples were substituted.

| Variant | Mean frame ms, each run | P95 ms, each run |
|---|---|---|
| Baseline | 18.227472 / 19.217853 / 18.787483 | 31.850 / 33.786 / 32.745 |
| Cache | 17.683698 / 18.133883 / 17.551771 | 31.225 / 31.832 / 30.364 |

Mean of run means: 18.744269 to 17.789784 ms, about 5.09% lower. Mean of the three
independent P95s: 32.793667 to 31.140333 ms; this is not a pooled P95. All three
paired comparisons favored the cache, and mean ranges did not overlap in these
six runs. Three repeats do not establish statistical significance or broad-device
performance. Observer costs are retained, not subtracted. Dynamic frame/input
scheduling produces slightly different draw means, not evidence of reduced art.

Decision: adopt this small cache given the measured improvement, modest memory
cost and exact visual regressions. The candidate mean still exceeds 16.67 ms and
P95 is about 31 ms; pressure 60 FPS remains unmet. Packaged/mobile performance is
not established by these editor-executable measurements. A final combined frozen
release gate is required after parallel UI changes.

Baseline script SHA256:
`a0abaddfc0a9e5e3075587e60cce21989a1a6421940a0caa3a406d9db69c7ec2`.
Adopted script SHA256:
`e2b86af6ccd91d40fe7624eb98185144c1bff1e262e58489fa63846b80b95a6e`.

`raw_manifest.json` records 52 original evidence files. Their committed bytes are
preserved by `.gitattributes`; performance raw evidence is archived separately by
the QA chat. Production and actual user saves were untouched during preparation.
