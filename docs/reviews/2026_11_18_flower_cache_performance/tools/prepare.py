"""Offline preparation only. Never starts Godot or changes production sources."""
from pathlib import Path
import json,sys,re,hashlib
ROOT=Path.cwd();OUT=ROOT/'build/flower_cache_performance';INPUT=ROOT/'build/flower_cache_candidate'
workspace=json.loads((INPUT/'workspace.json').read_text())
sys.path.insert(0,str(Path(workspace['baseline'])/'tools'))
from release_gate import tree_manifest
assert json.loads((INPUT/'validation.json').read_text())['ok'] is True
visual=json.loads((INPUT/'pixel_equivalence.json').read_text())
assert visual['ok'] is True and len(visual['pairs'])==12
for pair in visual['pairs']:
    assert pair['changed_rgba_pixels']==0
    for variant in ['baseline','candidate']:
        data=(INPUT/variant/pair['file']).read_bytes()
        assert hashlib.sha256(data).hexdigest()==pair[variant+'_sha256']
    assert pair['baseline_sha256']==pair['candidate_sha256']
originals={}
for variant in ['baseline','candidate']:
    root=Path(workspace[variant]);expected=json.loads((INPUT/variant/'source_manifest.json').read_text())
    assert tree_manifest(root)==expected,variant+' changed since validated capture'
    originals[variant]=expected
assert originals['baseline'].keys()==originals['candidate'].keys()
assert [k for k in originals['baseline'] if originals['baseline'][k]!=originals['candidate'][k]]==['game/bloom/bloom_field.gd']
original=(Path(workspace['baseline'])/'tools/profile_rendered_night.gd').read_bytes()
assert original==(Path(workspace['candidate'])/'tools/profile_rendered_night.gd').read_bytes()
text=original.replace(b'\r\n',b'\n').decode('utf-8')
assert 'CPU_PROBE' not in text
driver=text.replace('var _app: Node','var _initial_active_enemy_pool_indices: Array[int] = []\nvar _app: Node',1)
assert driver.count('\t\t_setup_stress()\n')==1
driver=driver.replace('\t\t_setup_stress()\n','\t\t_setup_stress()\n\t_initial_active_enemy_pool_indices = _active_enemy_pool_indices()\n',1)
driver=driver.replace('\t\t"ok": _failures.is_empty(),','\t\t"initial_active_enemy_pool_indices": _initial_active_enemy_pool_indices,\n\t\t"ok": _failures.is_empty(),',1)
driver=driver.replace('\t\t"process_rolling_max_ms":','\t\t"instantiated_enemies": _world._enemy_pool.get_child_count(),\n\t\t"first_enemy_index": _world._enemy_pool.get_child(0).get_index(),\n\t\t"first_active_enemy_pool_index": _world.enemies[0].get_index(),\n\t\t"active_enemy_pool_indices": _active_enemy_pool_indices(),\n\t\t"process_rolling_max_ms":',1)
driver+='''

func _active_enemy_pool_indices() -> Array[int]:
	var indices: Array[int] = []
	for enemy: Node in _world.enemies:
		indices.append(enemy.get_index())
	return indices
'''
for func in ['_setup_stress','_drive','_set_action','_release_input']:
    pattern=rf'^func {func}\(.*?(?=^func |\Z)'
    assert re.search(pattern,driver,re.M|re.S).group()==re.search(pattern,text,re.M|re.S).group()
data=driver.encode('utf-8');assert b'\r' not in data and not data.startswith(b'\xef\xbb\xbf')
assert not re.search(r'\b(?:CPU_PROBE|PROBE)\.',driver)
for variant in ['baseline','candidate']:
    root=Path(workspace[variant]);path=root/'tools/profile_flower_cache.gd'
    assert not path.exists(),'Refuse to overwrite a prepared observation driver'
    path.write_bytes(data)
    current=tree_manifest(root)
    assert set(current)-set(originals[variant])=={'tools/profile_flower_cache.gd'}
    assert all(current[k]==v for k,v in originals[variant].items())
    (OUT/(variant+'_frozen_manifest.json')).write_bytes(json.dumps(current,indent=2).encode('utf-8'))
    (OUT/(variant+'_input_manifest.json')).write_bytes(json.dumps(originals[variant],indent=2).encode('utf-8'))
(OUT/'profile_flower_cache.gd').write_bytes(data)
for name in ['workspace.json','validation.json','pixel_equivalence.json','candidate.patch']:
    (OUT/name).write_bytes((INPUT/name).read_bytes())
summary={'ok':True,'status':'offline_prepared_waiting_explicit_exclusive_start','engine_started':False,
    'source_commit':workspace['source_commit'],'workspace':workspace,
    'candidate_runtime_diff':['game/bloom/bloom_field.gd'],
    'observer':'Identical uninstrumented original sampler plus 4Hz pool invariants; no CPU spans',
    'observer_sha256':hashlib.sha256(data).hexdigest(),
    'order':['baseline','candidate','candidate','baseline','baseline','candidate'],
    'seed':1117,'warmup_seconds':10,'sample_seconds':20,'per_process_timeout_seconds':60,
    'expected_active_pool_indices':list(range(183,3,-1)),
    'history':'first_enemy_index retains first pool child (0); first_active_enemy_pool_index is 183',
    'source_checks':'Validated upstream manifests before adding only common observer; new manifests before/after parse and every run',
    'upstream_validation_verified':True,'pixel_pairs_hash_verified':12,
    'pending':['exclusive start authorization','both observer parser checks','six rendered samples']}
(OUT/'prepare_summary.json').write_bytes(json.dumps(summary,indent=2).encode('utf-8'))
print(json.dumps(summary))
