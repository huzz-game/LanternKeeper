from pathlib import Path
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
OLD = HERE/'engine_trial_d5003362'
BASELINE = HERE.parent/'trial_7f2b56dc/baseline'
RUN = HERE/'baseline_trial'
SOURCE = RUN/'source'
PREFIX = 'ui/run_end/reference_result/photo_button'
assert not RUN.exists()
RUN.mkdir()
shutil.copytree(OLD/'source', SOURCE)
candidate = HERE/'proposal_font24_baseline/files'/PREFIX/'photo_button.tscn'
shutil.copyfile(candidate, SOURCE/PREFIX/'photo_button.tscn')
shutil.copyfile(candidate.parent/'photo_font.tres', SOURCE/PREFIX/'photo_font.tres')
probe = (OLD/'source'/PREFIX/'capture_photo_states.gd').read_text(encoding='utf-8')
needle = '\t\troot.size = viewport_size'
assert probe.count(needle) == 1
probe = probe.replace(needle,
    '\t\tvar requested_width: String = OS.get_environment("LANTERN_PHOTO_WIDTH")\n'
    '\t\tif not requested_width.is_empty() and viewport_size.x != requested_width.to_int():\n'
    '\t\t\tcontinue\n'+needle)
needle = '\t\t\tassert(photo.get_global_rect().size == Vector2(236.0, 47.0))'
assert probe.count(needle) == 1
probe = probe.replace(needle,
    '\t\t\tprint("PHOTO_GEOMETRY ", photo.get_global_rect(), " minimum=", '
    'photo.get_combined_minimum_size())\n'+needle)
(SOURCE/PREFIX/'capture_photo_states.gd').write_text(probe,encoding='utf-8',newline='\n')
(RUN/'capture_photo_states.gd').write_text(probe,encoding='utf-8',newline='\n')
shutil.copyfile(candidate,RUN/'photo_button.tscn')
report = {'status':'running','production_guard':json.loads((OLD/'report.json').read_text(encoding='utf-8'))['production_guard'],
          'source_scene_sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),
          'scope':'Full result page font24 margin6 normal state at1672 only; no input/export claim'}
for name,digest in report['production_guard'].items():
    assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest() == digest
env = os.environ.copy()
env.update(json.loads((HERE/'short_userdata_graceful_plan.json').read_text(encoding='utf-8'))['env'])
output = RUN/'normal1672'
output.mkdir()
env.update(LANTERN_RESULT_CAPTURE_DIR=str(output),LANTERN_PHOTO_NORMAL_ONLY='1',LANTERN_PHOTO_WIDTH='1672')
engine = 'D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
command = [engine,'--path',str(SOURCE),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
           '--resolution','1280x720','--script','res://'+PREFIX+'/capture_photo_states.gd']
try:
    lint = subprocess.run([sys.executable,str(SOURCE/'.agents/skills/godot/scripts/debug/lint_project.py'),
                           str(SOURCE),'--path','ui/run_end/reference_result','--pretty'],capture_output=True,timeout=30)
    (RUN/'lint.log').write_bytes(lint.stdout+lint.stderr)
    assert lint.returncode == 0
    start = time.monotonic()
    stopped = None
    print('START baseline_normal1672',flush=True)
    with (RUN/'capture.log').open('w',encoding='utf-8') as log_file:
        proc = subprocess.Popen(command,cwd=SOURCE,env=env,stdout=log_file,stderr=subprocess.STDOUT)
        while proc.poll() is None:
            time.sleep(.2)
            log = (RUN/'capture.log').read_text(encoding='utf-8',errors='replace')
            if any(line.startswith('ERROR:') or 'SCRIPT ERROR:' in line or 'SHADER ERROR:' in line for line in log.splitlines()):
                stopped = 'engine_error'
            if time.monotonic()-start > 60:
                stopped = 'timeout'
            if stopped:
                killed = subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True)
                (RUN/'termination.log').write_bytes(killed.stdout+killed.stderr)
                proc.wait(timeout=10)
                break
    log = (RUN/'capture.log').read_text(encoding='utf-8',errors='replace')
    report.update(command=command,exit=proc.returncode,stop_reason=stopped,duration=time.monotonic()-start)
    assert not stopped and proc.returncode == 0
    assert not any(line.startswith('ERROR:') or 'SCRIPT ERROR:' in line for line in log.splitlines())
    data = json.loads((output/'capture_manifest.json').read_text(encoding='utf-8'))
    assert len(data['captures']) == 1
    row = data['captures'][0]
    prior = next(x for x in json.loads((BASELINE/'capture_manifest.json').read_text(encoding='utf-8'))['captures'] if x['file']==row['file'])
    for key in ['geometry','slots','overlay_nodes','map_frame_style','actual_progress_sha256','actual_progress_cells','map_viewport','world_fully_inside']:
        assert row[key] == prior[key],key
    before = np.asarray(Image.open(BASELINE/row['file']))
    after = np.asarray(Image.open(output/row['file']))
    changed = np.any(before != after,axis=2)
    x,y,w,h = row['geometry']['Photo']['rect']
    sx,sy = row['viewport'][0]/1280,row['viewport'][1]/720
    bounds = [math.floor(x*sx),math.floor(y*sy),math.ceil((x+w)*sx),math.ceil((y+h)*sy)]
    allowed = np.zeros(changed.shape,dtype=bool)
    allowed[bounds[1]:bounds[3],bounds[0]:bounds[2]] = True
    outside = int((changed&~allowed).sum())
    assert outside == 0
    report.update(status='normal1672_geometry_data_pixel_gate_passed_pending_visual_review',outside_Photo=outside,
                  photo_rect=row['geometry']['Photo']['rect'])
except Exception as error:
    report.update(status='failed_stop',failure=repr(error))
    raise
finally:
    report['production_unchanged'] = all(hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==digest for name,digest in report['production_guard'].items())
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps({'status':report['status'],'run':str(RUN)}),flush=True)
