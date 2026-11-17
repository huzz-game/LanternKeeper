from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import uuid

HERE = Path(__file__).resolve().parent
BASE = HERE.parent
ROOT = HERE.parents[3]
OLD = BASE / 'trial_7f2b56dc'
MAIN = 'ui/run_end/reference_result/reference_result.tscn'
PREFIX = 'ui/run_end/reference_result/photo_button'
old_report = json.loads((OLD / 'report.json').read_text())
for name, digest in old_report['production_guard'].items():
    assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest() == digest, name
run = HERE / ('engine_trial_' + uuid.uuid4().hex[:8])
source = run / 'source'
source.mkdir(parents=True)
for name in subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0'):
    if not name or name.startswith(('docs/', 'build/')) or not (ROOT/name).is_file():
        continue
    dest = source/name
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT/name, dest)
for path in (HERE/'proposal/files').rglob('*'):
    if path.is_file():
        rel = path.relative_to(HERE/'proposal/files')
        dest = source/rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, dest)
probe = (BASE/'capture_photo_states.gd').read_text(encoding='utf-8')
probe = probe.replace('\t\tfor state: String in ["normal", "focus", "pressed", "disabled"]:',
    '\t\tvar states: Array[String] = ["normal", "focus", "pressed", "disabled"]\n'
    '\t\tif OS.get_environment("LANTERN_PHOTO_NORMAL_ONLY") == "1":\n'
    '\t\t\tstates = ["normal"]\n\t\tfor state: String in states:')
probe = probe.replace('"expand_icon": photo.expand_icon})',
    '"expand_icon": photo.expand_icon,\n'
    '\t\t\t\t"font_size": photo.get_theme_font_size("font_size"),\n'
    '\t\t\t\t"text_alignment": photo.alignment,\n'
    '\t\t\t\t"icon_alignment": photo.icon_alignment,\n'
    '\t\t\t\t"h_separation": photo.get_theme_constant("h_separation")})')
(source/PREFIX/'capture_photo_states.gd').write_text(probe, encoding='utf-8', newline='\n')
shutil.copyfile(ROOT/MAIN, run/'production_host.tscn')
shutil.copyfile(HERE/'proposal/files'/PREFIX/'photo_button.tscn', run/'position22.tscn')
shutil.copyfile(HERE/'proposal_font24/files'/PREFIX/'photo_button.tscn', run/'font24.tscn')
report = {'status': 'prepared_offline_no_engine',
          'source_commit': subprocess.check_output(['git','rev-parse','HEAD'], cwd=ROOT, text=True).strip(),
          'baseline_run': str(OLD), 'steps': [],
          'production_guard': old_report['production_guard'],
          'scope': 'position22 normal2 + font24 four states8; old raw production baseline reused for exact outside-Photo/data/export comparisons',
          'frozen_files': {p.relative_to(source).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                           for p in (source/'ui/run_end/reference_result').rglob('*') if p.is_file()}}
(run/'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
(HERE/'active_engine_trial.json').write_text(json.dumps({'run':str(run)}), encoding='utf-8')
print(json.dumps({'run': str(run), 'status': report['status']}))
