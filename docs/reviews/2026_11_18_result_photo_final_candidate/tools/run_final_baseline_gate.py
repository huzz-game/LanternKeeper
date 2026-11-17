from pathlib import Path
from datetime import datetime, timezone
import hashlib
import json
import math
import os
import shutil
import subprocess
import sys
import time
import numpy as np
from PIL import Image

assert sys.argv[1:] == ['--released-window']
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PLAN = json.loads((HERE/'short_userdata_graceful_plan.json').read_text(encoding='utf-8'))
SOURCE = HERE/'baseline_trial/source'
PREVIOUS = HERE/'engine_trial_d5003362'
BASELINE = HERE.parent/'trial_7f2b56dc/baseline'
RUN = HERE/'final_baseline_gate'
assert not RUN.exists()
assert Path(PLAN['env']['APPDATA']).exists(), 'Reuse successful short profile'
RUN.mkdir()
shutil.copyfile(HERE/'short_userdata_diagnostic_plan.json', RUN/'plan.json')
MAIN = 'ui/run_end/reference_result/reference_result.tscn'
PREFIX = 'ui/run_end/reference_result/photo_button'
assert hashlib.sha256((SOURCE/PREFIX/'photo_button.tscn').read_bytes()).hexdigest() == 'ad0013c7352563d71fa8b5a3773a867d4bfb57922cd4c92620aaddcfa2d6ac63'
old = json.loads((PREVIOUS/'report.json').read_text(encoding='utf-8'))
guard = old['production_guard']
for name, digest in guard.items():
    assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest() == digest
frozen = {p.relative_to(SOURCE).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
          for p in (SOURCE/'ui/run_end/reference_result').rglob('*') if p.is_file()}
env = os.environ.copy()
env.update(PLAN['env'])
for key in ['APPDATA', 'TEMP', 'TMP']:
    Path(env[key]).mkdir(parents=True, exist_ok=True)
report = {'status':'running', 'steps':[], 'production_guard':guard,
          'source_files_before':frozen, 'prior_failure_unchanged':str(PREVIOUS),
          'source_commit':old['source_commit'], 'cache_causality':'Not established by this test'}

def persist():
    (RUN/'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')

def inventory(label):
    base = Path(env['APPDATA'])
    entries = []
    for path in sorted(base.rglob('*')):
        stat = path.stat()
        entries.append({'path':str(path), 'chars':len(str(path)),
            'kind':'directory' if path.is_dir() else 'file',
            'size':stat.st_size if path.is_file() else None,
            'modified_utc':datetime.fromtimestamp(stat.st_mtime, timezone.utc).isoformat(),
            'sha256':hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None})
    (RUN/(label+'.json')).write_text(json.dumps(entries, indent=2), encoding='utf-8')

def step(name, command, timeout, extra=None):
    print('START '+name, flush=True)
    path = RUN/(name+'.log')
    local = env.copy()
    local.update(extra or {})
    start = time.monotonic()
    stopped = None
    with path.open('w', encoding='utf-8') as output:
        proc = subprocess.Popen(command, cwd=SOURCE, env=local, stdout=output, stderr=subprocess.STDOUT)
        while proc.poll() is None:
            time.sleep(.2)
            text = path.read_text(encoding='utf-8', errors='replace')
            if any('SCRIPT ERROR:' in line or 'SHADER ERROR:' in line or line.startswith('ERROR:') for line in text.splitlines()):
                stopped = 'engine_error'
            if time.monotonic()-start > timeout:
                stopped = 'wall_timeout'
            if stopped:
                killed = subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'], capture_output=True)
                (RUN/(name+'_termination.log')).write_bytes(killed.stdout+killed.stderr)
                proc.wait(timeout=10)
                break
    text = path.read_text(encoding='utf-8', errors='replace')
    errors = [line for line in text.splitlines() if line.startswith('ERROR:') or 'SCRIPT ERROR:' in line or 'SHADER ERROR:' in line]
    warnings = [line for line in text.splitlines() if line.startswith('WARNING:')]
    result = {'name':name, 'command':command, 'pid':proc.pid, 'exit':proc.returncode,
              'duration_seconds':time.monotonic()-start, 'terminated_reason':stopped,
              'errors':errors, 'warnings':warnings, 'normal_exit':stopped is None and proc.returncode == 0}
    report['steps'].append(result)
    persist()
    inventory('after_'+name)
    assert stopped is None and proc.returncode == 0 and not errors, result
    print('PASS '+name, flush=True)

