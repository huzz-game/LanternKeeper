from pathlib import Path
import hashlib
import json
import shutil

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
RUN = HERE/'final_baseline_gate'
SOURCE = HERE/'baseline_trial/source'
DEST = ROOT/'docs/reviews/2026_11_18_result_photo_final_candidate'
assert not DEST.exists()
DEST.mkdir(parents=True)
(DEST/'.gitattributes').write_text('* -text\n',encoding='utf-8')
files = {}
def copy(source,rel):
    target = DEST/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(source,target)
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    assert hashlib.sha256(target.read_bytes()).hexdigest() == digest
    files[rel] = {'source':source.relative_to(ROOT).as_posix(),'sha256':digest}
for path in RUN.rglob('*'):
    if path.is_file():
        copy(path,'raw/'+path.relative_to(RUN).as_posix())
for variant in ['margin6_trial','baseline_trial']:
    for path in (HERE/variant).rglob('*'):
        if path.is_file() and 'source' not in path.relative_to(HERE/variant).parts:
            copy(path,'single_frame_controls/'+variant+'/'+path.relative_to(HERE/variant).as_posix())
for path in (HERE/'font_api_review').iterdir():
    if path.is_file():
        copy(path,'font_api/'+path.name)
for name in ['run_margin6_normal.py','run_baseline_normal.py','run_final_baseline_gate.py',
             'verify_final_baseline_gate.py','archive_final_candidate.py']:
    copy(HERE/name,'tools/'+name)
prefix = 'ui/run_end/reference_result/photo_button'
names = ['ui/run_end/reference_result/reference_result.tscn',prefix+'/photo_button.tscn',
         prefix+'/photo_font.tres',prefix+'/art/photo_icon.png',prefix+'/art/photo_icon.png.import']
manifest = {'status':'root_reviewed_all_eight_frames_approved_local_merge_pending_production_copy',
    'full_page_reference_status':'FAIL', 'production_files':{},
    'why_five_not_four':'Godot-generated PNG import sidecar is required to retain fix_alpha_border=false; otherwise importer changes RGB.',
    'reference_sha256':'fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe',
    'candidate_origin':'Frozen isolated source; no global font, behavior script or original15 connections changed',
    'verification':'13 tests, strict scoped validation, inspect host15 connections/prefab1 node, all8 real input captures, exact geometry/data and export bytes, Photo outside0 pixels, imported RGBA exact',
    'wrapper_correction':'Raw failed_stop retained; postprocess_verified verifies IEEE754 float32 bytes for -.075, no engine rerun or pixel-threshold relaxation',
    'concurrency':'Root allowed separate QA headless snapshot checks; this is fixed-state visual/functional evidence, not performance measurement'}
for name in names:
    copy(SOURCE/name,'candidate_files/'+name)
    before = ROOT/name
    manifest['production_files'][name] = {'before_sha256':hashlib.sha256(before.read_bytes()).hexdigest() if before.exists() else None,
                                          'after_sha256':hashlib.sha256((SOURCE/name).read_bytes()).hexdigest()}
assert manifest['production_files'][names[0]]['before_sha256'] == '04049dfa63d7652bd0fafdc2f20dc0b6515082fb0ce4af2a6bd3fa2d5bc6c336'
license_append = '''
### 2026-11-18 结算保存花海图按钮

- `ui/run_end/reference_result/photo_button/art/photo_icon.png`：从已批准的 AI 界面原稿
  `docs/production/reference/result_victory_landscape_proposal.png` 的 `(375,714,49,42)`
  区域保留原始 RGB，叠加项目另行绘制的几何覆盖率 alpha；不是恢复原始透明图层。
  原稿 SHA256 为 `fb1b0989c8f80788ee35f19537bdeacd757bef30175a133eaa1f219d02c585fe`；
  图标 SHA256 为 `f7ec59a647187fca6553bed87f37708a15a1520e2853c83a1f7941aac66daca2`。
  采用原稿像素的版本没有重新生图或下载第三方素材；未采用先前被拒绝的生图候选。
- Photo 局部字体资源复用既有 Noto Sans SC 与 weight550，只设置本按钮字号和基线，
  不替换全局字体。图标导入保留 `process/fix_alpha_border=false`，导入 RGBA 已核对一致。
- 来源及轮廓见 [原稿图标记录](reviews/2026_11_18_result_photo_icon_direct/README.md)，
  五个资源文件、四态双尺寸输入/导出验证及所有失败链路见
  [Photo 最终候选](reviews/2026_11_18_result_photo_final_candidate/README.md)。
  按既有预生成 AI 内容规则披露。本次只接受 Photo 局部修正；完整页面严格原稿比较仍未通过。
'''
(DEST/'asset_license_append.md').write_text(license_append,encoding='utf-8')
(DEST/'production_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
(DEST/'raw_files.json').write_text(json.dumps(files,indent=2),encoding='utf-8')
(DEST/'README.md').write_text('''# Photo final local candidate — root reviewed all eight frames

The final candidate uses the originalRGB icon with authored coverage in a real native Button, left alignment,14 separation,29 horizontal margins,24 font,6/6 normal vertical margins and8/4 pressed margins. A Photo-only FontVariation retains Noto Sans SC weight550 and baseline_offset=-0.075. Global font, scripts, native inputs and15 host connections remain unchanged.

Full result-page captures at1280x720 and1672x941 cover normal/focus/pressed/disabled.13 tests, strict scoped validation, scene inspection, Tab/Enter/gamepad/mouse/disabled actions passed. Every actual Photo rectangle is[258,539,236,47], map/data/slots are unchanged, exported images are byte-identical to baseline, and pixels outside Photo changed0 in every state. Imported icon RGBA remains exact. Root personally reviewed and accepted all eight frames for this local feature.

At1672, icon bright bounds are[378,717,419,750), preserving the position22 control. Text bounds are[442,719,596,749) at the low threshold,[442,719,596,748) at the middle threshold,[443,719,596,748) at the high threshold. Reference bright text bounds are[443,719,596,748). Edge AA, glyph shapes and reference shadow are not pixel-identical.

Strict full-page tools/visual_compare.py remains FAIL: MAE29.2171861944, SSIM0.4735379043, unchanged defaults, no transform, no exclusions,100% coverage. Raw report, difference/overlay and Photo/icon/caption region metrics are preserved. Local acceptance does not change full-page visual status or establish commercial final acceptance.

The initial Python postprocessor compared the serialized Godot float32 value-0.0750000029802322 with the Python float64 literal-0.075 and failed after all engine captures completed. Original report.json remains failed_stop. postprocess_verified.json records exact float32 byte comparison and reruns only offline checks; no engine rerun or pixel gate relaxation occurred.

Earlier archives preserve rejected native position, graphics-cache initialization failure, direct CLI-exit audio leak, and font24 height49 failure. The selected6/6 margins restore height47, while the Photo-only baseline offset moves glyphs without moving icon or frame. Standalone startup images are separately labeled and never replace the full result-page evidence.

production_manifest.json lists five resources with before/after hashes: host, prefab, local font, icon, generated import sidecar. The sidecar is required to prevent importer RGB rewriting. asset_license_append.md is a proposed append to the shared source register. Production copy/import verification is a separate subsequent step.

raw_files.json maps exact preserved bytes to original paths. The local .gitattributes prevents text normalization. Separate QA headless work was permitted concurrently; these are functional/visual checks, not machine-idle performance measurements.
''',encoding='utf-8')
print(json.dumps({'archive':str(DEST),'raw_files':len(files),'production_files':manifest['production_files']},indent=2))
