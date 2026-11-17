"""Six uninstrumented rendered runs; use --execute only after exclusive start."""
from pathlib import Path
import argparse,json,sys,time,traceback,math
OUT=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--execute',action='store_true')
args=parser.parse_args()
prep=json.loads((OUT/'prepare_summary.json').read_text())
if not args.execute:
    print(json.dumps({'status':'waiting_explicit_exclusive_start','engine_started':False,'order':prep['order']}))
    raise SystemExit(0)
assert prep['ok'] is True
workspace=prep['workspace'];BASE=Path(workspace['workspace'])
sys.path.insert(0,str(Path(workspace['baseline'])/'tools'))
from release_gate import isolated_environment,tree_manifest,run_check
from playtest_nights import run_night,save_report
from profile_rendered_night import validate_result
GODOT=Path('D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe')
REPORT=OUT/('samples_'+time.strftime('%Y%m%d_%H%M%S'));REPORT.mkdir()
summary={'ok':False,'status':'preflight','runs':[],'source_commit':prep['source_commit'],
         'order':prep['order'],'started':time.time(),'observer_sha256':prep['observer_sha256'],
         'production_changes':False,'candidate_merged':False,
         'scope':'Uninstrumented rendered A/B, editor executable, fixed 180-enemy fixture; not release/mobile or natural-play evidence'}
def save():save_report(REPORT/'summary.json',summary)
try:
    frozen={variant:json.loads((OUT/(variant+'_frozen_manifest.json')).read_text()) for variant in ['baseline','candidate']}
    for variant in ['baseline','candidate']:
        root=Path(workspace[variant]);assert tree_manifest(root)==frozen[variant],variant+' changed before parser check'
        env=isolated_environment(BASE/REPORT.name/(variant+'_parse'),GODOT)
        for script in ['profile_flower_cache','profile_pool_contract']:
            run_check(variant+'_'+script+'_parse',[str(GODOT),'--headless','--path',str(root),'--script','res://tools/'+script+'.gd','--check-only'],env,root,REPORT,timeout=30,structured=False)
        assert tree_manifest(root)==frozen[variant],variant+' source changed during parse'
    preflights=[]
    for variant in ['baseline','candidate']:
        root=Path(workspace[variant]);user=BASE/REPORT.name/(variant+'_pool_check')
        path=REPORT/(variant+'_pool_preflight.json')
        options={'case':'stress_180_fixture','seed':1117,'report_path':str(path)}
        print('Pool preflight '+variant,flush=True)
        run_night([str(GODOT),'--headless','--fixed-fps','60','--audio-driver','Dummy','--path',str(root),'--script','res://tools/profile_pool_contract.gd','--',json.dumps(options)],isolated_environment(user,GODOT),root,REPORT/(variant+'_pool_preflight.log'),timeout=60)
        result=json.loads(path.read_text())
        assert result['ok'] and not result['failures'] and result['physics_steps']==120
        assert result['initial_active_enemy_pool_indices']==prep['expected_active_pool_indices']
        assert len(result['observations'])==5
        for row in result['observations']:
            assert row['active_enemies']==180 and row['instantiated_enemies']==184
            assert row['first_enemy_index']==0 and row['first_active_enemy_pool_index']==183
            assert row['active_enemy_pool_indices']==prep['expected_active_pool_indices']
        assert tree_manifest(root)==frozen[variant],variant+' source changed in pool preflight'
        preflights.append(result)
    assert preflights[0]==preflights[1], 'Baseline/candidate pool contract mismatch'
    summary['pool_preflight_passed']=True
    summary['status']='sampling';summary['parse_checks_passed']=True;save()
    for index,variant in enumerate(prep['order']):
        name=f'{index+1:02d}_{variant}';root=Path(workspace[variant]);path=REPORT/(name+'.json')
        assert tree_manifest(root)==frozen[variant],variant+' source changed before sample'
        user=BASE/REPORT.name/name
        options={'case':'stress_180_fixture','seed':1117,'warmup_seconds':10.0,'sample_seconds':20.0,
                 'report_path':str(path),'screenshot_path':str(REPORT/(name+'.png'))}
        command=[str(GODOT),'--path',str(root),'--resolution','1280x720','--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--audio-driver','Dummy','--disable-vsync','--max-fps','0','--script','res://tools/profile_flower_cache.gd','--',json.dumps(options)]
        entry={'variant':variant,'ok':False,'command':command,'report':str(path)}
        summary['runs'].append(entry);save();print('Sample '+name,flush=True)
        run_night(command,isolated_environment(user,GODOT),root,REPORT/(name+'.log'),timeout=60)
        result=json.loads(path.read_text());validate_result(result,'stress_180_fixture',user/'userdata',path)
        assert result['seed']==1117 and result['driver']=='opengl3_angle' and result['audio_driver']=='Dummy'
        assert result['initial_active_enemy_pool_indices']==prep['expected_active_pool_indices']
        for row in result['population_samples_4hz']:
            assert row['active_enemies']==180 and row['instantiated_enemies']==184
            assert row['first_enemy_index']==0 and row['first_active_enemy_pool_index']==183
            assert row['active_enemy_pool_indices']==result['initial_active_enemy_pool_indices']
        assert tree_manifest(root)==frozen[variant],variant+' source changed during sample'
        entry.update(ok=True,frame_ms=result['main_thread_frame_interval_ms'],draw_calls=result['draw_calls'],
                     render_cpu_ms=result['render_cpu_ms'],render_gpu_ms=result['render_gpu_ms'],
                     observer_ms=result['probe_and_input_overhead_ms'],population_samples=len(result['population_samples_4hz']))
        save()
    summary.update(ok=True,status='completed')
except Exception as exc:
    summary.update(status='failed',error=f'{type(exc).__name__}: {exc}')
    (REPORT/'failure.txt').write_bytes(traceback.format_exc().encode('utf-8'))
finally:
    summary['wall_seconds']=time.time()-summary['started'];save()
    print(json.dumps({'ok':summary['ok'],'status':summary['status'],'report':str(REPORT/'summary.json'),'error':summary.get('error')}),flush=True)
raise SystemExit(0 if summary['ok'] else 1)
