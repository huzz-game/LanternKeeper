from pathlib import Path
import hashlib
import json
import shutil
from PIL import ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FONT = ROOT / 'assets/fonts/noto_sans_sc/noto_sans_sc.ttf'
REL = 'ui/run_end/reference_result/photo_button/photo_button.tscn'
scale = 1672 / 1280
result = {'status': 'offline_predictions_not_engine_captures', 'engine_started': False,
          'font': 'Noto Sans SC existing variable font, existing weight550',
          'font_sha256': hashlib.sha256(FONT.read_bytes()).hexdigest(),
          'method': 'Pillow FreeType metrics plus calibrated actual22 bright bounds. Godot TextServer rasterization and pixel rounding may differ.',
          'target_reference_bounds': [443, 719, 596, 748], 'variants': []}
for size in [22, 23, 24]:
    font = ImageFont.truetype(str(FONT), size)
    font.set_variation_by_axes([550])
    ascent, descent = font.getmetrics()
    glyph_box = font.getbbox('保存花海图')
    # Calibrate vertical position against the actual engine22 screenshot, not a Pillow render.
    dy = (glyph_box[1] - 7 - ((ascent + descent) - 33) / 2) * scale
    width = 141 * size / 22
    height = 27 * size / 22
    left = 449 - 5 * scale
    top = 723 + dy
    entry = {'font_size': size, 'pillow_advance': font.getlength('保存花海图'),
             'pillow_glyph_bbox': glyph_box, 'pillow_ascent_descent': [ascent, descent],
             'predicted_bright_bounds_1672': [left, top, left+width, top+height],
             'vertical_margins': {'normal_hover_disabled': [7, 7], 'pressed': [9, 5]},
             'icon_vertical_shift': 0}
    if size != 22:
        dest = HERE / f'proposal_font{size}'
        assert not dest.exists()
        shutil.copytree(HERE / 'proposal/files', dest / 'files')
        path = dest / 'files' / REL
        scene = path.read_text(encoding='utf-8')
        scene = scene.replace('alignment = 0', f'theme_override_font_sizes/font_size = {size}\nalignment = 0')
        path.write_text(scene, encoding='utf-8', newline='\n')
        entry['scene_sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
    result['variants'].append(entry)
result['vertical_tradeoff'] = {
    'font24_top5_bottom9_prediction': [left, top-2*scale, left+width, top+height-2*scale],
    'icon_also_moves_y': -2*scale,
    'decision': 'Do not choose this shared-margin adjustment: it shifts the already near-reference icon upward. First engine choice is24 with original7/7 normal margins; glyph width is closest, vertical mismatch remains explicitly open.'}
result['next_window_proposal'] = ['Preserve old trial unchanged.',
    'Validate frozen position22 normal at both sizes as causal control.',
    'Validate font24 original vertical margins at both sizes in four native states, with same input/export/geometry/import gates.',
    'No font23 engine batch unless24 evidence justifies it. No production merge before visual review.']
(HERE / 'font_predictions.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
print(json.dumps(result, indent=2))
