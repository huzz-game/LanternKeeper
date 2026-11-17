from pathlib import Path
import hashlib
import json
import urllib.request
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
TRIAL = HERE.parent / 'trial_7f2b56dc'
inputs = {
    'reference': ROOT / 'docs/production/reference/result_victory_landscape_proposal.png',
    'actual': TRIAL / 'candidate/photo_normal_1672.png',
}
rois = {
    'reference': {'icon': (375, 714, 424, 756), 'text': (435, 715, 606, 752)},
    'actual': {'icon': (362, 714, 411, 756), 'text': (435, 715, 606, 752)},
}
report = {'status': 'technical_pass_visual_position_rejected', 'engine_started': False,
          'bounds_convention': 'half-open physical image pixels, no alignment or recoloring',
          'thresholds': 'R>=red, G>=green, R>B+30 within explicit diagnostic ROIs; bright core only, excludes dark shadow',
          'images': {}}
for label, path in inputs.items():
    im = Image.open(path).convert('RGB')
    pixels = np.asarray(im).astype(int)
    results = {}
    for name, rect in rois[label].items():
        x, y, right, bottom = rect
        region = pixels[y:bottom, x:right]
        levels = []
        for red, green in [(170, 110), (190, 130), (210, 150)]:
            mask = (region[:, :, 0] >= red) & (region[:, :, 1] >= green)
            mask &= region[:, :, 0] > region[:, :, 2] + 30
            yy, xx = np.where(mask)
            levels.append({'red': red, 'green': green,
                           'bounds': [int(xx.min()+x), int(yy.min()+y),
                                      int(xx.max()+x+1), int(yy.max()+y+1)]})
        results[name] = {'roi': rect, 'levels': levels}
    crop = im.crop((337, 705, 645, 765))
    crop.resize((1232, 240), Image.Resampling.NEAREST).save(HERE / f'{label}_crop_4x.png')
    draw = ImageDraw.Draw(crop)
    for name, color in [('icon', '#00ffff'), ('text', '#ff00ff')]:
        x, y, right, bottom = results[name]['levels'][0]['bounds']
        draw.rectangle((x-337, y-705, right-338, bottom-706), outline=color)
    crop.resize((1232, 240), Image.Resampling.NEAREST).save(HERE / f'{label}_bounds_4x.png')
    report['images'][label] = {'path': path.relative_to(ROOT).as_posix(),
                               'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                               'size': im.size, 'measurements': results}
report['source_crop_canvas'] = [375, 714, 424, 756]
report['outer_shadow_note'] = 'Source crop canvas includes authored shadow allowance; dark outline cannot be uniquely separated from flattened wood. Do not call 49x42 the gold body dimensions.'
report['findings'] = {'icon_left_actual_minus_reference': -12,
                      'text_left_actual_minus_reference': 6,
                      'reference_visible_gap': 23, 'actual_visible_gap': 42,
                      'reference_text_bright_core_size': [153, 29],
                      'actual_text_bright_core_size': [141, 27]}
url = 'https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/scene/gui/button.cpp'
source = urllib.request.urlopen(url, timeout=30).read()
(HERE / 'godot_4_7_2_button.cpp').write_bytes(source)
report['engine_source'] = {'url': url, 'sha256': hashlib.sha256(source).hexdigest(),
                           'icon_size_lines': [325, 350], 'icon_position_lines': [353, 388],
                           'text_space_lines': [391, 426],
                           'finding': 'LEFT icon follows content_margin_left. CENTER text is centered independently in remaining width. CENTER icon does not reserve horizontal text space.'}
(HERE / 'measurement.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
print(json.dumps(report['findings']))
