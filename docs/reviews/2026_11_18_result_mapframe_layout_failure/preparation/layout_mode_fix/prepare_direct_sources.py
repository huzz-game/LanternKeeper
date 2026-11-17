from pathlib import Path
import hashlib,json,difflib,re

HERE=Path(__file__).resolve().parent
BASE=HERE.parent
OUT=BASE/'direct_prefab_fix'
assert not OUT.exists(), 'Never overwrite prepared evidence'
OUT.mkdir()
host=(BASE/'layout_trial_ebde35e3/fixed_rim/source_scene.tscn').read_bytes()
prefab=(HERE/'frame_overlay.tscn').read_bytes()
assert host.count(b'shadow_size = 3')==1
assert prefab.count(b'visible = false')==1
assert not re.search(rb'parent="[^"\n]*FrameDecoration"',host)
shadow_host=host.replace(b'shadow_size = 3',b'shadow_size = 0')
shadow_prefab=prefab.replace(b'visible = false',b'visible = true')
manifest={'status':'prepared_offline_no_engine','only_changes':[
    'Host MapFrame StyleBox shadow_size 3 -> 0',
    'Prefab Shadow.visible false -> true'], 'nested_child_overrides_in_host':False,'files':{}}
for phase,h,p in [('rim_only',host,prefab),('rim_shadow',shadow_host,shadow_prefab)]:
    folder=OUT/phase;folder.mkdir()
    for name,data in [('host.tscn',h),('frame_overlay.tscn',p)]:
        (folder/name).write_bytes(data)
        manifest['files'][f'{phase}/{name}']=hashlib.sha256(data).hexdigest()
for name,a,b in [('host',host,shadow_host),('frame_overlay',prefab,shadow_prefab)]:
    diff=''.join(difflib.unified_diff(a.decode().splitlines(True),b.decode().splitlines(True),
        fromfile=f'rim_only/{name}.tscn',tofile=f'rim_shadow/{name}.tscn'))
    (OUT/f'{name}.diff').write_text(diff,encoding='utf-8')
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps(manifest,indent=2))
