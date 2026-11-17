from pathlib import Path
from datetime import datetime, timezone
import difflib
import hashlib
import json
import shutil

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
RUN = HERE/'engine_trial_d5003362'
DEST = ROOT/'docs/reviews/2026_11_18_result_photo_font24_startup_failure'
assert not DEST.exists()
report = json.loads((RUN/'report.json').read_text(encoding='utf-8'))
cache = RUN/'isolated/roaming/Godot/app_userdata/Lantern Keeper/shader_cache'
def long_path(path):
    return Path('\\\\?\\'+str(path.resolve()))

inventory = []
for path in sorted(long_path(cache).rglob('*')):
    stat = path.stat()
    inventory.append({'path':str(path)[4:], 'relative':path.relative_to(long_path(RUN)).as_posix(),
        'length':len(str(path))-4, 'kind':'directory' if path.is_dir() else 'file',
        'bytes':stat.st_size if path.is_file() else None,
        'modified_utc':datetime.fromtimestamp(stat.st_mtime,timezone.utc).isoformat(),
        'sha256':hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None})
expected = []
for path in sorted(long_path(cache).iterdir()):
    if path.is_dir() and path.name != 'EGL':
        dirs = [x for x in path.iterdir() if x.is_dir()]
        expected.append({'shader':path.name, 'hash_directories':len(dirs),
                         'expected_hash_path_length':len(str(path))-4+65})
changed = {}
for rel,digest in report['frozen_files'].items():
    current = hashlib.sha256((RUN/'source'/rel).read_bytes()).hexdigest()
    if current != digest:
        changed[rel] = {'initial_sha256':digest,'final_sha256':current}
assert list(changed) == ['ui/run_end/reference_result/photo_button/photo_button.tscn']
scene22 = (RUN/'position22.tscn').read_text(encoding='utf-8')
scene24 = (RUN/'font24.tscn').read_text(encoding='utf-8')
assert scene24 == scene22.replace('alignment = 0', 'theme_override_font_sizes/font_size = 24\nalignment = 0')
(RUN/'22_to_24.diff').write_text('\n'.join(difflib.unified_diff(scene22.splitlines(),scene24.splitlines(),fromfile='position22.tscn',tofile='font24.tscn',lineterm=''))+'\n', encoding='utf-8')
audit = {'engine_started_for_audit':False, 'cache_root':str(cache.resolve()),
    'cache_root_chars':len(str(cache.resolve())), 'cache_inventory':inventory,
    'hash_directory_inventory':expected, 'frozen_UI_changes':changed,
    'exact_error_source':'Official ed1daf0bf shader_gles3.cpp raw lines800-802: failed changing into base_sha256 directory, then make_dir(base_sha256) returned non-OK.',
    'not_observed':['No font24 image or capture_manifest was produced.',
                    'No SCRIPT ERROR or geometry assertion appears in complete font24.log.',
                    'No numeric filesystem error or failing directory name is printed.',
                    'No pre-position22 cache inventory was recorded; cold/warm mechanism remains unproven.',
                    'Normal absolute path stat failed WinError3 on269-character directory, extended Windows path read succeeded. Earlier empty-directory interpretation withdrawn.'],
    'known_execution_difference':['Scene diff is only explicit font_size24.',
        'Both graphics invocations use same isolated APPDATA/TEMP/TMP, rendererANGLE and Dummy audio.',
        'Position22 normal-only environment flag1; font24 flag0 enables four states.',
        'Between graphics invocations: scene mutation, inspect, static lint, headless validation and13 headless tests.',
        'Same cache reused; all14 shader hash directories exist via extended paths, lengths257-269. Long directories are unreadable via ordinary absolute paths. Hypothesis: warm change_dir fails then make_dir reports existing directory; engine causality unproven.'],
    'minimal_future_diagnostic_plan':['No replay of failed batch. Wait for explicit engine window.',
        'Use a new short isolated APPDATA/TEMP path for a bounded startup-only probe; same engine/source/ANGLE/font24 bytes, log verbose runtime and user/cache paths.',
        'Preflight expected longest hash/file path well below260; snapshot cold profile before startup.',
        'If first startup succeeds, repeat same bounded startup once against warmed profile; preserve both logs and cache inventories.',
        'Stop on first error. Only after startup behavior is understood consider the already authorized screenshot batch in a separately recorded run.'],
    'production_unchanged':report['production_unchanged']}
