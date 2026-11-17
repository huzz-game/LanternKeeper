from pathlib import Path
import argparse,hashlib,json,os,subprocess,sys,shutil,time

OUT=Path(__file__).resolve().parent
ROOT=OUT.parents[2]
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
parser=argparse.ArgumentParser(description='Sequential production gate; defaults to dry plan')
parser.add_argument('--released-window',action='store_true',help='Use only after coordinator explicitly releases the engine window')
parser.add_argument('--probe-only',action='store_true',help='Resume only the corrected probe after six earlier production checks passed')
args=parser.parse_args()
DEST=OUT/'production_gate'
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1')
for key,suffix in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    env[key]=str(DEST/'isolated'/suffix)
env['LANTERN_RESULT_PRODUCTION_PROBE_DIR']=str(DEST/'probe')
python=[sys.executable,'-X','utf8']
base=[ENGINE,'--headless','--path',str(ROOT)]
steps=[
 ('lint',python+['.agents/skills/godot/scripts/debug/lint_project.py','.','--pretty'],30),
 ('import',base+['--import'],120),
 ('validate',python+['.agents/skills/godot/scripts/debug/validate_project.py','.',
                   '--warnings-as-errors','--timeout','90'],110),
 ('tests',python+['.agents/skills/godot/scripts/test/run_tests.py','.',
                '--framework','mini','--tests-dir','ui/run_end/reference_result','--strict','--timeout','75'],90),
 ('run',python+['.agents/skills/godot/scripts/debug/run_project.py','.',
              'res://ui/run_end/reference_result/reference_result.tscn','--quit-after','60','--timeout','45'],60),
 ('smoke',python+['.agents/skills/godot/scripts/debug/smoke_scenes.py','.',
                 '--scenes','res://ui/run_end/reference_result/reference_result.tscn','--seconds','2',
                 '--fuzz','--fuzz-mouse','--warnings-as-errors','--timeout','45','--jobs','1'],60),
 ('probe',[ENGINE,'--path',str(ROOT),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
           '--resolution','1280x720','--script',str(OUT/'production_probe.gd')],90)]
if args.probe_only:
    steps=steps[-1:]
if not args.released_window:
    print(json.dumps({'status':'plan_only_no_engine_started','steps':[{'name':n,'timeout':t,'command':c}
        for n,c,t in steps]},indent=2));raise SystemExit(0)

manifest=json.loads((OUT/'production_backfill.json').read_text(encoding='utf-8'))
def owned_hashes():
    hashes={}
    for entry in manifest['files']:
        p=ROOT/entry['file'];digest=hashlib.sha256(p.read_bytes()).hexdigest()
        if digest!=entry['sha256']:raise RuntimeError('Approved source changed: '+entry['file'])
        hashes[entry['file']]=digest
    return hashes
before=owned_hashes()
for directory in [DEST,DEST/'probe',DEST/'isolated/roaming',DEST/'isolated/temp']:
    directory.mkdir(parents=True,exist_ok=True)
report={'status':'running','production_head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        'source_hashes':before,'source_base':'cca4dee plus approved local changes; not original cca4dee natural-chain evidence',
        'steps':[],'committed':False}
if args.probe_only:
    previous=json.loads((DEST/'gate_report.json').read_text(encoding='utf-8'))
    passed=[r for r in previous['steps'] if r['step']!='probe']
    assert [r['step'] for r in passed]==['lint','import','validate','tests','run','smoke']
    assert all(r['exit']==0 and not r['diagnostic_errors'] for r in passed)
    assert previous['source_hashes']==before
    if not (DEST/'gate_report_failed_probe.json').exists():
        shutil.copy2(DEST/'gate_report.json',DEST/'gate_report_failed_probe.json')
        shutil.copy2(DEST/'probe.log',DEST/'probe_failed_preload.log')
    report['steps']=passed
    report['historical_failure']='probe_failed_preload.log: early main-scene preload before autoload registration; diagnostic script corrected only'
def persist():
    (DEST/'gate_report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
persist()
for name,command,timeout in steps:
    logfile=DEST/(name+'.log')
    print('START',name,flush=True)
    try:
        with logfile.open('w',encoding='utf-8') as output:
            process=subprocess.Popen(command,cwd=ROOT,env=env,stdout=output,stderr=subprocess.STDOUT)
            deadline=time.monotonic()+timeout
            while process.poll() is None:
                time.sleep(0.25)
                current=logfile.read_text(encoding='utf-8',errors='replace')
                runtime_error=(name=='probe' and ('SCRIPT ERROR:' in current or '\nERROR:' in current))
                if runtime_error or time.monotonic()>deadline:
                    subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],capture_output=True)
                    process.wait(timeout=10)
                    raise RuntimeError(name+(' runtime error' if runtime_error else ' timed out'))
            returncode=process.returncode
        text=logfile.read_text(encoding='utf-8',errors='replace')
        bad=[line for line in text.splitlines() if 'SCRIPT ERROR:' in line or 'SHADER ERROR:' in line
             or line.startswith('ERROR:')]
        record={'step':name,'exit':returncode,'diagnostic_errors':bad,'log':str(logfile)}
        report['steps'].append(record);persist()
        if returncode or bad:raise RuntimeError(name+' failed; diagnostics retained')
    except Exception as error:
        report.update(status='failed',failure=str(error));persist();raise
    print('PASS',name,flush=True)
report['source_unchanged']=owned_hashes()==before
uid=ROOT/'ui/run_end/reference_result/map_display_clip.gdshader.uid'
if uid.exists():report['generated_shader_uid']={'file':uid.relative_to(ROOT).as_posix(),
    'text':uid.read_text(encoding='utf-8').strip(),'sha256':hashlib.sha256(uid.read_bytes()).hexdigest()}
report['status']='engine_checks_passed_pending_offline_probe_review'
persist()
print('ENGINE WINDOW RELEASED: no further engine work in this script; inspect probe before commit',flush=True)
