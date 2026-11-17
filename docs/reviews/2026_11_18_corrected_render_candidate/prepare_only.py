from pathlib import Path
import sys,json,time,difflib
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import isolated_environment,tree_manifest,import_changes,run_check
from playtest_nights import save_report
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
reports=base/"reports_prepare"; reports.mkdir(exist_ok=False)
summary={"ok":False,"status":"preparing","source_commit":json.loads((base/"freeze.json").read_text())["git_commit"],"started":time.time(),"import_metadata":{}}
try:
    for label in ("baseline","candidate"):
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot); env["PYTHONUTF8"]="1"
        before=tree_manifest(source)
        run_check(label+"_import",[str(godot),"--headless","--path",str(source),"--import"],env,source,reports,timeout=120,structured=False)
        summary["import_metadata"][label]=import_changes(before,tree_manifest(source))
    source=base/"candidate"; env=isolated_environment(base/"candidate_prepare",godot)
    for i,operation in enumerate(json.loads((base/"scene_operations.json").read_text())):
        run_check("candidate_scene_"+str(i),[str(godot),"--headless","--path",str(source),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","scene_batch",json.dumps(operation)],env,source,reports,timeout=45,structured=False)
    for label in ("baseline","candidate"):
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot); env["PYTHONUTF8"]="1"
        for check,script,extra in [("lint","lint_project.py",["--pretty"]),("validate","validate_project.py",["--warnings-as-errors"])]:
            run_check(label+"_"+check,[sys.executable,str(source/".agents/skills/godot/scripts/debug"/script),str(source),*extra],env,source,reports,timeout=120)
        for name,path in [("world","game/night/night_world.tscn"),("enemy","entities/enemies/shadows/shadow_enemy.tscn")]:
            run_check(label+"_inspect_"+name,[str(godot),"--headless","--path",str(source),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","inspect_scene",json.dumps({"scene_path":"res://"+path})],env,source,reports,timeout=30,structured=False)
    for label in ("baseline","candidate"):
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot); env["PYTHONUTF8"]="1"
        run_check(label+"_root_tests",[sys.executable,str(source/".agents/skills/godot/scripts/test/run_tests.py"),str(source)],env,source,reports,timeout=150)
    manifests={label:tree_manifest(base/label) for label in ("baseline","candidate")}
    for label,manifest in manifests.items(): save_report(reports/(label+"_frozen_manifest.json"),manifest)
    changed=sorted(k for k in set(manifests["baseline"])|set(manifests["candidate"]) if manifests["baseline"].get(k)!=manifests["candidate"].get(k))
    allowed={"entities/enemies/shadows/shadow_enemy.gd","entities/enemies/shadows/shadow_enemy.tscn","game/night/night_world.tscn","entities/enemies/shadows/enemy_instance_flash.gdshader","entities/enemies/shadows/enemy_instance_flash.gdshader.uid","entities/enemies/shadows/enemy_instance_flash.tres"}
    unexpected=[k for k in changed if k not in allowed and not k.startswith("components/enemy_shadow_batches/")]
    if unexpected: raise RuntimeError("Unexpected A/B changes: "+repr(unexpected))
    p="entities/enemies/shadows/shadow_enemy.gd"
    reference=(base/"baseline"/p).read_bytes(); candidate=(base/"candidate"/p).read_bytes()
    old=b"(sprite.material as ShaderMaterial).set_shader_parameter"; new=b"sprite.set_instance_shader_parameter"
    assert reference.count(old)==4 and candidate.count(new)==4 and candidate.replace(new,old)==reference
    assert manifests["baseline"]["core/utils/seeded_rng.gd"]==manifests["candidate"]["core/utils/seeded_rng.gd"]
    assert manifests["baseline"]["tools/profile_rendered_night.gd"]==manifests["candidate"]["tools/profile_rendered_night.gd"]
    patch=[]
    for name in changed:
        a=base/"baseline"/name; b=base/"candidate"/name
        patch.extend(difflib.unified_diff(a.read_text(encoding="utf-8").splitlines(True) if a.exists() else [],b.read_text(encoding="utf-8").splitlines(True) if b.exists() else [],fromfile="baseline/"+name,tofile="candidate/"+name))
    (reports/"candidate.patch").write_text("".join(patch),encoding="utf-8")
    summary.update(ok=True,status="prepared_only_no_samples",changed_files=changed,ai_unchanged_except_four_render_parameter_calls=True)
except Exception as error:
    summary.update(status="failed",error=repr(error))
finally:
    summary["ended"]=time.time(); save_report(reports/"prepare_summary.json",summary)
print(json.dumps(summary,indent=2),flush=True)
sys.exit(0 if summary["ok"] else 1)