try:
    report['scope']='Final baseline-offset candidate; QA separate headless runs may overlap; not performance measurement'
    scripts=SOURCE/'.agents/skills/godot/scripts'
    engine=PLAN['command_both_passes'][0]
    env['GODOT_BIN']=engine
    step('lint',[sys.executable,str(scripts/'debug/lint_project.py'),str(SOURCE),'--path','ui/run_end/reference_result','--pretty'],30)
    step('validate',[sys.executable,str(scripts/'debug/validate_project.py'),str(SOURCE),'--project-subpath','ui/run_end/reference_result','--warnings-as-errors','--timeout','90'],100)
    for label,scene in [('host',MAIN),('prefab',PREFIX+'/photo_button.tscn')]:
        step('inspect_'+label,[engine,'--headless','--path',str(SOURCE),'--script',str(scripts/'core/dispatcher.gd'),'inspect_scene',json.dumps({'scene_path':'res://'+scene})],45)
    host=json.loads(next(line for line in (RUN/'inspect_host.log').read_text(encoding='utf-8').splitlines() if line.startswith('{')))
    baseline_tree=json.loads(next(line for line in (PREVIOUS/'inspect_baseline.log').read_text(encoding='utf-8').splitlines() if line.startswith('{')))
    assert host['connections']==baseline_tree['connections'] and host['connection_count']==15
    prefab=json.loads(next(line for line in (RUN/'inspect_prefab.log').read_text(encoding='utf-8').splitlines() if line.startswith('{')))
    assert prefab['node_count']==1 and prefab['connection_count']==0
    step('tests',[sys.executable,str(scripts/'test/run_tests.py'),str(SOURCE),'--framework','mini','--tests-dir','ui/run_end/reference_result','--timeout','90','--pretty'],100)
    captures = RUN/'full_font24'
    captures.mkdir()
    command = [PLAN['command_both_passes'][0], '--path', str(SOURCE),
               '--audio-driver', 'Dummy', '--rendering-driver', 'opengl3_angle',
               '--resolution', '1280x720', '--script', 'res://'+PREFIX+'/capture_photo_states.gd']
    step('full_font24', command, 90, {'LANTERN_RESULT_CAPTURE_DIR':str(captures),
                                    'LANTERN_PHOTO_NORMAL_ONLY':'0','LANTERN_PHOTO_WIDTH':''})
    data = json.loads((captures/'capture_manifest.json').read_text(encoding='utf-8'))
    baseline = json.loads((BASELINE/'capture_manifest.json').read_text(encoding='utf-8'))
    assert len(data['captures']) == 8
    shutil.copyfile(SOURCE/MAIN, captures/'host.tscn')
    checks = []
    for row in data['captures']:
        prior = next(x for x in baseline['captures'] if x['file'] == row['file'])
        for key in ['geometry', 'slots', 'overlay_nodes', 'map_frame_style', 'actual_progress_sha256',
                    'actual_progress_cells', 'map_viewport', 'world_fully_inside']:
            assert row[key] == prior[key], (row['file'], key)
        assert row['geometry']['Photo']['rect'][2:] == [236.0,47.0]
        assert row['font_baseline_offset']==-0.075 and row['font_resource'].endswith('/photo_font.tres')
        assert row['font_size'] == 24 and row['h_separation'] == 14 and row['text_alignment'] == 0
        assert row['button_text'] == '保存花海图' and row['icon_size'] == [49,42]
        assert row['icon_max_width'] == 37 and row['expand_icon']
        for key in ['mouse_activation_passed', 'disabled_did_not_activate',
                    'keyboard_gamepad_activation_passed', 'tab_focus_reached_button']:
            if key in row:
                assert row[key] and prior[key]
        before = np.asarray(Image.open(BASELINE/row['file']))
        after = np.asarray(Image.open(captures/row['file']))
        changed = np.any(before != after, axis=2)
        x,y,w,h = row['geometry']['Photo']['rect']
        sx,sy = row['viewport'][0]/1280,row['viewport'][1]/720
        bounds = [math.floor(x*sx),math.floor(y*sy),math.ceil((x+w)*sx),math.ceil((y+h)*sy)]
        allowed = np.zeros(changed.shape,dtype=bool)
        allowed[bounds[1]:bounds[3],bounds[0]:bounds[2]] = True
        outside = int((changed & ~allowed).sum())
        assert outside == 0, (row['file'], 'outside_Photo', outside)
        checks.append({'file':row['file'], 'outside_Photo':outside,
                       'changed_pixels':int(changed.sum()), 'geometry_data_input_passed':True})
    for width in [1280,1672]:
        assert (BASELINE/f'export_photo_{width}.png').read_bytes() == (captures/f'export_photo_{width}.png').read_bytes()
    report.update(status='full_eight_state_technical_pass_pending_visual_review', checks=checks)
except Exception as error:
    report.update(status='failed_stop', failure=repr(error))
    raise
finally:
    report['source_files_after'] = {rel:hashlib.sha256((SOURCE/rel).read_bytes()).hexdigest() for rel in frozen}
    report['frozen_source_unchanged'] = report['source_files_after'] == frozen
    report['production_unchanged'] = all(hashlib.sha256((ROOT/name).read_bytes()).hexdigest() == digest for name,digest in guard.items())
    report['engine_window'] = 'released'
    persist()
    print(json.dumps({'status':report['status'],'engine_window':'released','run':str(RUN)}),flush=True)
