# Photo final local candidate — root reviewed all eight frames

The final candidate uses the originalRGB icon with authored coverage in a real native Button, left alignment,14 separation,29 horizontal margins,24 font,6/6 normal vertical margins and8/4 pressed margins. A Photo-only FontVariation retains Noto Sans SC weight550 and baseline_offset=-0.075. Global font, scripts, native inputs and15 host connections remain unchanged.

Full result-page captures at1280x720 and1672x941 cover normal/focus/pressed/disabled.13 tests, strict scoped validation, scene inspection, Tab/Enter/gamepad/mouse/disabled actions passed. Every actual Photo rectangle is[258,539,236,47], map/data/slots are unchanged, exported images are byte-identical to baseline, and pixels outside Photo changed0 in every state. Imported icon RGBA remains exact. Root personally reviewed and accepted all eight frames for this local feature.

At1672, icon bright bounds are[378,717,419,750), preserving the position22 control. Text bounds are[442,719,596,749) at the low threshold,[442,719,596,748) at the middle threshold,[443,719,596,748) at the high threshold. Reference bright text bounds are[443,719,596,748). Edge AA, glyph shapes and reference shadow are not pixel-identical.

Strict full-page tools/visual_compare.py remains FAIL: MAE29.2171861944, SSIM0.4735379043, unchanged defaults, no transform, no exclusions,100% coverage. Raw report, difference/overlay and Photo/icon/caption region metrics are preserved. Local acceptance does not change full-page visual status or establish commercial final acceptance.

The initial Python postprocessor compared the serialized Godot float32 value-0.0750000029802322 with the Python float64 literal-0.075 and failed after all engine captures completed. Original report.json remains failed_stop. postprocess_verified.json records exact float32 byte comparison and reruns only offline checks; no engine rerun or pixel gate relaxation occurred.

Earlier archives preserve rejected native position, graphics-cache initialization failure, direct CLI-exit audio leak, and font24 height49 failure. The selected6/6 margins restore height47, while the Photo-only baseline offset moves glyphs without moving icon or frame. Standalone startup images are separately labeled and never replace the full result-page evidence.

production_manifest.json lists five resources with before/after hashes: host, prefab, local font, icon, generated import sidecar. The sidecar is required to prevent importer RGB rewriting. asset_license_append.md is a proposed append to the shared source register. Production copy/import verification is a separate subsequent step.

raw_files.json maps exact preserved bytes to original paths. The local .gitattributes prevents text normalization. Separate QA headless work was permitted concurrently; these are functional/visual checks, not machine-idle performance measurements.

Production integration: all five tested resource bytes copied after before-hash guards; source import, scoped lint and both complete inspect trees match the isolated candidate. Actual production icon import RGBA remains exact. Global font/theme/behavior/test scripts remain unchanged. Source register entry appended. Unified whole-project final gates remain root-owned.
