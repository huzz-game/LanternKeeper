from pathlib import Path
import sys,json,hashlib
root=Path('E:/code/huzz-game/LanternKeeper'); base=Path(__file__).resolve().parent
sys.path.insert(0,str(root/'tools'))
from release_gate import tree_manifest,verify_output
sys.path.insert(0,'C:/Users/wps/AppData/Local/Temp/lantern_preview_pillow')
from PIL import Image
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
owned=['entities/enemies/shadows/'+x for x in ['shadow_enemy.gd','shadow_enemy.tscn','enemy_instance_flash.gdshader','enemy_instance_flash.gdshader.uid','enemy_instance_flash.tres']]
report={'ok':False,'owned':{},'lifecycle':{},'images':[],'strict_logs':[]}
configs=[]
for label in ('baseline','candidate'):
    source=base/label
    assert tree_manifest(source)==json.loads((base/'reports_pair_prepare'/f'{label}_manifest.json').read_text())
    data=json.loads((base/'reports_visual'/label/'lifecycle.json').read_text())
    rows=data['rows']; assert len(rows)==20
    assert {r['cycle'] for r in rows}==set(range(10))
    assert all(r['pool_ids']==rows[0]['pool_ids'] and r['world_id']==rows[0]['world_id'] and r['instantiated']==184 for r in rows)
    assert len(set(rows[0]['pool_ids']))==184
    assert all(r['active']==(180 if r['phase']=='active' else 0) for r in rows)
    configs.append(data['mover_config'])
    report['lifecycle'][label]={'cycles':10,'same_pool_ids':True,'instantiated':184,'active':180,'menu_active':0,'source_unchanged':True}
    for path in (base/'reports_visual'/label).glob('*.png'):
        im=Image.open(path).convert('RGBA'); assert im.size==(1280,720)
        extrema=im.getextrema(); assert any(lo!=hi for lo,hi in extrema[:3])
        report['images'].append({'file':str(path.relative_to(base)),'size':im.size,'sha256':sha(path)})
assert configs[0]==configs[1]; report['mover_and_shadow_unchanged']=configs[0]
for relative in owned:
    assert (root/relative).read_bytes()==(base/'candidate'/relative).read_bytes()
    report['owned'][relative]=sha(root/relative)
assert not (root/'components/enemy_shadow_batches').exists()
for folder in ('reports_production','reports_pair_prepare','reports_visual'):
    for log in (base/folder).rglob('*.log'):
        verify_output(log.read_text(encoding='utf-8',errors='replace'),0,False)
        report['strict_logs'].append({'file':str(log.relative_to(base)),'sha256':sha(log),'passed':True})
report['checker_sha256']=sha(root/'tools/release_gate.py')
pixels=json.loads((base/'reports_visual/summary.json').read_text()); assert pixels['ok']
assert len(pixels['comparisons'])==6 and all(x['different_pixels']==0 for x in pixels['comparisons'])
report['rgba_zero_pairs']=6; report['ok']=True
(base/'final_verification.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'ok':True,'rgba_zero_pairs':6,'cycles_per_side':10,'strict_logs':len(report['strict_logs']),'owned_files':len(owned),'configs_equal':True}))
