from pathlib import Path
import hashlib,json,os,subprocess,sys,time
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
MAIN='ui/run_end/reference_result/reference_result.tscn';PREFIX='ui/run_end/reference_result/map_frame'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
assert sys.argv[1:]==['--released-window'],'Explicit root engine release required'
RUN=Path(json.loads((HERE/'active_integration.json').read_text(encoding='utf-8'))['run']);SRC=RUN/'source'
report=json.loads((RUN/'report.json').read_text(encoding='utf-8'));assert report['status']=='prepared_offline_no_engine'
eq=Path(json.loads((HERE/'active_equivalence.json').read_text(encoding='utf-8'))['run'])
assert json.loads((eq/'report.json').read_text(encoding='utf-8'))['status']=='four_selected_frames_exact_pending_current_production_gates'
for name,digest in report['production_guard'].items():assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==digest,name
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1')
for key,name in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    path=RUN/'isolated'/name;path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
def persist():(RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def step(name,command,limit,extra=None):
    log=RUN/(name+'.log');e=env.copy();e.update(extra or {});print('START '+name,flush=True)
    with log.open('w',encoding='utf-8') as output:
        proc=subprocess.Popen(command,cwd=SRC,env=e,stdout=output,stderr=subprocess.STDOUT);deadline=time.monotonic()+limit
        while proc.poll() is None:
            time.sleep(.25);text=log.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(s in text for s in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True);proc.wait(timeout=10)
                raise RuntimeError(name+' runtime error/timeout')
    text=log.read_text(encoding='utf-8',errors='replace');bad=[s for s in text.splitlines() if s.startswith('ERROR:') or 'SCRIPT ERROR:' in s or 'SHADER ERROR:' in s]
    report['steps'].append({'name':name,'exit':proc.returncode,'errors':bad});persist()
    assert proc.returncode==0 and not bad,(name,bad)
    print('PASS '+name,flush=True);return text
headless=[ENGINE,'--headless','--path',str(SRC)]
try:
    report['status']='running';persist()
    scripts=SRC/'.agents/skills/godot/scripts'
    step('full_lint',[sys.executable,str(scripts/'debug/lint_project.py'),str(SRC),'--pretty'],45)
    step('import',headless+['--import'],120)
    step('full_validate',[sys.executable,str(scripts/'debug/validate_project.py'),str(SRC),'--warnings-as-errors','--timeout','120'],130)
    for label,path in [('host',MAIN),('prefab',PREFIX+'/map_frame.tscn')]:
        output=step('inspect_'+label,headless+['--script',str(scripts/'core/dispatcher.gd'),'inspect_scene',json.dumps({'scene_path':'res://'+path})],45)
        data=json.loads(next(line for line in output.splitlines() if line.startswith('{')))
        if label=='prefab':assert data['node_count']==9 and data['connection_count']==0
        else:assert data['connection_count']==15
    step('result_tests',[sys.executable,str(scripts/'test/run_tests.py'),str(SRC),'--framework','mini',
        '--tests-dir','ui/run_end/reference_result','--select','test_result_view','--timeout','90','--pretty'],100)
    step('result_f6',[sys.executable,str(scripts/'debug/run_project.py'),str(SRC),'res://'+MAIN,'--quit-after','120','--timeout','60'],70)
    step('scene_smoke',[sys.executable,str(scripts/'debug/smoke_scenes.py'),str(SRC),'--scenes',
        'res://'+MAIN,'res://'+PREFIX+'/map_frame.tscn','--seconds','2','--jobs','1','--fuzz','--timeout','30','--warnings-as-errors','--pretty'],75)
    out=RUN/'captures';out.mkdir()
    step('full_states',[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','1280x720','--script','res://'+PREFIX+'/capture_integration.gd'],75,{'LANTERN_RESULT_CAPTURE_DIR':str(out)})
    rows=json.loads((out/'capture_manifest.json').read_text(encoding='utf-8'))['captures'];assert len(rows)==8
    baseline=json.loads((eq/'captures/capture_manifest.json').read_text(encoding='utf-8'))['captures']
    checks=[]
    for row in rows:
        prior=next(x for x in baseline if x['state']=='victory' and x['viewport']==row['viewport'])
        for name in ['MapFrame','FlowerMap','Photo','PhotoStatus','Statistics','Detail','TimeValue']:
            assert row['geometry'][name]['rect']==prior['geometry'][name]['rect'],(row['file'],name)
        assert row['overlay_nodes']==prior['overlay_nodes']
        assert row['map_frame_style']==prior['map_frame_style']
        assert row['slots']==prior['slots']
        assert row['actual_progress_cells']==4096 and row['actual_progress_sha256']==prior['actual_progress_sha256']
        assert row['map_viewport']==[776,480] and row['world_fully_inside']
        export=f"export_{row['state']}_{row['viewport'][0]}.png"
        assert (out/export).read_bytes()==(eq/'captures'/f"export_victory_{row['viewport'][0]}.png").read_bytes()
        checks.append({'file':row['file'],'data_geometry_exports_passed':True})
    report.update(status='production_candidate_gates_passed_pending_visual_review_and_root_merge',captures=checks)
    uid=SRC/PREFIX/'geometry_coverage.gdshader.uid';assert uid.is_file()
    report['engine_generated_shader_uid']=uid.read_text().strip()
except Exception as error:
    report.update(status='failed_stop',failure=repr(error));raise
finally:
    report['production_guard_unchanged']=all(hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==digest for name,digest in report['production_guard'].items())
    persist();print(json.dumps({'status':report['status'],'engine_window':'released','run':str(RUN)}),flush=True)
