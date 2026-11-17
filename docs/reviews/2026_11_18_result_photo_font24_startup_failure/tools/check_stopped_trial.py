from pathlib import Path
from PIL import Image
import numpy as np
import json
import math

HERE = Path(__file__).resolve().parent
RUN = HERE / 'engine_trial_d5003362'
OLD = HERE.parent / 'trial_7f2b56dc'
actual = json.loads((RUN/'position22/capture_manifest.json').read_text(encoding='utf-8'))
baseline = json.loads((OLD/'baseline/capture_manifest.json').read_text(encoding='utf-8'))
checks = []
for row in actual['captures']:
    prior = next(x for x in baseline['captures'] if x['file'] == row['file'])
    for key in ['geometry', 'slots', 'overlay_nodes', 'map_frame_style',
                'actual_progress_sha256', 'actual_progress_cells', 'map_viewport', 'world_fully_inside']:
        assert row[key] == prior[key], key
    before = np.asarray(Image.open(OLD/'baseline'/row['file']))
    after = np.asarray(Image.open(RUN/'position22'/row['file']))
    diff = np.any(before != after, axis=2)
    x, y, width, height = row['geometry']['Photo']['rect']
    sx, sy = row['viewport'][0]/1280, row['viewport'][1]/720
    bounds = [math.floor(x*sx), math.floor(y*sy), math.ceil((x+width)*sx), math.ceil((y+height)*sy)]
    allowed = np.zeros(diff.shape, dtype=bool)
    allowed[bounds[1]:bounds[3], bounds[0]:bounds[2]] = True
    outside = int((diff & ~allowed).sum())
    assert outside == 0
    checks.append({'file':row['file'], 'outside_Photo':outside,
                   'changed_pixels':int(diff.sum()), 'geometry_data_passed':True})
pixels = np.array(Image.open(RUN/'position22/photo_normal_1672.png').convert('RGB')).astype(int)
results = {}
for name, rect in [('icon',(375,714,424,756)), ('text',(435,715,606,752))]:
    x,y,right,bottom = rect
    region = pixels[y:bottom,x:right]
    levels = []
    for red,green in [(170,110),(190,130),(210,150)]:
        mask = (region[:,:,0]>=red)&(region[:,:,1]>=green)&(region[:,:,0]>region[:,:,2]+30)
        yy,xx = np.where(mask)
        levels.append({'red':red,'green':green,'bounds':[int(xx.min()+x),int(yy.min()+y),int(xx.max()+x+1),int(yy.max()+y+1)]})
    results[name] = levels
review = {'status':'font24_graphics_initialization_failed_no_capture_no_retry',
    'position22_offline_checks':checks, 'position22_bright_bounds':results,
    'font24_error':'Condition err != OK at drivers/gles3/shader_gles3.cpp:802; stopped immediately by error guard',
    'font24_geometry':'unobserved; earlier speculative script assertion/minimum-height diagnosis withdrawn',
    'font24_tests':'13 passed, strict scoped validation and inspect passed; not visual acceptance',
    'production_unchanged':True, 'engine_window':'released',
    'position22_export_input_limit':'Normal-only control does not activate button/export. Those remain untested in this new position candidate.',
    'offline_helper_correction':'First ad-hoc post-stop read used default GBK and failed decoding UTF8 manifest. This saved helper explicitly reads UTF8; no engine retry or evidence change.'}
(RUN/'post_stop_review.json').write_text(json.dumps(review,indent=2), encoding='utf-8')
print(json.dumps(review,indent=2))
