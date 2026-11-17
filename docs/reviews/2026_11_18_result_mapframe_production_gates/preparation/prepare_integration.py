from pathlib import Path
import hashlib,json,shutil,subprocess,uuid
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
EXPECTED={'ui/run_end/reference_result/reference_result.gd':'12cf550833a257dcc763495e0b00eefc6aab221f27a18c041c6d8b47f3ad0667',
    'ui/run_end/reference_result/test_result_view.gd':'d1ec207b7c7954b82346db3752395c1a7f18db4af22eca7d9d513788723fe9da'}
for file,digest in EXPECTED.items():assert hashlib.sha256((ROOT/file).read_bytes()).hexdigest()==digest
RUN=BASE/('production_gate_'+uuid.uuid4().hex[:8]);SRC=RUN/'source';SRC.mkdir(parents=True)
head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
tracked=subprocess.check_output(['git','ls-files','-z'],cwd=ROOT).decode('utf-8').split('\0')
for name in tracked:
    if not name or name.startswith(('docs/','build/')):continue
    source=ROOT/name
    if not source.is_file():continue
    dest=SRC/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,dest)
for source in (HERE/'files').rglob('*'):
    if source.is_file():
        dest=SRC/source.relative_to(HERE/'files');dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,dest)
probe=(BASE/'direct_prefab_fix/capture_with_style_geometry.gd').read_text(encoding='utf-8')
assert probe.count('[".", "Shadow", "TopLeft"')==1
probe=probe.replace('[".", "Shadow", "TopLeft"','[".", "TopLeft"')
assert probe.count('["victory", "save_failed"]')==1
probe=probe.replace('["victory", "save_failed"]','["victory", "defeat_saved", "save_failed", "revive"]')
probe=probe.replace('data["saved"] = state == "victory"','data["saved"] = state in ["victory", "defeat_saved"]')
path=SRC/'ui/run_end/reference_result/map_frame/capture_integration.gd';path.write_text(probe,encoding='utf-8')
report={'status':'prepared_offline_no_engine','base_commit':head,'photo_status_commit':'a22626aa991a0a57d6af66af82654952979ab28a',
    'required_gd_hashes':EXPECTED,'scope':'Latest production snapshot plus minimal frame files; four result states at two sizes; pre-focus pixel equivalence is separate',
    'states':['victory','defeat_saved','save_failed','revive'],'steps':[],
    'production_guard':{name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in [*EXPECTED,'ui/run_end/reference_result/reference_result.tscn']}}
(RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
(HERE/'active_integration.json').write_text(json.dumps({'run':str(RUN)},indent=2),encoding='utf-8')
print(json.dumps({'run':str(RUN),'base_commit':head,'status':report['status']}))
