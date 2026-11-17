# Preparation focus and upgrade overlay correction

2026-11-18. Production change 7b86c13. The departure button retains its real Button and keyboard/gamepad action. A scene-authored texture behind the button follows the approved button alpha silhouette on focus, replacing the oversized rectangular theme focus. Static focus signals toggle that node; it ignores pointer events. No image asset was generated or edited; it reuses the existing approved UI atlas.

Upgrade overlays now hide the battle HUD while keeping the paused world visible. Choosing a real upgrade restores HUD visibility and resumes play. Other overlays keep their existing behavior.

- Isolated root suite: 98/98. Preparation component: 3/3, including actual gamepad A event dispatch and one start intent.
- Lint/validate: zero errors and warnings. Main scene 300 frames clean; four relevant scenes pass fuzz smoke.
- inspect_scene confirms ./Canvas/Depart/FocusShape and both static root-handler connections; component can run independently.
- Six actual captures cover focused/unfocused preparation and upgrade at 1280x720 and 1920x1080. Visually checked at 1280: rectangular focus panel removed, shaped focus remains, battle HUD absent during upgrade. This is not full-page reference acceptance.
- Snapshot before-values are from the integrated UI suite 20261118_010456_25852. The focused/unfocused pair is controlled within the new fixture; its upgrade choices are not asserted identical to that earlier broader fixture because startup frame sequence differs.
- Initial wrapper expected scene_batch JSON although dispatcher emitted plain successful text. No engine failure occurred. Initial connections to builtin show/hide were rejected by static lint; explicit typed root handlers replaced them. Initial inspect assertion omitted the ./ prefix; the recorded corrected assertion checks exact returned paths. Original diagnostics remain in this archive.
- Final live owned files were compared against their frozen baselines before replacement. Hashes are in merged_hashes.json. Newer result title resources were independently validated by their owner and are outside this isolated fixture.
