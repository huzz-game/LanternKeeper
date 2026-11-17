"""Archive this performance experiment only; coordinator owns preparation evidence."""
from pathlib import Path
import json,hashlib
ROOT=Path.cwd();OUT=ROOT/'build/flower_cache_performance'
DEST=ROOT/'docs/reviews/2026_11_18_flower_cache_performance'
assert not DEST.exists(),'Do not overwrite performance evidence'
DEST.mkdir(parents=True);(DEST/'.gitattributes').write_bytes(b'* -text\n')
def copy(src,dest):
    dest.parent.mkdir(parents=True,exist_ok=True)
    data=src.read_bytes();dest.write_bytes(data);assert data==dest.read_bytes()
copy(OUT/'report.md',DEST/'readme.md')
for name in ['prepare.py','add_pool_preflight.py','run_samples.py','analyze.py','archive.py','profile_flower_cache.gd','profile_pool_contract.gd']:
    copy(OUT/name,DEST/'tools'/name)
for name in ['prepare_summary.json','workspace.json','validation.json','pixel_equivalence.json','candidate.patch','baseline_input_manifest.json','candidate_input_manifest.json','baseline_frozen_manifest.json','candidate_frozen_manifest.json']:
    copy(OUT/name,DEST/'provenance'/name)
folder=OUT/'samples_20261118_030511'
summary=json.loads((folder/'summary.json').read_text());assert summary['ok'] and len(summary['runs'])==6
for src in folder.rglob('*'):
    if src.is_file():copy(src,DEST/'samples'/src.relative_to(folder))
workspace=json.loads((OUT/'workspace.json').read_text())
for variant in ['baseline','candidate']:
    root=Path(workspace[variant])
    copy(root/'game/bloom/bloom_field.gd',DEST/'sources'/variant/'game/bloom/bloom_field.gd')
    copy(root/'tools/profile_rendered_night.gd',DEST/'sources'/variant/'tools/profile_rendered_night.gd')
manifest={p.relative_to(DEST).as_posix():{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in DEST.rglob('*') if p.is_file()}
(DEST/'archive_sha256.json').write_bytes(json.dumps(manifest,indent=2).encode('utf-8'))
for name,row in manifest.items():
    data=(DEST/name).read_bytes();assert len(data)==row['bytes'] and hashlib.sha256(data).hexdigest()==row['sha256']
print(json.dumps({'archive':str(DEST),'files':len(manifest),'bytes':sum(r['bytes'] for r in manifest.values()),'hashes_verified':True}))
