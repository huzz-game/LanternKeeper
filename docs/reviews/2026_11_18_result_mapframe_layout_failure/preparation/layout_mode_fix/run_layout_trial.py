from pathlib import Path
import argparse,hashlib,json,os,shutil,subprocess,sys,time,uuid

HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
OLD=BASE/'retry_b026172f';PREFIX='ui/run_end/reference_result/frame_candidate'
MAIN='ui/run_end/reference_result/reference_result.tscn'
MAP='Margin/Frame/Column/Body/Left/MapFrame'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
parser=argparse.ArgumentParser();parser.add_argument('--prepare',action='store_true')
parser.add_argument('--released-window',action='store_true');args=parser.parse_args()
if not args.prepare and not args.released_window:
    print('PLAN: offline --prepare; authorized --released-window runs 2 old traces then8 repaired frames. No baseline rerender.')
    raise SystemExit(0)
if args.prepare:
    RUN=BASE/('layout_trial_'+uuid.uuid4().hex[:8]);SRC=RUN/'source';shutil.copytree(OLD/'source',SRC)
    report={'status':'prepared_offline_no_engine','source':str(SRC),'prior_trial':str(OLD),
        'freeze':json.loads((OLD/'report.json').read_text(encoding='utf-8'))['freeze'],
        'scope':'2 preserved-scene trace frames, then8 fixed frames; original baseline reused',
        'steps':[],'engine_started':False}
    probe=(HERE/'capture_with_overlay_geometry.gd').read_text(encoding='utf-8')
    assert probe.count('[Vector2i(1280, 720), Vector2i(1672, 941)]')==1
    trace=probe.replace('[Vector2i(1280, 720), Vector2i(1672, 941)]','[Vector2i(1280, 720)]')
    trace=trace.replace('["victory", "save_failed"]','["victory"]')
    (SRC/PREFIX/'capture_geometry_full.gd').write_text(probe,encoding='utf-8')
    (SRC/PREFIX/'capture_geometry_trace.gd').write_text(trace,encoding='utf-8')
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (HERE/'active_trial.json').write_text(json.dumps({'run':str(RUN)},indent=2),encoding='utf-8')
    print(json.dumps({'status':report['status'],'run':str(RUN)}))
    if not args.released_window:raise SystemExit(0)
else:
    RUN=Path(json.loads((HERE/'active_trial.json').read_text(encoding='utf-8'))['run']);SRC=RUN/'source'
    report=json.loads((RUN/'report.json').read_text(encoding='utf-8'))
    assert report['status']=='prepared_offline_no_engine'
