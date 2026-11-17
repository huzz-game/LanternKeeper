from pathlib import Path
import json, os, subprocess, sys, hashlib

OUT = Path(__file__).resolve().parent
SRC = Path(json.loads((OUT / 'source.json').read_text(encoding='utf-8'))['path'])
ENGINE = 'D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
env = os.environ.copy()
env['GODOT_BIN'] = ENGINE
env['PYTHONUTF8'] = '1'
for key, name in [('APPDATA', 'roaming'), ('TEMP', 'temp'), ('TMP', 'temp')]:
    dest = OUT / 'isolated' / name
    dest.mkdir(parents=True, exist_ok=True)
    env[key] = str(dest)
mode = sys.argv[1]
target = OUT / (sys.argv[2] if len(sys.argv) > 2 else mode)
target.mkdir(exist_ok=True)
env['LANTERN_RESULT_CAPTURE_DIR'] = str(target)
base = [ENGINE, '--headless', '--path', str(SRC)]
dispatcher = str(SRC / '.agents/skills/godot/scripts/core/dispatcher.gd')
commands = {
    'capture': [ENGINE, '--path', str(SRC), '--audio-driver', 'Dummy',
                '--rendering-driver', 'opengl3_angle', '--resolution', '1280x720',
                '--script', 'res://ui/run_end/reference_result/capture.gd'],
    'import': base + ['--import'],
    'inspect': base + ['--script', dispatcher, 'inspect_scene', json.dumps({
        'scene_path': 'res://ui/run_end/reference_result/reference_result.tscn'})],
    'tests': [sys.executable, '-X', 'utf8', '.agents/skills/godot/scripts/test/run_tests.py',
              '.', '--framework', 'mini', '--tests-dir', 'ui/run_end/reference_result',
              '--strict', '--timeout', '75'],
    'validate': [sys.executable, '-X', 'utf8', '.agents/skills/godot/scripts/debug/validate_project.py',
                 '.', '--warnings-as-errors', '--timeout', '90'],
    'run': [sys.executable, '-X', 'utf8', '.agents/skills/godot/scripts/debug/run_project.py',
            '.', 'res://ui/run_end/reference_result/reference_result.tscn',
            '--quit-after', '60', '--timeout', '60'],
    'smoke': [sys.executable, '-X', 'utf8', '.agents/skills/godot/scripts/debug/smoke_scenes.py',
              '.', '--scenes', 'res://ui/run_end/reference_result/reference_result.tscn',
              '--seconds', '2', '--fuzz', '--fuzz-mouse', '--warnings-as-errors',
              '--timeout', '45', '--jobs', '1'],
}
command = (base + ['--script', dispatcher, sys.argv[3], Path(sys.argv[4]).read_text(encoding='utf-8')]
           if mode == 'op' else commands[mode])
def hashes():
    return {str(p.relative_to(SRC)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in SRC.rglob('*') if p.is_file() and '.godot' not in p.parts
            and 'build' not in p.parts and p.suffix in ('.gd', '.tscn', '.tres', '.png', '.ttf', '.gdshader')}
before = hashes() if mode == 'capture' else {}
log = target / (mode + '.log')
with log.open('w', encoding='utf-8') as output:
    result = subprocess.run(command, cwd=SRC, env=env, stdout=output,
                            stderr=subprocess.STDOUT, timeout=120)
text = log.read_text(encoding='utf-8', errors='replace')
if mode == 'capture':
    after = hashes()
    (target / 'source_hashes.json').write_text(json.dumps({'before': before,
        'after': after, 'stable': before == after}, indent=2), encoding='utf-8')
print(text[-2500:])
print('exit', result.returncode, 'log', log)
raise SystemExit(result.returncode)
