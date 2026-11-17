from pathlib import Path
import json,hashlib,shutil,math,struct
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
RUN=HERE/'final_baseline_gate'
SOURCE=HERE/'baseline_trial/source'
BASELINE=HERE.parent/'trial_7f2b56dc/baseline'
MAIN='ui/run_end/reference_result/reference_result.tscn'
captures=RUN/'full_font24'
report=json.loads((RUN/'report.json').read_text(encoding='utf-8'))
assert report['status']=='failed_stop'
assert report['steps'][-1]['name']=='full_font24' and report['steps'][-1]['normal_exit']
report['original_report']='report.json retained unchanged'
report['wrapper_correction']='Python equality compared float64 decimal -.075 to Godot float32 -.0750000029802322. Verify exact IEEE754 float32 bytes instead; no engine rerun or pixel threshold change.'
data = json.loads((captures/'capture_manifest.json').read_text(encoding='utf-8'))
baseline = json.loads((BASELINE/'capture_manifest.json').read_text(encoding='utf-8'))
assert len(data['captures']) == 8
shutil.copyfile(SOURCE/MAIN, captures/'host.tscn')
checks = []
for row in data['captures']:
    prior = next(x for x in baseline['captures'] if x['file'] == row['file'])
    for key in ['geometry', 'slots', 'overlay_nodes', 'map_frame_style', 'actual_progress_sha256',
                'actual_progress_cells', 'map_viewport', 'world_fully_inside']:
        assert row[key] == prior[key], (row['file'], key)
    assert row['geometry']['Photo']['rect'][2:] == [236.0,47.0]
    assert struct.pack('<f',row['font_baseline_offset'])==struct.pack('<f',-0.075) and row['font_resource'].endswith('/photo_font.tres')
    assert row['font_size'] == 24 and row['h_separation'] == 14 and row['text_alignment'] == 0
    assert row['button_text'] == '保存花海图' and row['icon_size'] == [49,42]
    assert row['icon_max_width'] == 37 and row['expand_icon']
    for key in ['mouse_activation_passed', 'disabled_did_not_activate',
                'keyboard_gamepad_activation_passed', 'tab_focus_reached_button']:
        if key in row:
            assert row[key] and prior[key]
    before = np.asarray(Image.open(BASELINE/row['file']))
    after = np.asarray(Image.open(captures/row['file']))
    changed = np.any(before != after, axis=2)
    x,y,w,h = row['geometry']['Photo']['rect']
    sx,sy = row['viewport'][0]/1280,row['viewport'][1]/720
    bounds = [math.floor(x*sx),math.floor(y*sy),math.ceil((x+w)*sx),math.ceil((y+h)*sy)]
    allowed = np.zeros(changed.shape,dtype=bool)
    allowed[bounds[1]:bounds[3],bounds[0]:bounds[2]] = True
    outside = int((changed & ~allowed).sum())
    assert outside == 0, (row['file'], 'outside_Photo', outside)
    checks.append({'file':row['file'], 'outside_Photo':outside,
                   'changed_pixels':int(changed.sum()), 'geometry_data_input_passed':True})
for width in [1280,1672]:
    assert (BASELINE/f'export_photo_{width}.png').read_bytes() == (captures/f'export_photo_{width}.png').read_bytes()
report.update(status='full_eight_state_technical_pass_pending_visual_review', checks=checks)
report['engine_rerun']=False
(RUN/'postprocess_verified.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps({'status':report['status'],'checks':report['checks']},indent=2))
