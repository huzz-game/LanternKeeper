from pathlib import Path
import hashlib,json,shutil
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
RUN=BASE/'direct_trial_f121f069';DEST=ROOT/'docs/reviews/2026_11_18_result_mapframe_direct_trial'
assert not DEST.exists()
DEST.mkdir();(DEST/'.gitattributes').write_bytes(b'* -text\n')
for source in RUN.iterdir():
    if source.name in ['source','isolated']:continue
    target=DEST/'raw'/source.name;target.parent.mkdir(parents=True,exist_ok=True)
    if source.is_dir():shutil.copytree(source,target)
    else:shutil.copyfile(source,target)
shutil.copytree(HERE,DEST/'preparation')
shutil.copyfile(BASE/'layout_mode_fix/check_overlay_geometry.py',DEST/'preparation/check_overlay_geometry.py')
manifest={p.relative_to(DEST).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
          for p in DEST.rglob('*') if p.is_file()}
(DEST/'file_hashes.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps({'archive':str(DEST),'files':len(manifest)}))
