"""Single-variable diagnostic retry. Preparation is offline; engine needs explicit flag."""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess, sys, time, uuid

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
OLD=HERE/'runtime_5309fa68'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
PREFIX='ui/run_end/reference_result/frame_candidate'
parser=argparse.ArgumentParser()
parser.add_argument('--prepare',action='store_true')
parser.add_argument('--released-window',action='store_true')
args=parser.parse_args()
if not args.prepare and not args.released_window:
    print('PLAN ONLY: --prepare clones failed source offline; --released-window imports 8 changed reference settings, checks caches, repeats identical swatch.')
    raise SystemExit(0)

if args.prepare:
    RUN=HERE/('retry_'+uuid.uuid4().hex[:8]);SRC=RUN/'source'
    shutil.copytree(OLD/'source',SRC)
    changes=[]
    for name in ['top_left','top_right','bottom_left','bottom_right','top','bottom','left','right']:
        relative=f'{PREFIX}/art/{name}_cutout.png.import'
        p=SRC/relative;data=p.read_bytes();assert data.count(b'process/fix_alpha_border=true')==1
        changed=data.replace(b'process/fix_alpha_border=true',b'process/fix_alpha_border=false')
        p.write_bytes(changed)
        changes.append({'file':relative,'before':hashlib.sha256(data).hexdigest(),'after':hashlib.sha256(changed).hexdigest()})
    expected={x['file'] for x in changes};differences=[];source_hashes={}
    for p in (OLD/'source').rglob('*'):
        if p.is_file() and '.godot' not in p.relative_to(OLD/'source').parts:
            relative=p.relative_to(OLD/'source').as_posix();other=SRC/relative
            if p.read_bytes()!=other.read_bytes():differences.append(relative)
            source_hashes[relative]=hashlib.sha256(other.read_bytes()).hexdigest()
    assert set(differences)==expected
    previous=json.loads((OLD/'report.json').read_text())
    report={'status':'prepared_offline_no_engine','source':str(SRC),'prior_failed_run':str(OLD),
        'freeze':previous['freeze'],'thresholds':previous['thresholds'],'source_changes':changes,
        'all_other_source_files_identical':True,'source_hashes':source_hashes,'steps':[]}
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (HERE/'active_retry.json').write_text(json.dumps({'run':str(RUN)},indent=2),encoding='utf-8')
    print(json.dumps({'status':report['status'],'run':str(RUN),'changes':len(changes)}))
    if not args.released_window:raise SystemExit(0)
else:
    RUN=Path(json.loads((HERE/'active_retry.json').read_text())['run']);SRC=RUN/'source'
    report=json.loads((RUN/'report.json').read_text())
    assert report['status']=='prepared_offline_no_engine'

for relative,digest in report['source_hashes'].items():
    assert hashlib.sha256((SRC/relative).read_bytes()).hexdigest()==digest,relative
owned=json.loads((OLD/'report.json').read_text())['source_hashes']
before={name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in owned}
assert before==owned
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1',LANTERN_FRAME_OUTPUT=str(RUN))
for key,folder in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    p=RUN/'isolated'/folder;p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
def persist():
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def step(name,command,limit):
    log=RUN/(name+'.log');print('START '+name,flush=True)
    with log.open('w',encoding='utf-8') as output:
        process=subprocess.Popen(command,cwd=SRC,env=env,stdout=output,stderr=subprocess.STDOUT)
        deadline=time.monotonic()+limit
        while process.poll() is None:
            time.sleep(0.25);text=log.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(x in text for x in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],capture_output=True)
                process.wait(timeout=10);raise RuntimeError(name+' error/timeout; own process stopped')
    text=log.read_text(encoding='utf-8',errors='replace')
    bad=[line for line in text.splitlines() if line.startswith('ERROR:') or 'SCRIPT ERROR:' in line or 'SHADER ERROR:' in line]
    report['steps'].append({'name':name,'exit':process.returncode,'diagnostic_errors':bad});persist()
    if process.returncode or bad:raise RuntimeError(name+' failed; stop, no result captures')
    print('PASS '+name,flush=True)
try:
    report['status']='running';persist()
    step('import',[ENGINE,'--headless','--path',str(SRC),'--import'],120)
    step('cache_pixels',[sys.executable,str(HERE/'check_import_pixels.py'),str(RUN),'--strict'],30)
    step('swatch',[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','640x360','--script','res://'+PREFIX+'/swatch_capture.gd'],45)
    step('audit',[sys.executable,str(HERE/'audit_swatch.py'),str(RUN)],30)
    report['status']='swatch_passed_ready_for_12_frame_phase'
except Exception as error:
    report.update(status='failed_stop_no_result_capture',failure=str(error));raise
finally:
    report['production_owned_unchanged']=before=={name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in owned}
    persist();print(json.dumps({'status':report['status'],'run':str(RUN)}),flush=True)
