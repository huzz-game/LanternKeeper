# MapFrame swatch — failed gate retained

The first isolated shader/coverage swatch failed its declared pixel gate. The script
stopped; no baseline/rim-only/rim+shadow result images were captured. Production's six
owned files were unchanged. The engine process exited and the window was released
to QA. This failure remains a failure; the later offline diagnosis does not relabel it.

Frozen source: `8cb77392990709ceeda585b773dd2b895ce1f8a1`. Actual renderer:
Godot4.7.2 Compatibility / ANGLE on Intel UHD Graphics630. Original logs and 640x360
SubViewport framebuffer are in `raw/`. The preauthored scene has22 nodes, correct
Display/Viewport descendants and0 connections; import and structural inspection
completed without script/shader diagnostics.

## Measured failure

| Part | Maximum RGBA delta | Alpha delta | Opaque RGB delta | Pixels over1 |
| --- | --- | --- | --- | --- |
| Top left | 7 | 0 | 0 | 4 |
| Top right | 3 | 0 | 0 | 2 |
| Bottom left | 4 | 0 | 0 | 4 |
| Bottom right | 7 | 0 | 0 | 8 |

All four straight edges were byte-identical. The analytic white-coverage/hidden-magenta
filtering fixture was also identical. Thresholds were fixed before execution: opaque
RGB exact, maximum RGBA1 for swatch quantization, filter maximum1. No threshold was
changed after observing the failure. These are swatch checks, not relaxed full-image
visual thresholds.

## Offline localization

`raw/import_color_diagnostic.json` compares actual output against original RGB times
authored alpha and against the decoded imported reference texture. `.ctex` files contain
a lossless VP8L payload; it was decoded with Pillow without launching Godot. Exact
cache bytes and generated `.import` settings are archived. The original reference
RGBA crops had `process/fix_alpha_border=true`.

- The shader output agrees with original crop RGB times coverage within1 channel value
  (top-left is exact), including the fractional-alpha pixels.
- The normal reference TextureRect agrees with its **imported** pixels times alpha
  within1. That imported RGB differs from the original source at6/13/12/14 nonzero-alpha
  pixels in the four corners; their alpha values are4,8,12,16. Alpha itself is unchanged.
- The18 gate-failing pixels are all in this low-alpha region. Global gamma, opaque color,
  alpha and the tested filtering behavior do not explain the discrepancy observed here.
- Import-side RGB rewriting is therefore directly observed. The enabled edge-fix setting
  is the proposed cause to isolate next; disabling it has not yet been engine-tested.

See `raw/cache_pixel_check.json`, `raw/edge_diagnostic.json`, the decoded imported PNGs,
`source_candidate/` and `import_cache/`. Hidden zero-alpha RGB changes are reported
separately from visible RGB changes; no full-RGBA identity is asserted for those caches.

## Approved minimal next variant — not executed here

In a new independent copy, change only the eight reference `*_cutout.png.import`
settings from `process/fix_alpha_border=true` to `false`. Keep shader, original source
RGB, geometry masks, swatch scene/positions and thresholds unchanged. Preserve the old
failure copy and caches. Reimport, then decode the new caches before rendering: require
every alpha byte exact and RGB exact wherever source alpha is nonzero; also report
whether fully transparent RGB survived lossless compression. Do not hide that distinction.

Then repeat this same swatch. If it fails, stop and release again. If it passes, the
coordinator has authorized the previously scoped12 result frames, with no production
backfill or broad gate expansion. Four-corner highlight loss/seams remain separate
visual risks. Whole-screen visual acceptance remains **FAIL**.
