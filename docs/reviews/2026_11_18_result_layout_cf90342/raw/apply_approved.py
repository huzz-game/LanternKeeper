from pathlib import Path
import hashlib,json,os,shutil,subprocess

out=Path(__file__).resolve().parent
root=out.parents[2]
manifest=json.loads((out/'candidate_files.json').read_text(encoding='utf-8'))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
backup=out/'pre_backfill_source'
backup.mkdir(exist_ok=True)
entries={Path(c['file']).name:c for c in manifest['files']}
order=['map_display_clip.gdshader','map_display_clip.tres','result_flower_map.tscn',
       'reference_result.tscn','test_result_view.gd']
before=[]
for name in order:
    entry=entries[name];destination=root/entry['file'];candidate=out/'candidate_source'/name
    assert sha(candidate)==entry['sha256']
    if entry['base_sha256'] is None:
        assert not destination.exists(),str(destination)
        before.append({'file':entry['file'],'existed':False})
    else:
        raw=destination.read_bytes()
        assert hashlib.sha256(raw.replace(b'\r\n',b'\n')).hexdigest()==entry['base_sha256'],entry['file']
        shutil.copy2(destination,backup/name)
        before.append({'file':entry['file'],'existed':True,'raw_sha256':sha(destination)})
for name in order:
    entry=entries[name];destination=root/entry['file'];candidate=out/'candidate_source'/name
    staged=destination.with_name(destination.name+'.backfill_pending')
    assert not staged.exists()
    shutil.copy2(candidate,staged)
    os.replace(staged,destination)
    assert sha(destination)==entry['sha256']
record={'status':'coordinator_approved_local_improvement_backfilled_not_committed',
        'production_head_at_backfill':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),
        'freeze_base':'cca4deefa219392ba9c75681fb4ea1a5775775ee',
        'approval':'Coordinator inspected final victory1280 and feedback-save-failed1672; authorized offline source backfill, no commit.',
        'before':before,'files':manifest['files'],'engine_run_after_backfill':False,
        'remaining':'Await explicit short engine window for production import/UID generation, validate, scene/input/export verification and then authorized commit.'}
(out/'production_backfill.json').write_text(json.dumps(record,indent=2),encoding='utf-8')
print('Backfilled exact validated bytes for5 owned files; no engine, no staging, no commit')
for name in order:print(entries[name]['file'],entries[name]['sha256'])
