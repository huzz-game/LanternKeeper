"""Add an offline-built, identical pool-contract checker; no engine launch."""
from pathlib import Path
import json,sys,hashlib
OUT=Path(__file__).resolve().parent
prep=json.loads((OUT/'prepare_summary.json').read_text())
workspace=prep['workspace']
sys.path.insert(0,str(Path(workspace['baseline'])/'tools'))
from release_gate import tree_manifest
text=(OUT/'profile_flower_cache.gd').read_bytes().decode('utf-8')
old='if DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--fixed-fps"):'
assert text.count(old)==1;text=text.replace(old,'if false:',1)
start=text.index('\tvar warmup: float =')
end=text.index('\n\nfunc _setup_stress()',start)
text=text[:start]+'\tawait _check_pool_contract()\n'+text[end:]
text+='''

func _check_pool_contract() -> void:
	var observations: Array[Dictionary] = [_pool_state()]
	for frame: int in range(120):
		await physics_frame
		await process_frame
		_drive()
		if frame in [29, 59, 89, 119]:
			observations.append(_pool_state())
	_release_input()
	var file: FileAccess = FileAccess.open(str(_options.report_path), FileAccess.WRITE)
	if file == null:
		push_error("Cannot save pool preflight")
		quit(2)
		return
	file.store_string(JSON.stringify({"ok": _failures.is_empty(), "failures": _failures,
		"initial_active_enemy_pool_indices": _initial_active_enemy_pool_indices,
		"physics_steps": 120, "observations": observations}))
	file.close()
	await _app.call("_request_quit")


func _pool_state() -> Dictionary:
	var pool: Node = _world.get_node("EnemyPool")
	return {"active_enemies": _world.enemies.size(), "instantiated_enemies": pool.get_child_count(),
		"first_enemy_index": pool.get_child(0).get_index(),
		"first_active_enemy_pool_index": _world.enemies[0].get_index(),
		"active_enemy_pool_indices": _active_enemy_pool_indices()}
'''
data=text.encode('utf-8');assert b'\r' not in data and not data.startswith(b'\xef\xbb\xbf')
for variant in ['baseline','candidate']:
    root=Path(workspace[variant]);old_manifest=json.loads((OUT/(variant+'_frozen_manifest.json')).read_text())
    assert tree_manifest(root)==old_manifest
    target=root/'tools/profile_pool_contract.gd';assert not target.exists();target.write_bytes(data)
    current=tree_manifest(root)
    assert set(current)-set(old_manifest)=={'tools/profile_pool_contract.gd'}
    assert all(current[k]==v for k,v in old_manifest.items())
    (OUT/(variant+'_frozen_manifest.json')).write_bytes(json.dumps(current,indent=2).encode('utf-8'))
(OUT/'profile_pool_contract.gd').write_bytes(data)
prep['pool_preflight_sha256']=hashlib.sha256(data).hexdigest()
prep['pool_preflight']='Separate headless fixed-60 120-step driver, init plus four checkpoints; not performance evidence'
prep['pending']=['both drivers parsed in both variants','120-step pool-contract preflight','six rendered samples']
(OUT/'prepare_summary.json').write_bytes(json.dumps(prep,indent=2).encode('utf-8'))
print('Pool preflight source prepared. No engine started.')
