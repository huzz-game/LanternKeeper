from pathlib import Path
import hashlib,json,shutil
BASE=Path(__file__).resolve().parent.parent
ROOT=BASE.parents[2]
RUN=BASE/'layout_trial_ebde35e3'
DEST=ROOT/'docs/reviews/2026_11_18_result_mapframe_layout_failure'
assert not DEST.exists()
DEST.mkdir()
(DEST/'.gitattributes').write_bytes(b'* -text\n')
for source in RUN.iterdir():
    if source.is_file():
        target=DEST/'raw'/source.name;target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(source,target)
for folder in ['old_rim_trace','old_shadow_trace','fixed_rim','fixed_shadow']:
    shutil.copytree(RUN/folder,DEST/'raw'/folder)
for folder in ['layout_mode_fix','direct_prefab_fix']:
    shutil.copytree(BASE/folder,DEST/'preparation'/folder)
shutil.copytree(RUN/'source/.agents/skills/godot/scripts/core',DEST/'tool_snapshot/core')
manifest={str(p.relative_to(DEST)).replace('\\','/'):hashlib.sha256(p.read_bytes()).hexdigest()
          for p in DEST.rglob('*') if p.is_file()}
(DEST/'file_hashes.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
for p,digest in manifest.items():assert hashlib.sha256((DEST/p).read_bytes()).hexdigest()==digest
print(json.dumps({'archive':str(DEST),'hashed_files':len(manifest)}))