owned=json.loads((BASE/'runtime_5309fa68/report.json').read_text(encoding='utf-8'))['source_hashes']
before={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in owned};assert before==owned
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1')
for key,name in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    p=RUN/'isolated'/name;p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
def persist():(RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def step(name,command,limit,extra=None):
    log=RUN/(name+'.log');print('START '+name,flush=True);e=env.copy();e.update(extra or {})
    with log.open('w',encoding='utf-8') as output:
        proc=subprocess.Popen(command,cwd=SRC,env=e,stdout=output,stderr=subprocess.STDOUT)
        deadline=time.monotonic()+limit
        while proc.poll() is None:
            time.sleep(.25);text=log.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(s in text for s in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True)
                proc.wait(timeout=10);raise RuntimeError(name+' runtime error/timeout; own process stopped')
    text=log.read_text(encoding='utf-8',errors='replace')
    bad=[s for s in text.splitlines() if s.startswith('ERROR:') or 'SCRIPT ERROR:' in s or 'SHADER ERROR:' in s]
    report['steps'].append({'name':name,'exit':proc.returncode,'diagnostic_errors':bad});persist()
    if proc.returncode or bad:raise RuntimeError(name+' failed')
    print('PASS '+name,flush=True);return text
headless=[ENGINE,'--headless','--path',str(SRC)]
dispatcher=headless+['--script',str(SRC/'.agents/skills/godot/scripts/core/dispatcher.gd')]
def op(name,operation,payload):
    (RUN/(name+'.json')).write_text(json.dumps(payload,indent=2),encoding='utf-8')
    return step(name,dispatcher+[operation,json.dumps(payload)],45)
def inspect(stage):
    parent=json.loads(next(s for s in op(stage+'_parent','inspect_scene',{'scene_path':'res://'+MAIN}).splitlines() if s.startswith('{')))
    sub=json.loads(next(s for s in op(stage+'_overlay','inspect_scene',{'scene_path':'res://'+PREFIX+'/frame_overlay.tscn'}).splitlines() if s.startswith('{')))
    baseline=json.loads(next(s for s in (OLD/'phases/inspect_baseline.log').read_text(encoding='utf-8').splitlines() if s.startswith('{')))
    assert parent['connections']==baseline['connections'] and parent['connection_count']==15
    assert sub['node_count']==10 and sub['connection_count']==0
    assert MAP+'/FlowerMap/FrameDecoration' in {x['path'].removeprefix('./') for x in parent['nodes']}
def capture(stage,trace=False):
    out=RUN/stage;out.mkdir()
    script='capture_geometry_trace.gd' if trace else 'capture_geometry_full.gd'
    step(stage,[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','1280x720','--script','res://'+PREFIX+'/'+script],60,{'LANTERN_RESULT_CAPTURE_DIR':str(out)})
    (out/'source_scene.tscn').write_bytes((SRC/MAIN).read_bytes())
    (out/'frame_overlay.tscn').write_bytes((SRC/PREFIX/'frame_overlay.tscn').read_bytes())
    data=json.loads((out/'capture_manifest.json').read_text(encoding='utf-8'))
    assert len(data['captures'])==(1 if trace else 4)
    baseline=json.loads((OLD/'phases/baseline/capture_manifest.json').read_text(encoding='utf-8'))
    for row in data['captures']:
        original=next(x for x in baseline['captures'] if x['file']==row['file'])
        assert row['geometry']==original['geometry'] and row['slots']==original['slots']
        assert row['actual_progress_sha256']==original['actual_progress_sha256']
        assert row['actual_progress_cells']==4096 and row['world_fully_inside']
        assert row['map_viewport']==[776,480]
        export=f"export_{row['state']}_{row['viewport'][0]}.png"
        assert (out/export).read_bytes()==(OLD/'phases/baseline'/export).read_bytes()
        assert row['overlay_nodes']['present'] and len(row['overlay_nodes']['nodes'])==10
    return data
def restore(main,overlay):
    # Restore exact archived candidate bytes at existing paths; no resource moves.
    (SRC/MAIN).write_bytes(main.read_bytes());(SRC/PREFIX/'frame_overlay.tscn').write_bytes(overlay.read_bytes())
try:
    report.update(status='running',engine_started=True);persist()
    restore(OLD/'phases/rim_only/source_scene.tscn',BASE/'frame_overlay.tscn')
    step('lint',[sys.executable,str(SRC/'.agents/skills/godot/scripts/debug/lint_project.py'),str(SRC),'--path',PREFIX,'--pretty'],30)
    step('import',headless+['--import'],90)
    inspect('old_rim');old_rim=capture('old_rim_trace',True)
    restore(OLD/'phases/rim_shadow/source_scene.tscn',BASE/'frame_overlay.tscn')
    inspect('old_shadow');old_shadow=capture('old_shadow_trace',True)
    old_a={n['node']:n for n in old_rim['captures'][0]['overlay_nodes']['nodes']}
    old_b={n['node']:n for n in old_shadow['captures'][0]['overlay_nodes']['nodes']}
    delta={n:{'rim':old_a[n],'shadow':old_b[n]} for n in old_a if old_a[n]!=old_b[n]}
    (RUN/'old_runtime_delta.json').write_text(json.dumps(delta,indent=2),encoding='utf-8')
    assert any(old_a[n]['global_rect']!=old_b[n]['global_rect'] for n in old_a),'Old collapse did not reproduce; stop diagnosis'
    restore(OLD/'phases/rim_only/source_scene.tscn',HERE/'frame_overlay.tscn')
    inspect('fixed_rim');capture('fixed_rim')
    payload=json.loads((OLD/'phases/apply_shadow.json').read_text(encoding='utf-8'))
    op('apply_fixed_shadow','scene_batch',payload)
    inspect('fixed_shadow');capture('fixed_shadow')
    step('runtime_geometry_gate',[sys.executable,str(HERE/'check_overlay_geometry.py'),
        str(RUN/'fixed_rim/capture_manifest.json'),str(RUN/'fixed_shadow/capture_manifest.json')],30)
    report['status']='captured_10_runtime_geometry_pass_pending_visual_review'
except Exception as error:
    report.update(status='failed_stop',failure=repr(error));raise
finally:
    report['production_owned_unchanged']=before=={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in owned}
    persist();print(json.dumps({'status':report['status'],'run':str(RUN),'engine_window':'released'}),flush=True)
