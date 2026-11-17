"""Static byte/source-contract checks only. No Godot or diagnostic execution."""
from pathlib import Path
import ast
import hashlib
import json
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
TARGETS = ["components/world_mover/world_mover.gd", "entities/enemies/shadows/shadow_enemy.gd",
           "entities/player/ah_ying/lantern_hero.gd", "game/night/night_world.gd"]
PROBE = "core/utils/movement_diagnostics.gd"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def original_body(text):
    text = re.sub(r'^# DIAGNOSTIC_BEGIN\nconst MOVE_DIAG:.*?^# DIAGNOSTIC_END\n\n',
                  '', text, flags=re.M | re.S)
    text = re.sub(r'^[\t ]*# DIAGNOSTIC_BEGIN\n.*?^[\t ]*# DIAGNOSTIC_END\n',
                  '', text, flags=re.M | re.S)
    text = text.replace('motion: Vector2, _diagnostic_actor: int = 2', 'motion: Vector2')
    text = text.replace('effective_radius(_diagnostic_source: int = 7)', 'effective_radius()')
    text = re.sub(r'effective_radius\([0-6]\)', 'effective_radius()', text)
    return text.replace('+ knockback * delta, 0)', '+ knockback * delta)') \
        .replace('mover.resolve_motion(bounded, 1)', 'mover.resolve_motion(bounded)')


def main():
    source = read(ROOT / 'source_inventory.json')
    summary = {}
    for variant in ('baseline', 'count_only', 'timed'):
        root = ROOT / 'projects' / variant
        frozen = read(ROOT / (variant + '_manifest.json'))
        files = {p.relative_to(root).as_posix(): p for p in root.rglob('*') if p.is_file()}
        assert set(files) == set(frozen) == set(source) | {PROBE}
        changed = []
        for name, path in files.items():
            assert sha(path) == frozen[name]['sha256'], name
            if name in source and sha(path) != source[name]['sha256']:
                changed.append(name)
        assert sorted(changed) == ([] if variant == 'baseline' else sorted(TARGETS))
        for name in TARGETS:
            if variant == 'baseline':
                continue
            text = (root / name).read_text(encoding='utf-8')
            assert original_body(text).encode() == (ROOT / 'projects/baseline' / name).read_bytes(), name
            assert (ROOT / 'projects/count_only' / name).read_bytes() == \
                (ROOT / 'projects/timed' / name).read_bytes()
        helper = (root / PROBE).read_text(encoding='utf-8')
        assert helper.count('Time.get_ticks_usec()') == (2 if variant == 'timed' else 0)
        assert not (root / '.godot').exists()
        result = subprocess.run([sys.executable, '-X', 'utf8',
            str(REPO / '.agents/skills/godot/scripts/debug/lint_project.py'), str(root), '--pretty'],
            capture_output=True, text=True, encoding='utf-8', timeout=30)
        (ROOT / (variant + '_lint.json')).write_bytes(result.stdout.encode('utf-8'))
        lint = json.loads(result.stdout)
        assert result.returncode == 0 and lint['counts']['errors'] == 0 and lint['counts']['warnings'] == 0
        summary[variant] = {'files': len(files), 'changed_original_files': changed,
                            'new_script': PROBE, 'runtime_body_reconstruction': True,
                            'lint': lint['counts'], 'span_clock_calls': helper.count('Time.get_ticks_usec()')}
    counter = (ROOT / 'projects/count_only' / PROBE).read_text(encoding='utf-8')
    timed = (ROOT / 'projects/timed' / PROBE).read_text(encoding='utf-8')
    timed = timed.replace('MODE: String = "timed"', 'MODE: String = "count_only"') \
        .replace('return Time.get_ticks_usec() if enabled else 0', 'return 0') \
        .replace('\tspan_usec[index] += Time.get_ticks_usec() - _started\n', '')
    assert counter == timed, 'Count/timed differ beyond mode and timestamps'
    observer = ROOT / 'observer/diagnostic_profile.gd'
    assert b'\r' not in observer.read_bytes() and not observer.read_bytes().startswith(b'\xef\xbb\xbf')
    assert 'Probe requires an exported release executable' not in observer.read_text(encoding='utf-8')
    frozen_root = REPO / 'build/enemy_uniform_cache_candidate/release_bundle'
    spec = read(frozen_root / 'profile_spec.json')
    for name, digest in spec['tools'].items():
        assert sha(REPO / name) == digest
    for name, digest in spec['bundle_files'].items():
        assert sha(frozen_root / name) == digest
    for name in TARGETS:
        assert sha(REPO / name) == source[name]['sha256'], 'Production target changed'
    for path in ROOT.glob('*.py'):
        ast.parse(path.read_text(encoding='utf-8'))
    result = {'ok': True, 'variants': summary, 'counter_timed_only_clock_diff': True,
              'frozen_formal_bundle_unchanged': True, 'production_targets_unchanged': True,
              'engine_started': False, 'engine_parse_validated': False,
              'pending': ['observer engine parse and scene inspection', 'runtime behavioral equivalence',
                          'assigned diagnostic window; run schedule is only a proposal']}
    (ROOT / 'offline_audit.json').write_bytes((json.dumps(result, indent=2) + '\n').encode('utf-8'))
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
