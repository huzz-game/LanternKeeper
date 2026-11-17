from pathlib import Path
import hashlib,json,subprocess

out=Path(__file__).resolve().parent
root=out.parents[2]
dest=out/'production_gate'
gate=json.loads((dest/'gate_report.json').read_text(encoding='utf-8'))
review=json.loads((dest/'probe_review.json').read_text(encoding='utf-8'))
assert gate['status']=='engine_checks_passed_pending_offline_probe_review'
assert review['status']=='passed_with_existing_visual_limits'
assert review.get('actual_images_inspected') is True
paths=[]
for path,expected in gate['source_hashes'].items():
    assert hashlib.sha256((root/path).read_bytes()).hexdigest()==expected,path
    paths.append(path)
if 'generated_shader_uid' in gate:
    uid=gate['generated_shader_uid'];path=uid['file']
    assert hashlib.sha256((root/path).read_bytes()).hexdigest()==uid['sha256']
    assert uid['text'].startswith('uid://')
    paths.append(path)
subprocess.run(['git','diff','--check','--',*paths],cwd=root,check=True)
subprocess.run(['git','add','--',*paths],cwd=root,check=True)
subprocess.run(['git','-c','user.name=Codex','-c','user.email=codex@local.invalid',
    'commit','--only','-m','fix(result): align map and equipment layout','--',*paths],cwd=root,check=True)
commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip()
record={'commit':commit,'files':paths,'authorization':'Coordinator explicitly authorized exact owned-path commit after necessary production gates; no additional permission required',
        'whole_screen_visual_pass':False,'local_improvement_approved':True}
(dest/'commit_record.json').write_text(json.dumps(record,indent=2),encoding='utf-8')
print(json.dumps(record,indent=2))
