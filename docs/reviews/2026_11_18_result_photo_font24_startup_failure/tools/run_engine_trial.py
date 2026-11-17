from pathlib import Path
import hashlib,json,math,os,shutil,subprocess,sys,time
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[3]
MAIN='ui/run_end/reference_result/reference_result.tscn';PREFIX='ui/run_end/reference_result/photo_button'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
assert sys.argv[1:]==['--released-window']
RUN=Path(json.loads((HERE/'active_engine_trial.json').read_text(encoding='utf-8'))['run']);SRC=RUN/'source'
report=json.loads((RUN/'report.json').read_text(encoding='utf-8'));assert report['status']=='prepared_offline_no_engine'
for n,h in report['production_guard'].items():assert hashlib.sha256((ROOT/n).read_bytes()).hexdigest()==h
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1')
for key,folder in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    path=RUN/'isolated'/folder;path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
def persist():(RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def step(name,command,limit,extra=None):
    path=RUN/(name+'.log');local=env.copy();local.update(extra or {});print('START '+name,flush=True)
    with path.open('w',encoding='utf-8') as output:
        proc=subprocess.Popen(command,cwd=SRC,env=local,stdout=output,stderr=subprocess.STDOUT);deadline=time.monotonic()+limit
        while proc.poll() is None:
            time.sleep(.25);log=path.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(x in log for x in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True);proc.wait(timeout=10)
                raise RuntimeError(name+' runtime error/timeout; owned process stopped')
    log=path.read_text(encoding='utf-8',errors='replace')
    errors=[line for line in log.splitlines() if line.startswith('ERROR:') or 'SCRIPT ERROR:' in line or 'SHADER ERROR:' in line]
    report['steps'].append({'name':name,'exit':proc.returncode,'errors':errors});persist()
    assert proc.returncode==0 and not errors,(name,errors)
    print('PASS '+name,flush=True);return log
headless=[ENGINE,'--headless','--path',str(SRC)];scripts=SRC/'.agents/skills/godot/scripts'
def inspect(name,path):
    text=step(name,headless+['--script',str(scripts/'core/dispatcher.gd'),'inspect_scene',json.dumps({'scene_path':'res://'+path})],45)
    return json.loads(next(line for line in text.splitlines() if line.startswith('{')))
def capture(name, normal_only=False):
    out=RUN/name;out.mkdir()
    step(name,[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','1280x720','--script','res://'+PREFIX+'/capture_photo_states.gd'],90,{'LANTERN_RESULT_CAPTURE_DIR':str(out), 'LANTERN_PHOTO_NORMAL_ONLY':'1' if normal_only else '0'})
    data=json.loads((out/'capture_manifest.json').read_text(encoding='utf-8'));assert len(data['captures'])==(2 if normal_only else 8)
    shutil.copyfile(SRC/MAIN,out/'host.tscn');return data
try:
    report['status']='running';persist()
    step('scoped_lint',[sys.executable,str(scripts/'debug/lint_project.py'),str(SRC),'--path','ui/run_end/reference_result','--pretty'],40)
    step('initial_import',headless+['--import'],120)
    imp=SRC/PREFIX/'art/photo_icon.png.import';original=imp.read_bytes();assert b'process/fix_alpha_border=true' in original
    (RUN/'photo_icon_initial.png.import').write_bytes(original)
    imp.write_bytes(original.replace(b'process/fix_alpha_border=true',b'process/fix_alpha_border=false'))
    step('alpha_import',headless+['--import'],60);shutil.copyfile(imp,RUN/'photo_icon_final.png.import')
    step('imported_pixels',[sys.executable,str(HERE.parent/'check_import.py'),str(RUN)],30)
    step('scoped_check',[sys.executable,str(scripts/'debug/validate_project.py'),str(SRC),'--project-subpath','ui/run_end/reference_result','--warnings-as-errors','--timeout','90'],100)
    old=Path(report['baseline_run'])
    baseline=json.loads((old/'baseline/capture_manifest.json').read_text(encoding='utf-8'))
    shutil.copyfile(RUN/'production_host.tscn',SRC/MAIN)
    base_tree=inspect('inspect_baseline',MAIN);assert base_tree['connection_count']==15
    shutil.copyfile(HERE/'proposal/files'/MAIN,SRC/MAIN)
    tree=inspect('inspect_position22',MAIN);assert tree['connections']==base_tree['connections']
    prefab=inspect('inspect_photo_prefab22',PREFIX+'/photo_button.tscn');assert prefab['node_count']==1 and prefab['connection_count']==0
    control=capture('position22',True)
    shutil.copyfile(RUN/'font24.tscn',SRC/PREFIX/'photo_button.tscn')
    tree24=inspect('inspect_font24',MAIN);assert tree24['connections']==base_tree['connections']
    step('font24_lint',[sys.executable,str(scripts/'debug/lint_project.py'),str(SRC),'--path','ui/run_end/reference_result','--pretty'],40)
    step('font24_check',[sys.executable,str(scripts/'debug/validate_project.py'),str(SRC),'--project-subpath','ui/run_end/reference_result','--warnings-as-errors','--timeout','90'],100)
    step('result_tests',[sys.executable,str(scripts/'test/run_tests.py'),str(SRC),'--framework','mini','--tests-dir','ui/run_end/reference_result','--timeout','90','--pretty'],100)
    candidate=capture('font24');checks=[]
    for row in control['captures']:
        assert row['font_size']==22 and row['text_alignment']==0 and row['h_separation']==14
    for row in candidate['captures']:
        assert row['font_size']==24 and row['text_alignment']==0 and row['h_separation']==14
    for row in control['captures']+candidate['captures']:
        folder='position22' if row['font_size']==22 else 'font24'
        prior=next(x for x in baseline['captures'] if x['file']==row['file'])
        for key in ['geometry','slots','overlay_nodes','map_frame_style','actual_progress_sha256','actual_progress_cells','map_viewport','world_fully_inside']:
            assert row[key]==prior[key],(row['file'],key)
        assert row['geometry']['Photo']['rect'][2:]==[236.0,47.0]
        assert row['button_text']=='保存花海图' and row['icon_size']==[49,42] and row['icon_max_width']==37 and row['expand_icon']
        for key in ['mouse_activation_passed','disabled_did_not_activate','keyboard_gamepad_activation_passed','tab_focus_reached_button']:
            if key in row:assert row[key] and prior[key]
        a=np.asarray(Image.open(old/'baseline'/row['file']));b=np.asarray(Image.open(RUN/folder/row['file']));changed=np.any(a!=b,axis=2)
        x,y,w,h=row['geometry']['Photo']['rect'];sx=row['viewport'][0]/1280;sy=row['viewport'][1]/720
        bounds=[math.floor(x*sx),math.floor(y*sy),math.ceil((x+w)*sx),math.ceil((y+h)*sy)]
        allowed=np.zeros(changed.shape,dtype=bool);allowed[bounds[1]:bounds[3],bounds[0]:bounds[2]]=True
        outside=int((changed & ~allowed).sum());assert outside==0,(row['file'],'unexpected pixels outside Photo',outside)
        checks.append({'variant':folder,'file':row['file'],'changed_pixels':int(changed.sum()),'outside_Photo':outside,'geometry_data_input_passed':True})
    for width in [1280,1672]:assert (old/f'baseline/export_photo_{width}.png').read_bytes()==(RUN/f'font24/export_photo_{width}.png').read_bytes()
    report.update(status='position22_control2_font24_states8_technical_pass_pending_visual_review',checks=checks)
except Exception as error:
    report.update(status='failed_stop',failure=repr(error));raise
finally:
    report['production_unchanged']=all(hashlib.sha256((ROOT/n).read_bytes()).hexdigest()==h for n,h in report['production_guard'].items())
    persist();print(json.dumps({'status':report['status'],'engine_window':'released','run':str(RUN)}),flush=True)
