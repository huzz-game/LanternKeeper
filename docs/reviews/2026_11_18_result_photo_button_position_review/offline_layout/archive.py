from pathlib import Path
import hashlib
import json
import shutil

HERE = Path(__file__).resolve().parent
BASE = HERE.parent
ROOT = HERE.parents[3]
TRIAL = BASE / 'trial_7f2b56dc'
DEST = ROOT / 'docs/reviews/2026_11_18_result_photo_button_position_review'
assert not DEST.exists()
DEST.mkdir(parents=True)
(DEST / '.gitattributes').write_text('* -text\n', encoding='utf-8')
raw = {}
def copy(src, rel):
    target = DEST / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, target)
    sha = hashlib.sha256(src.read_bytes()).hexdigest()
    assert hashlib.sha256(target.read_bytes()).hexdigest() == sha
    raw[rel] = {'source': src.relative_to(ROOT).as_posix(), 'sha256': sha}
for path in TRIAL.iterdir():
    if path.is_file():
        copy(path, 'trial/' + path.name)
for folder in ['baseline', 'candidate']:
    for path in (TRIAL / folder).rglob('*'):
        if path.is_file():
            copy(path, 'trial/' + path.relative_to(TRIAL).as_posix())
for path in BASE.iterdir():
    if path.is_file():
        copy(path, 'trial_tools/' + path.name)
for path in (BASE / 'files').rglob('*'):
    if path.is_file():
        copy(path, 'trial_files/' + path.relative_to(BASE / 'files').as_posix())
for path in HERE.rglob('*'):
    if path.is_file() and 'static_project' not in path.parts:
        copy(path, 'offline_layout/' + path.relative_to(HERE).as_posix())
# Capture exact runtime probe from the frozen project; remaining project is identified by source_commit.
for path in (TRIAL / 'source').rglob('capture_photo_states.gd'):
    copy(path, 'trial_source/' + path.relative_to(TRIAL / 'source').as_posix())
(DEST / 'raw_files.json').write_text(json.dumps(raw, indent=2), encoding='utf-8')
readme = '''# Photo button position review — not accepted for production

The original native icon candidate passed technical gates but its layout was rejected by root visual review. The raw trial/report.json retains its original pending-review status; this review records the later rejection without rewriting evidence.

## Preserved engine evidence

- Frozen source commit: 1df45b7c9d2cf3381a7e019967c93e366a9b1be6.
- 1280x720 and1672x941; normal/focus/pressed/disabled, eight baseline plus eight candidate full engine screenshots. Controlled result fixture, not natural gameplay.
- All13 result tests, native input intentions, prefab F6, import fullRGBA exact,15 host connections, geometry/data and byte-identical exports passed. Pixels outside Photo changed0 in every comparison.
- The imported icon uses exact originalRGB plus authored coverage. It is not recovered original transparent artwork. Initial/final import sidecars and decoded cache audit are preserved.

## Why the candidate is rejected

At1672, diagnostic bright-core bounds (half-open) were: reference icon[378,717,420,751), candidate[366,717,407,750); reference text[443,719,596,748), candidate[449,723,590,750). Visible gap23 versus42 pixels. Threshold sensitivity and exact input hashes are in offline_layout/measurement.json. These diagnostic ROIs do not alter or replace full-page visual comparison gates.

The original49x42 crop includes dark-shadow allowance. Shadow versus flattened wood cannot be uniquely segmented; it is not the gold-body size. The reference remains docs/production/reference/result_victory_landscape_proposal.png, SHA256 fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe.

Current-engine official source explains the cause: LEFT icon follows left style margin; CENTER text centers independently in remaining space. CENTER icon reserves no text space and can overlap text. Official source: https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/scene/gui/button.cpp. The fetched source and its hash are preserved for reproducibility under its embedded MIT license.

## Offline candidates, not engine validated

The22 control sets LEFT text, h_separation14 and horizontal style margins29. Four Photo-local native StyleBoxTexture resources copy original state visuals and change only horizontal content margins; inherited focus, native Button handling and outer geometry remain unchanged. Host and icon bytes are identical to the previous candidate. No production files were changed.

23 and24 candidates differ only by explicit font size. Existing Noto Sans SC weight550 is preserved. Calibrated FreeType predictions favor24 for approximately154x29 bright bounds versus reference153x29. They are predictions, not engine screenshots; font glyphs cannot be promised pixel-identical to generated reference lettering.

Default vertical margins7/7 preserve icon height placement but predict text about3 physical pixels too low. Changing to5/9 would also move the icon upward2.61px, so that coupled adjustment is not selected. Full Photo visual acceptance remains open.

Static prefab/dependency lint passed0 errors0 warnings for all three offline candidates. inspect_scene, engine validation, inputs and new pixel captures have not run. The engine window remains reserved by root/QA; no engine was started for this offline review.

Recommended next bounded batch:22 position-control normal at both sizes,24 default vertical margins in all four states at both sizes, with existing import/input/geometry/data/export gates and13 tests. Review actual24 images before any follow-up vertical change or production merge.

raw_files.json records source paths and SHA256 for every copied evidence file. Local .gitattributes disables text normalization so Git must preserve these exact bytes.
'''
(DEST / 'README.md').write_text(readme, encoding='utf-8')
print(json.dumps({'archive': str(DEST), 'copied_files': len(raw), 'bytes': sum(p.stat().st_size for p in DEST.rglob('*') if p.is_file())}))
