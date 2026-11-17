from pathlib import Path
import json
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
REL = 'ui/run_end/reference_result/photo_button/photo_button.tscn'
reports = []
for variant in ['proposal', 'proposal_font23', 'proposal_font24']:
    files = HERE / variant / 'files'
    scratch = HERE / variant / 'static_project'
    assert not scratch.exists()
    scratch.mkdir()
    (scratch / 'project.godot').write_text('config_version=5\n', encoding='utf-8')
    seen = set()
    def copy_dependency(rel):
        if rel in seen:
            return
        seen.add(rel)
        source = files / rel if (files / rel).exists() else ROOT / rel
        destination = scratch / rel
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
        if source.suffix in ['.tscn', '.tres', '.gd', '.gdshader']:
            for child in re.findall(r'res://([^"\s]+)', source.read_text(encoding='utf-8')):
                copy_dependency(child)
    copy_dependency(REL)
    command = [sys.executable, str(ROOT / '.agents/skills/godot/scripts/debug/lint_project.py'),
               str(scratch), '--path', 'ui/run_end/reference_result/photo_button', '--pretty']
    run = subprocess.run(command, capture_output=True, timeout=30)
    (HERE / variant / 'static_lint.log').write_bytes(run.stdout + run.stderr)
    assert run.returncode == 0, run.stdout.decode(errors='replace')
    result = json.loads(run.stdout)
    reports.append({'variant': variant, 'exit': run.returncode, 'report': result,
                    'scope': 'Prefab and recursive static dependencies only; no engine or full project validation'})
(HERE / 'static_checks.json').write_text(json.dumps(reports, indent=2), encoding='utf-8')
print(json.dumps([{'variant': r['variant'], 'counts': r['report'].get('counts')} for r in reports]))
