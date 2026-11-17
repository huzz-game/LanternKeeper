"""Archive exact evidence bytes; do not launch engines or rerun samples."""
from pathlib import Path
import json,hashlib,shutil
ROOT=Path.cwd();OUT=ROOT/'build/cpu_profile_prepare_4ae891e'
DEST=ROOT/'docs/reviews/2026_11_18_cpu_segments'
assert not DEST.exists(),'Refuse to overwrite existing archive'
DEST.mkdir(parents=True)
(DEST/'.gitattributes').write_bytes(b'* -text\n')
def copy(src,dest):
    dest.parent.mkdir(parents=True,exist_ok=True)
    data=src.read_bytes();dest.write_bytes(data)
    assert src.read_bytes()==dest.read_bytes()
copy(OUT/'report.md',DEST/'readme.md')
for name in ['prepare.py','run_window.py','offline_audit.py','pool_contract.py','analyze.py','archive.py']:
    copy(OUT/name,DEST/'tools'/name)
for name in ['prepare_summary.json','commit_source_manifest.json','excluded_paths.json','segments.json','probe_repair.json','pool_contract_correction.json']:
    copy(OUT/name,DEST/'provenance'/name)
for variant in ['baseline','count_only','timed']:
    copy(OUT/(variant+'_prepared_manifest.json'),DEST/'provenance'/(variant+'_prepared_manifest.json'))
    copy(OUT/(variant+'_offline_lint.json'),DEST/'provenance'/(variant+'_offline_lint.json'))
for folder in ['window_20261118_022932','window_20261118_023233','window_20261118_023506','window_20261118_024140','newline_repair_originals']:
    for src in (OUT/folder).rglob('*'):
        if src.is_file():copy(src,DEST/folder/src.relative_to(OUT/folder))
work=Path(json.loads((OUT/'prepare_summary.json').read_text())['workspace'])
segments=json.loads((OUT/'segments.json').read_text())
names=sorted({row['path'] for row in segments})+['tools/'+s+'.gd' for s in ['cpu_segments','profile_cpu_segments','cpu_behavior_check','cpu_clock_calibration']]
for variant in ['baseline','count_only','timed']:
    for name in names:copy(work/variant/name,DEST/'sources'/variant/name)
copy(ROOT/'docs/reviews/2026_11_18_three_way_render_prepare/sources/baseline/tools/profile_rendered_night.gd',DEST/'provenance/historical_pool_observer.gd')
manifest={p.relative_to(DEST).as_posix():{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in DEST.rglob('*') if p.is_file()}
(DEST/'archive_sha256.json').write_bytes(json.dumps(manifest,indent=2).encode('utf-8'))
for name,row in manifest.items():
    data=(DEST/name).read_bytes();assert len(data)==row['bytes'] and hashlib.sha256(data).hexdigest()==row['sha256']
print(json.dumps({'archive':str(DEST),'files':len(manifest),'bytes':sum(row['bytes'] for row in manifest.values()),'hashes_verified':True}))
