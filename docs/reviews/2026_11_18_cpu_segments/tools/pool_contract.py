"""Correct observer semantics only; preserve rejected evidence and runtime order."""
from pathlib import Path
import json,hashlib
OUT=Path(__file__).resolve().parent
WORK=Path(json.loads((OUT/'prepare_summary.json').read_text())['workspace'])
helper='''

func _active_enemy_pool_indices() -> Array[int]:
	var indices: Array[int] = []
	for enemy: Node in _world.enemies:
		indices.append(enemy.get_index())
	return indices
'''
changes=[]
for variant in ['baseline','count_only','timed']:
    path=WORK/variant/'tools/profile_cpu_segments.gd'
    old=path.read_bytes();text=old.decode('utf-8')
    archive=OUT/'window_20261118_023506/tool_sources'/(variant+'_profile_cpu_segments.gd')
    assert not archive.exists();archive.write_bytes(old)
    before='"first_enemy_index": _world.enemies[0].get_index(),'
    after='"first_enemy_index": _world.get_node("EnemyPool").get_child(0).get_index(),\n\t\t"first_active_enemy_pool_index": _world.enemies[0].get_index(),\n\t\t"active_enemy_pool_indices": _active_enemy_pool_indices(),'
    assert text.count(before)==1
    text=text.replace(before,after)
    text=text.replace('var _app: Node','var _initial_enemy_pool_indices: Array[int] = []\nvar _app: Node',1)
    assert text.count('\t\t_setup_stress()\n')==1
    text=text.replace('\t\t_setup_stress()\n','\t\t_setup_stress()\n\t_initial_enemy_pool_indices = _active_enemy_pool_indices()\n',1)
    text=text.replace('\t\t"ok": _failures.is_empty(),','\t\t"initial_active_enemy_pool_indices": _initial_enemy_pool_indices,\n\t\t"ok": _failures.is_empty(),',1)
    text+=helper
    data=text.encode('utf-8');assert b'\r' not in data;path.write_bytes(data)
    changes.append({'variant':variant,'before_sha256':hashlib.sha256(old).hexdigest(),'after_sha256':hashlib.sha256(data).hexdigest()})
record={'reason':'Observer field semantic error; not a production pool ordering defect',
 'old_contract_source':'docs/reviews/2026_11_18_three_way_render_prepare/sources/baseline/tools/profile_rendered_night.gd:223',
 'old_contract_expression':'_world._enemy_pool.get_child(0).get_index()',
 'rejected_expression':'_world.enemies[0].get_index()',
 'corrected_first_enemy_index':'First pool child sibling index, retains old meaning and expected zero',
 'new_first_active_enemy_pool_index':'Sibling index of first active enemy, distinct quantity',
 'sequence_derivation':'Frozen night_world.tscn prewarms 184; ObjectPool.prewarm appends in tree order; acquire pops back; 180 stress spawns therefore acquire indices 183..4. Moth replacement releases and immediately reacquires the same last free node. No production order changed.',
 'validation':'Record initial active sequence; compare all three behavior states at 120/360/600 to baseline and expected LIFO sequence; each 4Hz rendered observation must retain initial sequence and 180 active/184 resident, first pool child index zero.',
 'rejected_samples_reused':False,'changes':changes}
(OUT/'pool_contract_correction.json').write_bytes(json.dumps(record,indent=2).encode('utf-8'))
print('Corrected field meaning and added full active-index observation; production untouched.')
