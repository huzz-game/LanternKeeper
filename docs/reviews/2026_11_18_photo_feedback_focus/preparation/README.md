# Photo feedback focus candidate — offline only

Production is unchanged. The manifest pins both current production files and candidate bytes.
The only runtime change is `reference_result.gd`; no scene, material, layout, texture or game
state changes. Existing test script receives three regression cases, so no new UID is needed.

Clearing feedback keeps its HBox placeholder visible, removes its focus eligibility and stale
tooltip, and transfers focus to the existing default result action only if this feedback owned
focus. Nonempty feedback remains focusable/scrollable. `fill()` clears feedback after selecting
the new saved/revive footer state, so focus targets the new visible action. Other controls retain
their focus.

Prepared checks cover actual Tab skipping, long feedback focus and exact button/placeholder
rectangles, explicit clear, failed-to-saved and saved-to-revive transitions, no emitted flow
action, and no focus theft. These tests are **written but not executed**.

Limited static check passed with two GD files scanned, zero errors/warnings:

```
python -X utf8 .agents/skills/godot/scripts/debug/lint_project.py . --path build/photo_status_focus_candidate/candidate --only godot3_api,inference --pretty
```

The first invocation mistakenly used the partial candidate directory as project root and
stopped for a missing `project.godot`; it did not scan anything. The corrected command above
uses the real project root. Both candidate scripts have no lines over 100 columns.

Pending: isolated complete project import/full lint/validate, regression tests, graphical
failed-to-saved transitions at 1280/1672 (including the previously empty focus rectangle),
unchanged Photo/PhotoStatus layout, and normal shutdown. No Godot was started for this candidate.
Apply only after the result frame candidate is stable, using the then-current scene without
overwriting it. Recheck the two base hashes before any application.
