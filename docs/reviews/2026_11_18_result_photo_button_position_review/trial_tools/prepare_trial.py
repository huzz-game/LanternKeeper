from pathlib import Path
import hashlib,json,shutil,subprocess,uuid
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
MANIFEST=json.loads((HERE/'manifest.json').read_text(encoding='utf-8'))
MAIN='ui/run_end/reference_result/reference_result.tscn'
assert hashlib.sha256((ROOT/MAIN).read_bytes()).hexdigest()==MANIFEST['base_host_sha256']
RUN=HERE/('trial_'+uuid.uuid4().hex[:8]);SRC=RUN/'source';SRC.mkdir(parents=True)
head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
for name in subprocess.check_output(['git','ls-files','-z'],cwd=ROOT).decode('utf-8').split('\0'):
    if not name or name.startswith(('docs/','build/')):continue
    source=ROOT/name
    if not source.is_file():continue
    dest=SRC/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,dest)
for name,digest in MANIFEST['production_files'].items():
    source=HERE/'files'/name;assert hashlib.sha256(source.read_bytes()).hexdigest()==digest
    if name==MAIN:continue
    dest=SRC/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,dest)
shutil.copyfile(HERE/'capture_photo_states.gd',SRC/'ui/run_end/reference_result/photo_button/capture_photo_states.gd')
shutil.copyfile(ROOT/MAIN,RUN/'baseline_host.tscn')
shutil.copyfile(HERE/'files'/MAIN,RUN/'candidate_host.tscn')
guard=[MAIN,'ui/run_end/reference_result/reference_result.gd','ui/run_end/reference_result/test_result_view.gd']
report={'status':'prepared_offline_no_engine','source_commit':head,'steps':[],
    'scope':'Same native Button normal/focus/pressed/disabled at two sizes: baseline8 then candidate8, input intents and exact exports; no production writes',
    'production_guard':{name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in guard}}
(RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
(HERE/'active_trial.json').write_text(json.dumps({'run':str(RUN)},indent=2),encoding='utf-8')
print(json.dumps({'run':str(RUN),'source_commit':head,'status':report['status']}))