(RUN/'offline_startup_audit.json').write_text(json.dumps(audit,indent=2),encoding='utf-8')
DEST.mkdir(parents=True)
(DEST/'.gitattributes').write_text('* -text\n',encoding='utf-8')
files = {}
def copy(source,relative):
    target = DEST/relative
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(source,target)
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    assert hashlib.sha256(target.read_bytes()).hexdigest() == digest
    friendly = Path(str(source)[4:]) if str(source).startswith('\\\\?\\') else source
    files[relative] = {'source':friendly.relative_to(ROOT).as_posix(),'sha256':digest}
for path in RUN.rglob('*'):
    if 'shader_cache' in path.relative_to(RUN).parts:
        continue
    if path.is_file() and 'source' not in path.relative_to(RUN).parts:
        copy(path,'raw/'+path.relative_to(RUN).as_posix())
for index,path in enumerate(sorted(long_path(cache).rglob('*'))):
    if path.is_file():
        copy(path,f'cache_entries/{index:04d}.bin')
for name in ['prepare_engine_trial.py','run_engine_trial.py','check_stopped_trial.py','archive_stopped_trial.py']:
    copy(HERE/name,'tools/'+name)
for rel in ['ui/run_end/reference_result/photo_button/capture_photo_states.gd',
            'ui/run_end/reference_result/photo_button/photo_button.tscn',
            'ui/run_end/reference_result/photo_button/art/photo_icon.png',
            'ui/run_end/reference_result/photo_button/art/photo_icon.png.import',
            'ui/run_end/reference_result/reference_result.tscn','project.godot']:
    copy(RUN/'source'/rel,'frozen_source/'+rel)
(DEST/'raw_files.json').write_text(json.dumps(files,indent=2),encoding='utf-8')
(DEST/'README.md').write_text('''# Photo font24 startup failure — stopped, no retry

Source commit46a4e64642e1b7df4954ba10890f19982c510eca. This isolated run was authorized for position22 normal at two sizes and font24 four states at two sizes. Production unchanged. Engine window released immediately on failure.

Position22 produced1280x720 and1672x941 engine captures. Offline verification found unchanged geometry/data and0 changed pixels outside Photo. At1672 the bright icon bounds are[378,717,419,750), text[442,723,583,750); reference[378,717,420,751) and[443,719,596,748). Horizontal placement is improved; glyph width and vertical placement remain different. Normal-only captures did not test new-candidate activation or export.

Font24 passed scoped strict validation, inspect, and13 result tests. Its graphical invocation failed before producing any capture. The full stdout log reports repeated `Condition "err != OK" is true` at `drivers/gles3/shader_gles3.cpp:802`. This is NOT a script assertion or demonstrated button-minimum-size failure. A speculative initial report to root was promptly withdrawn; no font24 layout conclusion is available.

The exact engine source at that line checks failure to create the64-character shader hash directory. The isolated cache root is177 characters long. All14 shader hash directories exist using extended Windows paths; their lengths are257–269 characters. Ordinary absolute-path stat fails with WinError3 on the269-character directory, while extended-path stat succeeds. An earlier interpretation that long directories were missing was withdrawn. This supports investigating Windows path length, but does not prove why22 succeeded and24 failed. No pre22 cache inventory exists, and headless inspect/validation/tests ran between graphics invocations. Do not attribute this to font size or to a proven cold/warm defect.

offline_startup_audit.json preserves cache paths, lengths, timestamps, byte hashes, exact22→24 scene diff and a minimal bounded short-profile startup plan. No new engine process was started for that audit. All existing isolated logs and both Godot/EGL cache files are copied verbatim (cache entries flattened with original paths in raw_files.json to avoid archive path-length loss), as are source/import diagnostics and successful22 images.

Official source references:
- https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/drivers/gles3/shader_gles3.cpp (raw lines800–802)
- https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/drivers/gles3/rasterizer_gles3.cpp (raw lines337–365)

The source copies retain their embedded MIT license. raw_files.json records all copied evidence hashes; local .gitattributes disables text normalization. This archive is failure evidence, not visual or production acceptance.
''',encoding='utf-8')
print(json.dumps({'archive':str(DEST),'raw_files':len(files),'hash_directory_inventory':expected}))
