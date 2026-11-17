"""Authorized exclusive CPU investigation. Stop on any preflight or sample failure."""
from pathlib import Path
import json,sys,time,hashlib,re,traceback

OUT=Path(__file__).resolve().parent
prep=json.loads((OUT/'prepare_summary.json').read_text())
WORK=Path(prep['workspace'])
sys.path.insert(0,str(WORK/'baseline/tools'))
from release_gate import isolated_environment,run_check,tree_manifest,import_changes
from playtest_nights import run_night,save_report
from profile_rendered_night import validate_result
GODOT=Path('D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe')
REPORT=OUT/('window_'+time.strftime('%Y%m%d_%H%M%S'))
REPORT.mkdir()
RUNSPACE=WORK/REPORT.name
summary={'ok':False,'status':'preflight','commit':prep['commit'],'runs':[],
 'preflight':[],'production_changes':False,'window_started':time.time(),
 'measurement':'Inclusive wall elapsed timings, not CPU busy time; nested spans overlap. No exclusive times inferred. GPU zero samples mean unavailable.',
 'order':['baseline','count_only','timed','count_only','timed','baseline','timed','baseline','count_only']}
def save():save_report(REPORT/'summary.json',summary)
def announce(message):print(message,flush=True)

BEHAVIOR='''
func _behavior_check() -> void:
	var states: Array[Dictionary] = []
	for frame: int in range(600):
		await physics_frame
		await process_frame
		_drive()
		if frame in [119, 359, 599]:
			var enemies: Array = []
			for enemy: Node in _world.enemies:
				enemies.append([str(enemy.data.id), enemy.position, enemy.hp, enemy.alive])
			var shots: Array = []
			for shot: Node in _world.shots:
				shots.append([shot.position, shot.life])
			states.append({"frame": frame, "enemies": enemies, "shots": shots,
				"active_enemy_pool_indices": _active_enemy_pool_indices(),
				"hero": _world.hero.position, "bloom": _world.field.ratio(),
				"elapsed": _app.session.elapsed, "health": _app.session.health,
				"fuel": _app.session.fuel, "kills": _app.session.kills,
				"level": _app.session.level, "page": _app.page})
	_release_input()
	CPU_PROBE.stop()
	var file: FileAccess = FileAccess.open(str(_options.report_path), FileAccess.WRITE)
	file.store_string(JSON.stringify({"states": states, "failures": _failures,
		"initial_active_enemy_pool_indices": _initial_enemy_pool_indices}))
	file.close()
	await _app.call("_request_quit")
'''
CALIBRATION='''extends SceneTree
const PROBE: Script = preload("res://tools/cpu_segments.gd")
func _initialize() -> void:
	var rows: Array[Dictionary] = []
	var checksum: int = 0
	for repeat: int in range(9):
		for mode: int in [repeat % 3, (repeat + 1) % 3, (repeat + 2) % 3]:
			PROBE.configure(mode == 2)
			var started: int = Time.get_ticks_usec()
			for index: int in range(20000):
				if mode == 0:
					checksum += index % 2
				else:
					var tick: int = PROBE.begin()
					checksum += index % 2
					PROBE.finish(0, tick)
			rows.append({"repeat": repeat, "mode": mode, "iterations": 20000,
				"wall_usec": Time.get_ticks_usec() - started,
				"calls": PROBE.calls[0], "inclusive_usec": PROBE.usec[0]})
	var file: FileAccess = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows": rows, "checksum": checksum,
		"caveat": "Synthetic loop incl branch; no gameplay correction or subtraction"}))
	file.close()
	quit()
'''
try:
    # Shared drivers only; production sources in baseline remain exact Git bytes.
    for variant in ['baseline','count_only','timed']:
        root=WORK/variant
        original=(root/'tools/profile_cpu_segments.gd').read_bytes().decode('utf-8')
        behavior=original.replace('if DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--fixed-fps"):',
            'if false:')
        marker='\tvar warmup: float = float(_options.get("warmup_seconds", 10.0))'
        assert behavior.count(marker)==1
        behavior=behavior.replace(marker,'\tawait _behavior_check()\n\treturn\n'+marker)+BEHAVIOR
        # Avoid unreachable-code warnings by removing unused measurement body entirely.
        begin=behavior.index('\tvar warmup: float =')
        end=behavior.index('\n\nfunc _setup_stress()',begin)
        behavior=behavior[:begin]+behavior[end:]
        (root/'tools/cpu_behavior_check.gd').write_bytes(behavior.encode('utf-8'))
        (root/'tools/cpu_clock_calibration.gd').write_bytes(CALIBRATION.encode('utf-8'))
    from offline_audit import audit
    save_report(REPORT/'offline_audit.json',audit(WORK))
    frozen={}
    for variant in ['baseline','count_only','timed']:
        root=WORK/variant;env=isolated_environment(RUNSPACE/(variant+'_import'),GODOT)
        before=tree_manifest(root)
        announce('Import '+variant)
        run_check(variant+'_import',[str(GODOT),'--headless','--path',str(root),'--import'],env,root,REPORT,timeout=120,structured=False)
        frozen[variant]=tree_manifest(root)
        summary['preflight'].append({'variant':variant,'import_changes':import_changes(before,frozen[variant])})
        save_report(REPORT/(variant+'_frozen_manifest.json'),frozen[variant]);save()
        for script in ['profile_cpu_segments','cpu_behavior_check','cpu_clock_calibration']:
            run_check(variant+'_'+script+'_parse',[str(GODOT),'--headless','--path',str(root),'--script','res://tools/'+script+'.gd','--check-only'],env,root,REPORT,timeout=30,structured=False)
    behaviors=[]
    for variant in ['baseline','count_only','timed']:
        announce('Behavior '+variant)
        root=WORK/variant;user=RUNSPACE/(variant+'_behavior');path=REPORT/(variant+'_behavior.json')
        options={'case':'stress_180_fixture','seed':1117,'cpu_timed':variant=='timed','report_path':str(path)}
        run_night([str(GODOT),'--headless','--path',str(root),'--fixed-fps','60','--audio-driver','Dummy','--script','res://tools/cpu_behavior_check.gd','--',json.dumps(options)],isolated_environment(user,GODOT),root,REPORT/(variant+'_behavior.log'),timeout=60)
        data=json.loads(path.read_text());assert not data['failures'];assert len(data['states'])==3
        assert all(len(s['enemies'])==180 for s in data['states'])
        behaviors.append(data)
        assert tree_manifest(root)==frozen[variant], 'Frozen source changed during behavior validation'
    assert behaviors[0]==behaviors[1]==behaviors[2], 'Behavioral equivalence failed; no performance sampling authorized'
    expected_indices=list(range(183,3,-1))
    assert all(b['initial_active_enemy_pool_indices']==expected_indices for b in behaviors), 'Initial sequence does not match frozen LIFO pool'
    assert all(s['active_enemy_pool_indices']==expected_indices for b in behaviors for s in b['states']), 'Active pool sequence changed in behavior check'
    summary['pool_contract']={'resident':184,'active':180,'first_pool_child_index':0,'initial_active_indices':expected_indices,'basis':'Frozen prewarm 184 and pop_back acquisition; verified identically across all variants and checkpoints'}
    summary['behavior_equivalence']={'ok':True,'physics_steps':600,'checkpoints':[120,360,600],'exact_fields':'hero/enemy/shot positions, enemy HP/alive, bloom ratio, elapsed/health/fuel/kills/level/page','scope':'Fixed-step headless validation only; not performance evidence'};save()
    announce('Clock calibration')
    root=WORK/'timed';cal=REPORT/'clock_calibration.json'
    run_night([str(GODOT),'--headless','--path',str(root),'--script','res://tools/cpu_clock_calibration.gd','--',str(cal)],isolated_environment(RUNSPACE/'calibration',GODOT),root,REPORT/'clock_calibration.log',timeout=30)
    data=json.loads(cal.read_text());assert len(data['rows'])==27
    assert all(r['calls']==(0 if r['mode']==0 else 20000) for r in data['rows'])
    assert data['checksum']==270000
    summary['calibration_passed']=True;summary['status']='preflight_passed_awaiting_announcement';save()
    announce('PREFLIGHT PASSED: all three parsed, exact behavior equivalent, calibration passed. Waiting for announcement marker: '+str(REPORT/'begin_samples'))
    deadline=time.monotonic()+60
    while not (REPORT/'begin_samples').is_file():
        if time.monotonic()>deadline: raise RuntimeError('Pre-sampling announcement marker timeout')
        time.sleep(0.2)
    summary['status']='sampling';save()
    for index,variant in enumerate(summary['order']):
        label=f'{index+1:02d}_{variant}';announce('Sample '+label)
        root=WORK/variant;user=RUNSPACE/label;path=REPORT/(label+'.json')
        assert tree_manifest(root)==frozen[variant]
        options={'case':'stress_180_fixture','seed':1117,'cpu_timed':variant=='timed','warmup_seconds':10.0,'sample_seconds':20.0,'report_path':str(path),'screenshot_path':str(REPORT/(label+'.png'))}
        command=[str(GODOT),'--path',str(root),'--resolution','1280x720','--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--audio-driver','Dummy','--disable-vsync','--max-fps','0','--script','res://tools/profile_cpu_segments.gd','--',json.dumps(options)]
        entry={'variant':variant,'ok':False,'command':command,'report':str(path)};summary['runs'].append(entry);save()
        run_night(command,isolated_environment(user,GODOT),root,REPORT/(label+'.log'),timeout=60)
        result=json.loads(path.read_text());validate_result(result,'stress_180_fixture',user/'userdata',path)
        assert result['initial_active_enemy_pool_indices']==expected_indices, 'Rendered initial active sequence differs from validated baseline'
        assert all(p['instantiated_enemies']==184 and p['first_enemy_index']==0 and p['first_active_enemy_pool_index']==expected_indices[0] and p['active_enemy_pool_indices']==expected_indices for p in result['population_samples_4hz']), 'Pool population or full active sequence drift'
        cpu=result['cpu_segments'];n=result['sample_frames']
        assert all(len(cpu[key])==n for key in ['cumulative_usec_by_frame','cumulative_calls_by_frame','physics_frames_by_frame'])
        for key in ['cumulative_usec_by_frame','cumulative_calls_by_frame']:
            rows=cpu[key];assert all(len(r)==28 and all(x>=0 for x in r) for r in rows)
            assert all(all(a<=b for a,b in zip(left,right)) for left,right in zip(rows,rows[1:]))
        assert cpu['physics_frames_by_frame'][-1]>0
        assert tree_manifest(root)==frozen[variant]
        entry.update(ok=True,frame_ms=result['main_thread_frame_interval_ms'],probe_ms=result['probe_and_input_overhead_ms']);save()
    summary['ok']=True;summary['status']='completed'
except Exception as exc:
    summary['status']='failed';summary['error']=f'{type(exc).__name__}: {exc}'
    (REPORT/'failure.txt').write_text(traceback.format_exc(),encoding='utf-8')
finally:
    summary['wall_seconds']=time.time()-summary['window_started'];save()
    announce(json.dumps({'ok':summary['ok'],'status':summary['status'],'report':str(REPORT/'summary.json'),'error':summary.get('error')}))
sys.exit(0 if summary['ok'] else 1)
