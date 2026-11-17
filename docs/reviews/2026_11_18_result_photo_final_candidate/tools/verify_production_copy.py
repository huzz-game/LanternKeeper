from pathlib import Path
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import time
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
ARCHIVE = ROOT/'docs/reviews/2026_11_18_result_photo_final_candidate'
OUT = ARCHIVE/'production_checks'
assert not OUT.exists()
OUT.mkdir()
manifest = json.loads((ARCHIVE/'production_manifest.json').read_text(encoding='utf-8'))
engine = 'D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
env = os.environ.copy()
env.update(GODOT_BIN=engine,PYTHONUTF8='1',APPDATA=str(ROOT/'build/p24prod/roaming'),
           TEMP=str(ROOT/'build/p24prod/temp'),TMP=str(ROOT/'build/p24prod/temp'))
for key in ['APPDATA','TEMP','TMP']:
    Path(env[key]).mkdir(parents=True,exist_ok=True)
results = []
def step(name,command,limit):
    print('START '+name,flush=True)
    path = OUT/(name+'.log')
    stopped = False
    with path.open('w',encoding='utf-8') as output:
        proc = subprocess.Popen(command,cwd=ROOT,env=env,stdout=output,stderr=subprocess.STDOUT)
        start = time.monotonic()
        while proc.poll() is None:
            time.sleep(.2)
            log = path.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()-start>limit or any(line.startswith('ERROR:') or 'SCRIPT ERROR:' in line for line in log.splitlines()):
                subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True)
                proc.wait(timeout=10)
                stopped = True
                break
    log = path.read_text(encoding='utf-8',errors='replace')
    errors = [line for line in log.splitlines() if line.startswith('ERROR:') or 'SCRIPT ERROR:' in line]
    results.append({'name':name,'exit':proc.returncode,'stopped':stopped,'errors':errors})
    assert not stopped and proc.returncode==0 and not errors,results[-1]
    print('PASS '+name,flush=True)
    return log
try:
    scripts = ROOT/'.agents/skills/godot/scripts'
    step('lint',[sys.executable,str(scripts/'debug/lint_project.py'),str(ROOT),'--path','ui/run_end/reference_result','--pretty'],30)
    step('source_import',[engine,'--headless','--path',str(ROOT),'--import'],120)
    for label,scene in [('host','ui/run_end/reference_result/reference_result.tscn'),
                        ('prefab','ui/run_end/reference_result/photo_button/photo_button.tscn')]:
        log = step('inspect_'+label,[engine,'--headless','--path',str(ROOT),'--script',str(scripts/'core/dispatcher.gd'),
                                    'inspect_scene',json.dumps({'scene_path':'res://'+scene})],45)
        actual = json.loads(next(line for line in log.splitlines() if line.startswith('{')))
        prior_log = (ARCHIVE/f'raw/inspect_{label}.log').read_text(encoding='utf-8')
        prior = json.loads(next(line for line in prior_log.splitlines() if line.startswith('{')))
        assert actual == prior,(label,'source scene inspection differs from tested candidate')
    for name,entry in manifest['production_files'].items():
        assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==entry['after_sha256'],name
    asset = ROOT/'ui/run_end/reference_result/photo_button/art/photo_icon.png'
    sidecar = asset.with_suffix('.png.import').read_text(encoding='utf-8')
    assert 'process/fix_alpha_border=false' in sidecar
    cache = ROOT/re.search(r'^path="res://([^"]+)"',sidecar,re.M).group(1)
    raw = cache.read_bytes()
    offset = raw.index(b'RIFF')
    length = int.from_bytes(raw[offset+4:offset+8],'little')+8
    decoded = Image.open(io.BytesIO(raw[offset:offset+length])).convert('RGBA')
    assert np.array_equal(np.array(decoded),np.array(Image.open(asset).convert('RGBA')))
    results.append({'name':'source_imported_RGBA','full_RGBA_exact':True,'changed_pixels':0})
    status = 'source_import_inspect_and_exact_tested_bytes_passed'
except Exception as error:
    status = 'failed_stop'
    results.append({'failure':repr(error)})
    raise
finally:
    (OUT/'report.json').write_text(json.dumps({'status':status,'steps':results},indent=2),encoding='utf-8')
    print(json.dumps({'status':status,'engine_window':'released'}),flush=True)
