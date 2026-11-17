from pathlib import Path
import hashlib,json,shutil
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
DEST=ROOT/'docs/reviews/2026_11_18_result_mapframe_production_gates'
assert not DEST.exists();DEST.mkdir();(DEST/'.gitattributes').write_bytes(b'* -text\n')
for phase,run in [('phase_a','minimal_equivalence_2c191ed1'),('phase_b','production_gate_11bdd400')]:
    for source in (BASE/run).iterdir():
        if source.name in ['source','isolated']:continue
        target=DEST/phase/source.name;target.parent.mkdir(parents=True,exist_ok=True)
        if source.is_dir():shutil.copytree(source,target)
        else:shutil.copyfile(source,target)
shutil.copytree(HERE,DEST/'preparation',ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
shutil.copyfile(BASE/'prepare_minimal_production.py',DEST/'preparation/prepare_minimal_production.py')
for phase,run in [('phase_a','minimal_equivalence_2c191ed1'),('phase_b','production_gate_11bdd400')]:
    folder=BASE/run/'source/ui/run_end/reference_result/map_frame'
    for name in ['geometry_coverage.gdshader.uid', 'capture_equivalence.gd' if phase=='phase_a' else 'capture_integration.gd']:
        shutil.copyfile(folder/name,DEST/phase/name)
manifest={p.relative_to(DEST).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in DEST.rglob('*') if p.is_file()}
(DEST/'file_hashes.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps({'archive':str(DEST),'file_count':len(manifest)}))
