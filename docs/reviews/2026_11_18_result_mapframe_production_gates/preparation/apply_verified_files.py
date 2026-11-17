from pathlib import Path
import hashlib,json,shutil
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
B=BASE/'production_gate_11bdd400'
manifest=json.loads((HERE/'manifest.json').read_text(encoding='utf-8'))
report=json.loads((B/'report.json').read_text(encoding='utf-8'))
assert report['status']=='production_candidate_gates_passed_pending_visual_review_and_root_merge'
main='ui/run_end/reference_result/reference_result.tscn'
assert hashlib.sha256((ROOT/main).read_bytes()).hexdigest()==manifest['base_host_sha256']
assert not (ROOT/'ui/run_end/reference_result/map_frame').exists()
for name,digest in manifest['files'].items():
    assert hashlib.sha256((B/'source'/name).read_bytes()).hexdigest()==digest
    if name!=main:assert not (ROOT/name).exists()
for name,digest in manifest['files'].items():
    dest=ROOT/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(B/'source'/name,dest)
    assert hashlib.sha256(dest.read_bytes()).hexdigest()==digest
uid='ui/run_end/reference_result/map_frame/geometry_coverage.gdshader.uid'
shutil.copyfile(B/'source'/uid,ROOT/uid)
files=dict(manifest['files']);files[uid]=hashlib.sha256((ROOT/uid).read_bytes()).hexdigest()
# Preserve validated CRLF bytes instead of silently normalizing them during add.
attrs=ROOT/'ui/run_end/reference_result/map_frame/.gitattributes'
attrs.write_bytes(b'# Preserve the exact scene/material bytes validated in the production gate.\nmap_frame.tscn -text\nmaterials/*.tres -text\n')
record={'status':'root_approved_local_rim_applied_no_new_engine_run','validated_files':files,
    'auxiliary_metadata':{attrs.relative_to(ROOT).as_posix():hashlib.sha256(attrs.read_bytes()).hexdigest()},
    'reason_for_attributes':'Nine frozen scene/material files contain CRLF; scoped -text avoids changing their tested hashes when staging.',
    'scope':'27 validated files plus engine-generated shader uid; original 3px shadow retained; no Photo icon or diagnostics',
    'whole_page_visual_gate':'FAIL remains','engine_started':False}
(ROOT/'docs/reviews/2026_11_18_result_mapframe_production_gates/production_manifest.json').write_text(json.dumps(record,indent=2),encoding='utf-8')
print(json.dumps({'validated_files_applied':len(files),'auxiliary_attributes':1,'source_hashes_match':True}))
