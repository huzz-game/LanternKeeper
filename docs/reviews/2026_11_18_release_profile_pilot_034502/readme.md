# Original release EXE pilot — rejected on probe warnings

The exclusive-window attempt stopped after the first normal pilot. No stress pilot, retry, formal sample or long progression chain ran. This is retained failure evidence, not an accepted performance result.

- Frozen production: `cca4deefa219392ba9c75681fb4ea1a5775775ee`.
- Tool protocol revision: `6de0691`, original package bytes / single reviewed override.
- Windows ZIP SHA-256: `226ba45a5cf571030cbcfc37f24910eadfb22790a0cb819df4cf64d02cf84606`.
- Probe parse passed; dispatcher inspection found one `ReleaseProfile` Node, correct script, no connections and zero configuration warnings.
- Actual original release EXE loaded the external Node scene through the single override. Reported `debug_build=false`, `editor_feature=false`; start/result/shutdown used nonce `6851e4070d6c4c1cab894ef7994bde7a`.
- Normal-case warmup was 2.0027 seconds and sampling 5.004421 seconds, 922 frames. These are entry-probe observations only; no accepted frame-rate conclusion is drawn. The process exited zero through the production shutdown marker, but the diagnostic gate rejected it.

## Failure

The unfiltered `ProjectSettings.get_property_list()` contains non-setting Object/category entries. The probe called `get_setting_with_override` for `ProjectSettings` and `script`, producing two `Property not found` warnings. `release_gate.run_check` correctly rejected them despite the probe JSON's own `ok=true` and process exit zero. Do not remove these warnings from logs, override this failed status or count this sample as passed. The narrow prospective fix is to filter with `ProjectSettings.has_setting` and retain skipped-property evidence; it was not applied or rerun in this attempt.

## Preserved integrity and image evidence

Post-failure checks found the original delivery ZIP, original/copied EXE and all package members, exact override text, probe source and external probe bytes unchanged. See `post_failure_integrity.json`; the actual raw/effective settings are in `normal_report.json`, observations without a full independent defaults baseline. Every loaded resource's individual provenance was not independently checked; the embedded PCK is covered by the whole EXE hash.

`normal_frame.png` is the actual 1280x720 release-EXE screenshot: visible 阿萤, ordinary enemies, HUD and meadow world. PNG chunk CRCs and decompressed scanline structure were checked, and the image was visually inspected. This is entry/render evidence, not an approved-reference visual comparison; production visual approval remains pending.

The `normal.log` and `normal_engine.log` contain the same marker events through separate output channels; retain both originals, do not concatenate them for nonce counting. All requested reports, log files and screenshot are archived here. Absolute paths in the request/state identify the original isolated workspace. No production files were changed. No engine process remained after the attempt.
