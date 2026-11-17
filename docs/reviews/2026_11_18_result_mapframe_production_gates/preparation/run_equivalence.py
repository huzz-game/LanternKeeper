from pathlib import Path
import argparse,hashlib,json,os,shutil,subprocess,sys,time,uuid
import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
SELECTED=BASE/'direct_trial_f121f069';MAIN='ui/run_end/reference_result/reference_result.tscn'
PREFIX='ui/run_end/reference_result/map_frame'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
p=argparse.ArgumentParser();p.add_argument('--prepare',action='store_true');p.add_argument('--released-window',action='store_true');args=p.parse_args()
if not args.prepare and not args.released_window:raise SystemExit('Use --prepare offline, --released-window only after root release')
if args.prepare:
    RUN=BASE/('minimal_equivalence_'+uuid.uuid4().hex[:8]);SRC=RUN/'source'
    def ignore(path,names):return ['frame_candidate'] if Path(path).as_posix().endswith('ui/run_end/reference_result') else []
    shutil.copytree(SELECTED/'source',SRC,ignore=ignore)
    for f in (HERE/'files').rglob('*'):
        if f.is_file():
            target=SRC/f.relative_to(HERE/'files');target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(f,target)
    probe=(BASE/'direct_prefab_fix/capture_with_style_geometry.gd').read_text(encoding='utf-8')
    assert probe.count('[".", "Shadow", "TopLeft"')==1
    probe=probe.replace('[".", "Shadow", "TopLeft"','[".", "TopLeft"')
    (SRC/PREFIX/'capture_equivalence.gd').write_text(probe,encoding='utf-8')
    report={'status':'prepared_offline_no_engine','selected':str(SELECTED/'direct_rim'),
        'scope':'Four exact selected-frame regressions using frozen pre-focus-fix GD; production integration is separate',
        'steps':[],'production_files_before':{x:hashlib.sha256((ROOT/x).read_bytes()).hexdigest() for x in [MAIN,
            'ui/run_end/reference_result/reference_result.gd','ui/run_end/reference_result/test_result_view.gd']}}
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (HERE/'active_equivalence.json').write_text(json.dumps({'run':str(RUN)},indent=2),encoding='utf-8')
    print(json.dumps({'run':str(RUN),'status':report['status']}))
    if not args.released_window:raise SystemExit(0)
else:
    RUN=Path(json.loads((HERE/'active_equivalence.json').read_text(encoding='utf-8'))['run']);SRC=RUN/'source'
    report=json.loads((RUN/'report.json').read_text(encoding='utf-8'));assert report['status']=='prepared_offline_no_engine'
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
    step('lint',[sys.executable,str(SRC/'.agents/skills/godot/scripts/debug/lint_project.py'),str(SRC),'--path','ui/run_end/reference_result','--pretty'],30)
    step('import',headless+['--import'],120)
    for label,path,count in [('host',MAIN,None),('prefab',PREFIX+'/map_frame.tscn',9)]:
        output=step('inspect_'+label,headless+['--script',str(SRC/'.agents/skills/godot/scripts/core/dispatcher.gd'),
            'inspect_scene',json.dumps({'scene_path':'res://'+path})],45)
        data=json.loads(next(s for s in output.splitlines() if s.startswith('{')))
        if count:assert data['node_count']==9 and data['connection_count']==0
        else:
            assert data['connection_count']==15
            assert any(x['path'].removeprefix('./')=='Margin/Frame/Column/Body/Left/MapFrame/FlowerMap/FrameDecoration' for x in data['nodes'])
    out=RUN/'captures';out.mkdir()
    step('capture',[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','1280x720','--script','res://'+PREFIX+'/capture_equivalence.gd'],60,{'LANTERN_RESULT_CAPTURE_DIR':str(out)})
    actual=json.loads((out/'capture_manifest.json').read_text(encoding='utf-8'))['captures']
    selected=json.loads((SELECTED/'direct_rim/capture_manifest.json').read_text(encoding='utf-8'))['captures'];assert len(actual)==4
    comparisons=[]
    for row in actual:
        prior=next(x for x in selected if x['file']==row['file'])
        a=np.asarray(Image.open(out/row['file']).convert('RGBA'));b=np.asarray(Image.open(SELECTED/'direct_rim'/row['file']).convert('RGBA'))
        assert np.array_equal(a,b),(row['file'],'RGBA mismatch',int(np.any(a!=b,axis=2).sum()))
        for key in ['geometry','slots','actual_progress_sha256','actual_progress_cells','world_fully_inside','map_viewport']:assert row[key]==prior[key],key
        nodes={n['node']:n for n in row['overlay_nodes']['nodes']};expected={n['node']:n for n in prior['overlay_nodes']['nodes'] if n['node']!='Shadow'}
        assert len(nodes)==9 and nodes==expected
        sa=row['map_frame_style']['stored_properties'];sb=prior['map_frame_style']['stored_properties'];assert set(sa)==set(sb)
        delta={k:[sb[k],sa[k]] for k in sa if sa[k]!=sb[k]}
        assert delta=={'border_color':['Color(0.8, 0.8, 0.8, 1)','Color(0.68, 0.39, 0.15, 1)']},delta
        export=f"export_{row['state']}_{row['viewport'][0]}.png"
        assert (out/export).read_bytes()==(SELECTED/'direct_rim'/export).read_bytes()
        comparisons.append({'file':row['file'],'RGBA_exact':True,'remaining_9_nodes_exact':True,'export_bytes_exact':True,'inactive_style_difference':delta})
    report.update(status='four_selected_frames_exact_pending_current_production_gates',comparisons=comparisons)
    uid=SRC/PREFIX/'geometry_coverage.gdshader.uid'
    assert uid.is_file();report['engine_generated_shader_uid']=uid.read_text().strip()
except Exception as error:
    report.update(status='failed_stop',failure=repr(error));raise
finally:
    report['production_host_unchanged']=hashlib.sha256((ROOT/MAIN).read_bytes()).hexdigest()==report['production_files_before'][MAIN]
    persist();print(json.dumps({'status':report['status'],'engine_window':'released','run':str(RUN)}),flush=True)
