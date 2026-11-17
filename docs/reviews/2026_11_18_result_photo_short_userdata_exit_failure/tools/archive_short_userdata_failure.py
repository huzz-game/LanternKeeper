from pathlib import Path
import hashlib
import json
import shutil

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
RUN = HERE/'short_userdata_run'
DEST = ROOT/'docs/reviews/2026_11_18_result_photo_short_userdata_exit_failure'
assert not DEST.exists()
DEST.mkdir(parents=True)
(DEST/'.gitattributes').write_text('* -text\n',encoding='utf-8')
plan = json.loads((RUN/'plan.json').read_text(encoding='utf-8'))
report = json.loads((RUN/'report.json').read_text(encoding='utf-8'))
log = (RUN/'cold_startup.log').read_text(encoding='utf-8')
review = {'status':'cold_startup_exit_cleanup_error_stopped_before_warm',
    'engine_exit_code':report['steps'][0]['exit'],
    'duration_seconds':report['steps'][0]['duration_seconds'],
    'graphics_initialization':'ANGLE device banner and14 shader SHA lines present; no previous shader_gles3.cpp:802 errors',
    'loaded_font24_scene': 'Completed load for: \'res://ui/run_end/reference_result/photo_button/photo_button.tscn\'' in log,
    'exit_error':'1 resources still in use at exit; sanctuary_theme.wav AudioStreamWAV and AudioStreamPlaybackWAV leaked',
    'termination_note':'Guard detected an ERROR during process teardown and attempted taskkill. Engine had already exited0; taskkill returned process not found. Do not describe this as a killed process or a successful clean exit. Raw report normal_exit=false is the gate result.',
    'warm_startup':'not run', 'full_result_capture':'not run',
    'font24_actual_bounds':'not captured', 'font24_full_result_geometry':'not captured',
    'old_failure_causality':'Still unproven; this different standalone entry cannot establish historical cause.',
    'frozen_source_unchanged':report['frozen_source_unchanged'],
    'production_unchanged':report['production_unchanged'],
    'engine_window':'released',
    'offline_observation':'Frozen audio_manager.gd documents _exit_tree as best effort; normal application exit awaits shutdown(). The original full result capture probe already awaits that API. CLI --quit-after bypassed that graceful application sequence.',
    'possible_next_plan':'Use a new diagnostic entry that instantiates the unchanged PhotoButton, waits bounded frames, records geometry, frees the scene and awaits existing AudioManager.shutdown before quit. Preserve this failure; do not run without an assigned window.'}
(RUN/'post_stop_review.json').write_text(json.dumps(review,indent=2),encoding='utf-8')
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
for name in ['run_short_userdata.py','short_userdata_diagnostic_plan.json','archive_short_userdata_failure.py']:
    copy(HERE/name,'tools/'+name)
profile = Path(plan['env']['APPDATA'])
for index,path in enumerate(sorted(profile.rglob('*'))):
    if path.is_file():
        copy(path,f'profile_entries/{index:04d}.bin')
for name in ['autoloads/audio_manager.gd','autoloads/audio_manager.tscn',
             'ui/run_end/reference_result/photo_button/photo_button.tscn',
             'ui/run_end/reference_result/photo_button/capture_photo_states.gd']:
    copy(Path(plan['source'])/name,'frozen_source/'+name)
(DEST/'raw_files.json').write_text(json.dumps(files,indent=2),encoding='utf-8')
(DEST/'README.md').write_text('''# Short-userdata Photo diagnostic — exit cleanup failure

The assigned batch stopped during its first cold-profile startup. Warm startup and full result-page captures were not run. Production and frozen UI bytes remain unchanged; the engine window was released.

Using the unchanged font24 prefab and ANGLE/Dummy parameters, a shorter isolated APPDATA path allowed graphics initialization and scene loading. The verbose log contains the device banner and14 shader SHA records, with no prior shader_gles3.cpp:802 error. This does not prove the cause of the historical long-path failure.

After120 frames the CLI quit-after path exited with code0 but reported2 leaked ObjectDB instances and1 resource still in use. Verbose details identify AudioStreamWAV/AudioStreamPlaybackWAV and sanctuary_theme.wav. Error-free exit is a gate, so this is a failed run. The guard attempted taskkill after detecting the teardown error, but the process was already gone; the termination log records process not found. It was not a successful clean exit or a killed engine.

The frozen audio manager describes _exit_tree cleanup as best effort and provides an awaited shutdown() for normal application exit. The full result capture probe already calls it, while this direct --quit-after diagnostic did not. A new diagnostic harness may use that existing API, but was not executed in this stopped batch.

No font24 screenshot, visible glyph bounds, or full result-page geometry was measured. Prior13 passing tests and validation cannot replace those missing checks.

The exact plan, command, full verbose log, source hashes, pre/post userdata inventories, failed cleanup and all short-profile file bytes are preserved. Profile entries are flattened to avoid archival path-length issues; raw_files.json maps each to its original path and SHA256. Original long-path evidence remains in the previous archive. No historical cache was cleared.
''',encoding='utf-8')
print(json.dumps({'archive':str(DEST),'raw_files':len(files),'review':review},indent=2))
