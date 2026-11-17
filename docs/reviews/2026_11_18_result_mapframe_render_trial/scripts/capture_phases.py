from pathlib import Path
import argparse,hashlib,json,os,subprocess,sys,time

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
parser=argparse.ArgumentParser();parser.add_argument('--released-window',action='store_true')
parser.add_argument('--resume-from-baseline',action='store_true')
parser.add_argument('--resume-after-rim-inspect',action='store_true')
args=parser.parse_args()
if not args.released_window:
    print('PLAN ONLY: requires passing retry swatch; baseline/rim-only/rim-shadow four captures each in isolated source.')
    raise SystemExit(0)
RUN=Path(json.loads((HERE/'active_retry.json').read_text(encoding='utf-8'))['run'])
retry=json.loads((RUN/'report.json').read_text(encoding='utf-8'));assert retry['status']=='swatch_passed_ready_for_12_frame_phase'
SRC=Path(retry['source']);OUT=RUN/'phases';OUT.mkdir(exist_ok=True)
if not args.resume_from_baseline and not args.resume_after_rim_inspect:
    assert not (OUT/'report.json').exists(),'Do not overwrite an earlier phase attempt'
PREFIX='ui/run_end/reference_result/frame_candidate'
SCENE='res://ui/run_end/reference_result/reference_result.tscn'
MAP='Margin/Frame/Column/Body/Left/MapFrame'
VIEW=MAP+'/FlowerMap'
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
for name in ['frame_overlay.tscn','capture_frame_phases.gd']:
    (SRC/PREFIX/name).write_bytes((HERE/name).read_bytes())
owned=json.loads((HERE/'runtime_5309fa68/report.json').read_text(encoding='utf-8'))['source_hashes']
before={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in owned};assert before==owned
report={'status':'running','freeze':retry['freeze'],'source':str(SRC),'steps':[],
        'scope':'12 controlled framebuffer images, 2 states x2 sizes x3 phases, not natural play',
        'swatch_precondition':'passed with unchanged thresholds','source_hashes':before}
if args.resume_from_baseline:
    previous=json.loads((OUT/'report.json').read_text(encoding='utf-8'))
    assert previous['status']=='failed_stop' and 'gbk' in previous['failure']
    assert [x['name'] for x in previous['steps']]==['lint','import','inspect_baseline','capture_baseline']
    assert all(x['exit']==0 and not x['diagnostic_errors'] for x in previous['steps'])
    assert (OUT/'baseline/source_scene.tscn').read_bytes()==(SRC/'ui/run_end/reference_result/reference_result.tscn').read_bytes()
    assert not (OUT/'report_failed_gbk.json').exists()
    (OUT/'report_failed_gbk.json').write_bytes((OUT/'report.json').read_bytes())
    report['steps']=previous['steps']
    report['historical_failure']=previous['failure']
    report['baseline_reused_without_rerender']=True
elif args.resume_after_rim_inspect:
    previous=json.loads((OUT/'report.json').read_text(encoding='utf-8'))
    assert previous['status']=='failed_stop'
    assert [x['name'] for x in previous['steps']]==[
        'lint','import','inspect_baseline','capture_baseline','apply_rim','inspect_rim']
    assert all(x['exit']==0 and not x['diagnostic_errors'] for x in previous['steps'])
    assert not (OUT/'report_failed_packed_inspect.json').exists()
    (OUT/'report_failed_packed_inspect.json').write_bytes((OUT/'report.json').read_bytes())
    report['steps']=previous['steps']
    report['historical_failures']=['report_failed_gbk.json','report_failed_packed_inspect.json']
    report['baseline_reused_without_rerender']=True
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1')
for key,folder in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:env[key]=str(RUN/'isolated'/folder)
def persist():(OUT/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
def step(name,command,limit,extra=None):
    log=OUT/(name+'.log');print('START '+name,flush=True);environment=env.copy();environment.update(extra or {})
    with log.open('w',encoding='utf-8') as output:
        proc=subprocess.Popen(command,cwd=SRC,env=environment,stdout=output,stderr=subprocess.STDOUT)
        deadline=time.monotonic()+limit
        while proc.poll() is None:
            time.sleep(.25);text=log.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(s in text for s in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(proc.pid),'/T','/F'],capture_output=True)
                proc.wait(timeout=10);raise RuntimeError(name+' timeout/error, own process tree stopped')
    text=log.read_text(encoding='utf-8',errors='replace')
    bad=[s for s in text.splitlines() if s.startswith('ERROR:') or 'SCRIPT ERROR:' in s or 'SHADER ERROR:' in s]
    report['steps'].append({'name':name,'exit':proc.returncode,'diagnostic_errors':bad});persist()
    if proc.returncode or bad:raise RuntimeError(name+' failed')
    print('PASS '+name,flush=True)
    return text
base=[ENGINE,'--headless','--path',str(SRC)]
dispatcher=base+['--script',str(SRC/'.agents/skills/godot/scripts/core/dispatcher.gd')]
def operation(name,op,payload):
    (OUT/(name+'.json')).write_text(json.dumps(payload,indent=2),encoding='utf-8')
    return step(name,dispatcher+[op,json.dumps(payload)],45)
