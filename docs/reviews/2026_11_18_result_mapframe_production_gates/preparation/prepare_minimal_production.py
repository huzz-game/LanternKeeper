from pathlib import Path
import hashlib,json,re,shutil,difflib

BASE=Path(__file__).resolve().parent;ROOT=BASE.parents[2]
OUT=BASE/'minimal_production';assert not OUT.exists();OUT.mkdir()
FILES=OUT/'files';MAIN='ui/run_end/reference_result/reference_result.tscn'
PREFIX='ui/run_end/reference_result/map_frame'
OLD_PREFIX='ui/run_end/reference_result/frame_candidate'
SELECTED=BASE/'direct_trial_f121f069/source'/OLD_PREFIX
host=(ROOT/MAIN).read_bytes();newline=b'\r\n' if b'\r\n' in host else b'\n'
marker=b'[ext_resource type="PackedScene" path="res://ui/run_end/reference_result/result_flower_map.tscn" id="Map"]'
assert host.count(marker)==1
ext=f'[ext_resource type="PackedScene" path="res://{PREFIX}/map_frame.tscn" id="MapFrameDecoration"]'.encode()
patched=host.replace(marker,ext+newline+marker)
start=patched.index(b'[sub_resource type="StyleBoxFlat" id="Inset"]')
end=patched.index(b'\n[sub_resource',start)
before=patched[start:end];after=before
for side in ['left','top','right','bottom']:
    old=f'border_width_{side} = 2'.encode();assert after.count(old)==1
    after=after.replace(old,f'border_width_{side} = 0'.encode())
patched=patched[:start]+after+patched[end:]
node='''[node name="FrameDecoration" parent="Margin/Frame/Column/Body/Left/MapFrame/FlowerMap" instance=ExtResource("MapFrameDecoration")]
layout_mode = 1
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = -5.0
offset_top = -5.0
offset_right = 5.0
offset_bottom = 5.0

'''.replace('\n',newline.decode()).encode()
marker=b'[node name="MapEmpty"';assert patched.count(marker)==1
patched=patched.replace(marker,node+marker)
target=FILES/MAIN;target.parent.mkdir(parents=True);target.write_bytes(patched)
prefab=(BASE/'direct_prefab_fix/rim_only/frame_overlay.tscn').read_bytes()
prefab=re.sub(rb'\[ext_resource[^\n]*id="Shadow"\]\r?\n',b'',prefab,count=1)
prefab=re.sub(rb'\[node name="Shadow"[^\n]*\]\r?\n.*?(?=\[node name="TopLeft")',b'',prefab,count=1,flags=re.S)
prefab=prefab.replace(OLD_PREFIX.encode(),PREFIX.encode())
assert b'Shadow' not in prefab and prefab.count(b'[node ')==9
target=FILES/PREFIX/'map_frame.tscn';target.parent.mkdir(parents=True);target.write_bytes(prefab)
names=['top_left','top_right','bottom_left','bottom_right','top','bottom','left','right']
for name in names:
    for kind in ['rgb','coverage']:
        original=SELECTED/'art'/f'{name}_{kind}.png'
        target=FILES/PREFIX/'art'/original.name;target.parent.mkdir(exist_ok=True)
        shutil.copyfile(original,target)
    original=SELECTED/'materials'/f'{name}.tres'
    target=FILES/PREFIX/'materials'/original.name;target.parent.mkdir(exist_ok=True)
    target.write_bytes(original.read_bytes().replace(OLD_PREFIX.encode(),PREFIX.encode()))
shutil.copyfile(SELECTED/'geometry_coverage.gdshader',FILES/PREFIX/'geometry_coverage.gdshader')
diff=''.join(difflib.unified_diff(host.decode().splitlines(True),patched.decode().splitlines(True),fromfile='production/'+MAIN,tofile='candidate/'+MAIN))
(OUT/'host.diff').write_text(diff,encoding='utf-8')
old_prefab=(BASE/'direct_prefab_fix/rim_only/frame_overlay.tscn').read_text(encoding='utf-8')
diff='\n'.join(difflib.unified_diff(old_prefab.splitlines(),prefab.decode().splitlines(),fromfile='selected/frame_overlay.tscn',tofile='candidate/map_frame.tscn',lineterm=''))+'\n'
(OUT/'prefab.diff').write_text(diff,encoding='utf-8')
manifest={'status':'prepared_offline_no_engine_no_production_write','selected_stage':'direct_trial_f121f069/direct_rim',
    'base_host_sha256':hashlib.sha256(host).hexdigest(),'host_changes':['one external scene reference','Inset four border widths 2 -> 0','one static FrameDecoration instance'],
    'preserved_style':['all original Inset properties except four border widths, including shadow_size3 and border_color'],
    'selected_style_difference':'Selected experimental scene rebuilt the StyleBox and had default border_color. Candidate preserves production border_color with all border widths0; pixel equivalence still must be demonstrated.',
    'removed':['unused hidden Shadow node','unused shadow texture reference','reconstructed shadow bitmap','all cutout/import/swatches and diagnostic material artifacts'],
    'files':{p.relative_to(FILES).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in FILES.rglob('*') if p.is_file()},
    'uid_status':'New shader uid must be engine-generated and included after import; none invented.',
    'required_validation':['lint/import/inspect paths and connections','strict project validate0error0warning','exact selected four-frame RGBA/export regression','full result states at both sizes','relevant tests and standalone/smoke diagnostics'],
    'whole_screen_visual_gate':'FAIL remains; root approval is local direct_rim only'}
assert len(manifest['files'])==27
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps({'prepared':str(OUT),'production_files':len(manifest['files']),'nodes':9,'engine_started':False},indent=2))
