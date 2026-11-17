from pathlib import Path
from PIL import Image
import hashlib,json,shutil,difflib
import numpy as np

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
FILES=HERE/'files';assert not FILES.exists()
PREFIX='ui/run_end/reference_result/photo_button'
MAIN='ui/run_end/reference_result/reference_result.tscn'
SOURCE=ROOT/'build/result_landscape/photo_icon_direct'
rgb=np.asarray(Image.open(SOURCE/'photo_rgb.png'))
coverage=np.asarray(Image.open(SOURCE/'photo_coverage.png'))
icon=np.asarray(Image.open(SOURCE/'authored_coverage_preview.png'))
assert np.array_equal(icon[:,:,:3],rgb) and np.array_equal(icon[:,:,3],coverage)
target=FILES/PREFIX/'art/photo_icon.png';target.parent.mkdir(parents=True)
shutil.copyfile(SOURCE/'authored_coverage_preview.png',target)
scene='''[gd_scene format=3]

[ext_resource type="Theme" path="res://ui/run_end/reference_result/result_theme.tres" id="Theme"]
[ext_resource type="Texture2D" path="res://ui/run_end/reference_result/photo_button/art/photo_icon.png" id="Icon"]

[node name="PhotoButton" type="Button"]
texture_filter = 2
custom_minimum_size = Vector2(236, 47)
offset_right = 236.0
offset_bottom = 47.0
theme = ExtResource("Theme")
theme_override_constants/h_separation = 8
theme_override_constants/icon_max_width = 37
text = "保存花海图"
icon = ExtResource("Icon")
expand_icon = true
'''
(FILES/PREFIX/'photo_button.tscn').write_text(scene,encoding='utf-8')
host=(ROOT/MAIN).read_bytes();newline=b'\r\n' if b'\r\n' in host else b'\n'
marker=b'[ext_resource type="PackedScene" path="res://ui/run_end/reference_result/result_flower_map.tscn" id="Map"]'
assert host.count(marker)==1
ext=f'[ext_resource type="PackedScene" path="res://{PREFIX}/photo_button.tscn" id="PhotoButton"]'.encode()
patched=host.replace(marker,ext+newline+marker)
old=b'[node name="Photo" type="Button" parent="Margin/Frame/Column/Body/Left/PhotoRow" unique_id=1586910187]'
new=b'[node name="Photo" parent="Margin/Frame/Column/Body/Left/PhotoRow" unique_id=1586910187 instance=ExtResource("PhotoButton")]'
assert patched.count(old)==1;patched=patched.replace(old,new)
text_line='text = "▧  保存花海图"'.encode()+newline
assert patched.count(text_line)==1;patched=patched.replace(text_line,b'')
target=FILES/MAIN;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(patched)
diff='\n'.join(difflib.unified_diff(host.decode().splitlines(),patched.decode().splitlines(),fromfile='production/'+MAIN,tofile='candidate/'+MAIN,lineterm=''))+'\n'
(HERE/'host.diff').write_text(diff,encoding='utf-8')
manifest={'status':'offline_candidate_not_engine_validated_not_production',
    'base_host_sha256':hashlib.sha256(host).hexdigest(),'source_rgb_exact':True,'coverage_exact':True,
    'native_texture_size':[49,42],'button_minimum_size':[236,47],
    'icon_sizing':'Native Button expand_icon preserves aspect; max width37, available content height33; actual draw rect must be measured in engine.',
    'production_files':{f.relative_to(FILES).as_posix():hashlib.sha256(f.read_bytes()).hexdigest() for f in FILES.rglob('*') if f.is_file()},
    'input_behavior':'Original native Button, path/unique name, scene connection, keyboard/gamepad/mouse behavior retained; no new input code or child hit targets.',
    'import_required':'Generate import sidecar in next released window, then explicitly set process/fix_alpha_border=false before final reimport/capture; audit imported RGBA versus source.',
    'limitations':['Authored coverage, not recovered original alpha.','Mixed dark wood/outer-shadow RGB may leave a seam.',
        'Native filtering must be reviewed at both actual resolutions.','Centered icon/text composition and four draw states still require engine evidence.'],
    'engine_started':False}
(HERE/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps(manifest,indent=2,ensure_ascii=False))