def inspect(name):
    text=operation(name,'inspect_scene',{'scene_path':SCENE})
    tree=json.loads(next(x for x in text.splitlines() if x.startswith('{')))
    paths={x['path'].removeprefix('./') for x in tree['nodes']}
    if name!='inspect_baseline':
        baseline_inspect=(OUT/'inspect_baseline.log').read_text(encoding='utf-8')
        baseline_tree=json.loads(next(x for x in baseline_inspect.splitlines() if x.startswith('{')))
        assert tree['connection_count']==baseline_tree['connection_count']==15
        assert tree['connections']==baseline_tree['connections']
        assert VIEW+'/FrameDecoration' in paths
        assert VIEW+'/SubViewport/FrameDecoration' not in paths
        instance=next(x for x in tree['nodes'] if x['path'].removeprefix('./')==VIEW+'/FrameDecoration')
        assert instance['instance']['__resource']=='res://'+PREFIX+'/frame_overlay.tscn'
        overlay_text=operation(name+'_overlay','inspect_scene',{'scene_path':'res://'+PREFIX+'/frame_overlay.tscn'})
        overlay=json.loads(next(x for x in overlay_text.splitlines() if x.startswith('{')))
        assert overlay['node_count']==10 and overlay['connection_count']==0
        assert {x['path'].removeprefix('./') for x in overlay['nodes']}=={
            '.','Shadow','TopLeft','TopRight','BottomLeft','BottomRight','Top','Bottom','Left','Right'}
    return tree
def style(shadow):
    return {'__resource_type':'StyleBoxFlat','properties':{
        'content_margin_left':5.0,'content_margin_top':5.0,'content_margin_right':5.0,'content_margin_bottom':5.0,
        'bg_color':{'__type':'Color','r':.055,'g':.035,'b':.1,'a':1},
        'border_width_left':0,'border_width_top':0,'border_width_right':0,'border_width_bottom':0,
        'corner_radius_top_left':18,'corner_radius_top_right':18,'corner_radius_bottom_left':18,'corner_radius_bottom_right':18,
        'shadow_size':shadow}}
def capture(phase):
    directory=OUT/phase;directory.mkdir()
    step('capture_'+phase,[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','1280x720','--script','res://'+PREFIX+'/capture_frame_phases.gd'],60,
        {'LANTERN_RESULT_CAPTURE_DIR':str(directory)})
    (directory/'source_scene.tscn').write_bytes((SRC/'ui/run_end/reference_result/reference_result.tscn').read_bytes())
    return read_capture(phase)
def read_capture(phase):
    directory=OUT/phase
    manifest=json.loads((directory/'capture_manifest.json').read_text(encoding='utf-8'))
    assert len(manifest['captures'])==4
    for row in manifest['captures']:
        assert row['actual_progress_cells']==row['progress_cells']==4096
        assert row['actual_progress_sha256']==row['progress_sha256'] and row['world_fully_inside']
        assert row['map_viewport']==[776,480]
        assert row['photo_export']['error']==0 and row['photo_export']['size']==[776,480]
    return manifest
def check_equivalence(phase,manifest,baseline):
    checks=[]
    for row in manifest['captures']:
        old=next(x for x in baseline['captures'] if x['file']==row['file'])
        assert old['geometry']==row['geometry'],(phase,row['file'],'geometry')
        assert old['slots']==row['slots'],(phase,row['file'],'slots')
        assert old['actual_progress_sha256']==row['actual_progress_sha256']
        export='export_%s_%s.png'%(row['state'],row['viewport'][0])
        a=(OUT/'baseline'/export).read_bytes();b=(OUT/phase/export).read_bytes()
        assert a==b,(phase,export,'PNG bytes changed')
        checks.append({'phase':phase,'file':row['file'],'geometry_and_slots_identical':True,
            'cells':4096,'export_bytes_identical':True,'export_sha256':hashlib.sha256(b).hexdigest()})
    return checks
persist()
try:
    if args.resume_from_baseline or args.resume_after_rim_inspect:
        baseline=read_capture('baseline')
    else:
        step('lint',[sys.executable,str(SRC/'.agents/skills/godot/scripts/debug/lint_project.py'),str(SRC),'--path',PREFIX,'--pretty'],30)
        step('import',base+['--import'],90)
        inspect('inspect_baseline');baseline=capture('baseline')
    if not args.resume_after_rim_inspect:
        operation('apply_rim','scene_batch',{'scene_path':SCENE,'actions':[
        {'type':'configure_node','node_path':MAP,'properties':{'theme_override_styles/panel':style(3)}},
        {'type':'instantiate_scene','parent_node_path':VIEW,'node_name':'FrameDecoration',
         'instance_scene_path':'res://'+PREFIX+'/frame_overlay.tscn','properties':{
            'anchor_right':1.0,'anchor_bottom':1.0,'offset_left':-5.0,'offset_top':-5.0,
            'offset_right':5.0,'offset_bottom':5.0,'mouse_filter':2}}]})
    inspect('inspect_rim_resumed' if args.resume_after_rim_inspect else 'inspect_rim')
    rim=capture('rim_only')
    comparisons=check_equivalence('rim_only',rim,baseline)
    operation('apply_shadow','scene_batch',{'scene_path':SCENE,'actions':[
        {'type':'configure_node','node_path':MAP,'properties':{'theme_override_styles/panel':style(0)}},
        {'type':'configure_node','node_path':VIEW+'/FrameDecoration/Shadow','properties':{'visible':True}}]})
    inspect('inspect_shadow');shadow=capture('rim_shadow')
    comparisons.extend(check_equivalence('rim_shadow',shadow,baseline))
    report.update(status='captured_12_pending_visual_review',comparisons=comparisons)
except Exception as error:
    report.update(status='failed_stop',failure=str(error));raise
finally:
    report['production_owned_unchanged']=before=={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in owned}
    persist();print(json.dumps({'status':report['status'],'output':str(OUT),'engine_window':'released'}),flush=True)
