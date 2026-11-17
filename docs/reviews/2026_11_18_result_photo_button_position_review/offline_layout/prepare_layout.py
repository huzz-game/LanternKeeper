from pathlib import Path
import hashlib
import json
import re
import shutil

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
DEST = HERE / 'proposal'
assert not DEST.exists(), 'Do not overwrite a prepared candidate.'
shutil.copytree(HERE.parent / 'files', DEST / 'files')
relative = 'ui/run_end/reference_result/photo_button/photo_button.tscn'
theme_path = ROOT / 'ui/run_end/reference_result/result_theme.tres'
theme = theme_path.read_text(encoding='utf-8')
blocks = re.split(r'(?=\[sub_resource |\[resource\])', theme)
selected = []
for resource_id in ['WoodTexture', 'Normal', 'Hover', 'Pressed', 'Disabled']:
    block = next(b for b in blocks if re.match(r'\[sub_resource [^\n]*id="'+resource_id+r'"\]', b))
    if resource_id != 'WoodTexture':
        assert block.count('content_margin_left = 20.0') == 1
        assert block.count('content_margin_right = 20.0') == 1
        block = block.replace('content_margin_left = 20.0', 'content_margin_left = 29.0')
        block = block.replace('content_margin_right = 20.0', 'content_margin_right = 29.0')
    selected.append(block.strip())
path = DEST / 'files' / relative
original = path.read_text(encoding='utf-8')
scene = original.replace('[node name="PhotoButton"',
    '[ext_resource type="Texture2D" path="res://ui/run_end/reference_result/art/result_parts.png" id="Atlas"]\n\n'
    + '\n\n'.join(selected) + '\n\n[node name="PhotoButton"')
scene = scene.replace('theme_override_constants/h_separation = 8',
                      'theme_override_constants/h_separation = 14')
scene = scene.replace('text = "保存花海图"',
    '\n'.join(f'theme_override_styles/{state} = SubResource("{resource}")'
              for state, resource in [('normal', 'Normal'), ('hover', 'Hover'),
                                      ('pressed', 'Pressed'), ('disabled', 'Disabled')])
    + '\nalignment = 0\ntext = "保存花海图"')
path.write_text(scene, encoding='utf-8', newline='\n')
manifest = {
    'status': 'offline_layout_proposal_not_engine_verified_not_production',
    'engine_started': False,
    'changes': {'alignment': 'LEFT', 'icon_alignment': 'unchanged LEFT',
                'h_separation': [8, 14], 'style_horizontal_margins': [20, 29]},
    'style_copy_source_sha256': hashlib.sha256(theme_path.read_bytes()).hexdigest(),
    'style_preservation': 'Four original native StyleBoxTexture states copied verbatim except left/right content margins. Texture region, modulate, top/bottom margins, inherited focus remain unchanged.',
    'prediction_1672': {'icon_shift_x_approx': 11.75625, 'text_shift_x_approx': -6.53125},
    'limitations': ['Matches reference starting positions approximately; not mathematical group centering.',
                    'Font remains22. Reference glyph width/height and vertical position differ.',
                    'Engine pixel rounding, all draw states, inputs and minimum geometry must be rechecked.',
                    'Original49x42 texture rounds to37x32 logical in native Button, causing slight aspect rounding already present in previous candidate.'],
    'files': {p.relative_to(DEST/'files').as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
              for p in (DEST/'files').rglob('*') if p.is_file()},
}
(DEST / 'manifest.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')
print(json.dumps(manifest, indent=2))
