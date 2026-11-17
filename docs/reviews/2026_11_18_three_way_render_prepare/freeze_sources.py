from pathlib import Path
import subprocess,sys,json,hashlib,shutil
root=Path(r"E:/code/huzz-game/LanternKeeper"); base=Path(__file__).resolve().parent
sys.path.insert(0,str(root/"tools"))
from release_gate import SOURCE_DIRS,ROOT_FILES,ROOT_RESOURCE_SUFFIXES,DENIED_PARTS,DENIED_SUFFIXES,is_secret,materialize_source
rev=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip()
required=["301fa38","51aeefe","d853ea2","e585586","1eff668","7b86c13"]
for commit in required: subprocess.run(["git","merge-base","--is-ancestor",commit,rev],cwd=root,check=True)
entries=[]
for row in subprocess.check_output(["git","ls-tree","-r","-z",rev],cwd=root).split(b"\0"):
    if not row: continue
    header,rawpath=row.split(b"\t",1); mode,kind,sha=header.split(); rel=rawpath.decode(); p=Path(rel)
    if kind!=b"blob" or mode==b"120000": continue
    if len(p.parts)==1:
        if rel not in ROOT_FILES and p.suffix.lower() not in ROOT_RESOURCE_SUFFIXES: continue
    elif p.parts[0] not in SOURCE_DIRS: continue
    if any(part.casefold() in DENIED_PARTS and not (part=="export" and "/".join(p.parts[:i])==".agents/skills/godot/scripts") for i,part in enumerate(p.parts[:-1])): continue
    if p.suffix.lower() in DENIED_SUFFIXES or is_secret(p.name): continue
    entries.append((rel,sha))
proc=subprocess.Popen(["git","cat-file","--batch"],cwd=root,stdin=subprocess.PIPE,stdout=subprocess.PIPE); manifest={}
for rel,sha in entries:
    proc.stdin.write(sha+b"\n"); proc.stdin.flush(); header=proc.stdout.readline().split(); size=int(header[2]); data=proc.stdout.read(size); assert proc.stdout.read(1)==b"\n"
    p=base/"baseline"/rel; p.parent.mkdir(parents=True,exist_ok=True); p.write_bytes(data)
    manifest[rel]={"bytes":size,"sha256":hashlib.sha256(data).hexdigest()}
proc.stdin.close(); assert proc.wait()==0
for label in ("shared","batched"): materialize_source(base/"baseline",base/label,manifest)
(base/"freeze.json").write_text(json.dumps({"git_commit":rev,"required_commits":required,"method":"raw committed Git blobs; no worktree files","files":manifest},indent=2),encoding="utf-8")
previous=Path("C:/Users/wps/AppData/Local/Temp/lantern_corrected_final_ab_20261118")
proof=Path("C:/Users/wps/AppData/Local/Temp/lantern_shadow_batch_equivalence_20261118/source/tools/shadow_batch_probe/batches.gd")
for label in ("shared","batched"):
    for name in ("enemy_instance_flash.gdshader","enemy_instance_flash.gdshader.uid","enemy_instance_flash.tres"):
        shutil.copy2(previous/"candidate/entities/enemies/shadows"/name,base/label/"entities/enemies/shadows"/name)
    p=base/label/"entities/enemies/shadows/shadow_enemy.gd"; data=p.read_bytes(); old=b"(sprite.material as ShaderMaterial).set_shader_parameter"; assert data.count(old)==4
    p.write_bytes(data.replace(old,b"sprite.set_instance_shader_parameter"))
shutil.copytree(previous/"candidate/components/enemy_shadow_batches",base/"batched/components/enemy_shadow_batches")
shutil.copy2(proof,base/"batched/components/enemy_shadow_batches/batches.gd")
probe="tools/profile_rendered_night.gd"
prior_original=subprocess.check_output(["git","show","ff72e8f:"+probe],cwd=root)
assert (base/"baseline"/probe).read_bytes()==prior_original, "Profiler changed; rebase instrumentation instead of overwriting"
for label in ("baseline","shared","batched"):
    shutil.copy2(previous/"baseline"/probe,base/label/probe)
    helper=base/label/"tools/shadow_batch_probe/integration.gd"; helper.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(previous/"baseline/tools/shadow_batch_probe/integration.gd",helper)
    (base/label/"build/result_landscape").mkdir(parents=True,exist_ok=True)
    shutil.copytree(previous/"candidate/.godot/imported",base/label/".godot/imported")
shutil.copy2(previous/"scene_operations.json",base/"scene_operations.json")
print(json.dumps({"commit":rev,"files":len(manifest),"labels":["baseline","shared","batched"]}),flush=True)
