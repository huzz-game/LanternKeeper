from pathlib import Path
import json, os, sys

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'tools'))
from release_gate import run_check, isolated_environment, tree_manifest

GODOT = Path('D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe')
workspace = json.loads((OUT / 'workspace.json').read_text())
result = {'ok': False, 'checks': [], 'production_changed': False}
try:
    for variant in ['baseline', 'candidate']:
        root = Path(workspace[variant])
        (root / 'tools/flower_cache_capture.gd').write_bytes((OUT / 'capture.gd').read_bytes())
        report = OUT / variant
        report.mkdir(exist_ok=True)
        env = isolated_environment(Path(workspace['workspace']) / (variant + '_user'), GODOT)
        skill = root / '.agents/skills/godot/scripts'
        run_check('lint', [sys.executable, '-X', 'utf8', str(skill / 'debug/lint_project.py'), str(root)], env, root, report, timeout=30)
        run_check('import', [str(GODOT), '--headless', '--path', str(root), '--import'], env, root, report, timeout=120, structured=False)
        if variant == 'candidate':
            run_check('validate', [sys.executable, '-X', 'utf8', str(skill / 'debug/validate_project.py'), str(root), '--warnings-as-errors'], env, root, report, timeout=120)
            run_check('tests', [sys.executable, '-X', 'utf8', str(skill / 'test/run_tests.py'), str(root)], env, root, report, timeout=120)
            run_check('main', [sys.executable, '-X', 'utf8', str(skill / 'debug/run_project.py'), str(root), '--quit-after', '300', '--timeout', '90'], env, root, report, timeout=100)
        for width, height in [(1280, 720), (1920, 1080)]:
            captures = report / f'{width}x{height}'
            capture_env = dict(env, FLOWER_CAPTURE_OUT=str(captures))
            run_check(f'capture_{width}', [str(GODOT), '--path', str(root), '--resolution', f'{width}x{height}', '--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3_angle', '--audio-driver', 'Dummy', '--script', 'res://tools/flower_cache_capture.gd'], capture_env, root, report, timeout=60, structured=False)
        (report / 'source_manifest.json').write_bytes((json.dumps(tree_manifest(root), indent=2)+'\n').encode())
        result['checks'].append({'variant': variant, 'ok': True})
    result['ok'] = True
finally:
    (OUT / 'validation.json').write_bytes((json.dumps(result, indent=2)+'\n').encode())
    print(json.dumps(result))
