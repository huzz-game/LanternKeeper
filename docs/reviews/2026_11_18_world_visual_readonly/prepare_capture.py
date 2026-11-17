from pathlib import Path
import subprocess,sys,json,hashlib,shutil
root=Path(r"E:/code/huzz-game/LanternKeeper"); base=Path(__file__).resolve().parent
sys.path.insert(0,str(root/"tools"))
from release_gate import SOURCE_DIRS,ROOT_FILES,ROOT_RESOURCE_SUFFIXES,DENIED_PARTS,DENIED_SUFFIXES,is_secret,materialize_source
rev="6d7aa57e728ca944f3de88773df4496ee415b136"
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
    p=base/"source"/rel; p.parent.mkdir(parents=True,exist_ok=True); p.write_bytes(data)
    manifest[rel]={"bytes":size,"sha256":hashlib.sha256(data).hexdigest()}
proc.stdin.close(); assert proc.wait()==0

(base/"freeze.json").write_text(json.dumps({"git_commit":rev,"method":"raw committed Git blobs; no worktree files","files":manifest},indent=2),encoding="utf-8")
shutil.copytree(root/".godot/imported",base/"source/.godot/imported")
(base/"source/build/result_landscape").mkdir(parents=True,exist_ok=True)
from release_gate import run_check,isolated_environment,tree_manifest
reports=base/"reports";reports.mkdir()
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
env=isolated_environment(base/"import_userdata",godot);env["PYTHONUTF8"]="1"
run_check("import",[str(godot),"--headless","--path",str(base/"source"),"--import"],env,base/"source",reports,timeout=120,structured=False)
(base/"imported_manifest.json").write_text(json.dumps(tree_manifest(base/"source"),indent=2),encoding="utf-8")
env["LANTERN_WORLD_CAPTURE_OUT"]=str(reports/"capture");env["LANTERN_WORLD_CAPTURE_RESOLUTION"]="1672x941"
run_check("capture_runner",[sys.executable,"-X","utf8",str(base/"source/tools/capture_world_view.py")],env,base/"source",reports,timeout=110,structured=False)
print("PASS latest committed world five-image capture",rev,flush=True)
