from pathlib import Path
import sys,json,time,difflib
base=Path(__file__).resolve().parent; labels=("baseline","shared","batched")
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import isolated_environment,tree_manifest,import_changes,run_check
from playtest_nights import save_report
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
reports=base/"reports_prepare"; reports.mkdir(exist_ok=False)
summary={"ok":False,"status":"preparing","source_commit":json.loads((base/"freeze.json").read_text())["git_commit"],"started":time.time(),"import_metadata":{},"tests":{},"changed_files":{}}
try:
    for label in labels:
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot); env["PYTHONUTF8"]="1"
        before=tree_manifest(source)
        run_check(label+"_import",[str(godot),"--headless","--path",str(source),"--import"],env,source,reports,timeout=120,structured=False)
        summary["import_metadata"][label]=import_changes(before,tree_manifest(source))
    operations=json.loads((base/"scene_operations.json").read_text())
    for label in ("shared","batched"):
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot)
        for i,operation in enumerate(operations[:1] if label=="shared" else operations):
            run_check(label+"_scene_"+str(i),[str(godot),"--headless","--path",str(source),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","scene_batch",json.dumps(operation)],env,source,reports,timeout=45,structured=False)
    for label in labels:
        source=base/label; env=isolated_environment(base/(label+"_prepare"),godot); env["PYTHONUTF8"]="1"
        for check,script,extra in [("lint","debug/lint_project.py",["--pretty"]),("validate","debug/validate_project.py",["--warnings-as-errors"]),("root_tests","test/run_tests.py",[])]:
            result=run_check(label+"_"+check,[sys.executable,str(source/".agents/skills/godot/scripts"/script),str(source),*extra],env,source,reports,timeout=150)
            if check=="root_tests":
                counts=result["report"]["counts"]; assert counts["passed"]==98 and counts["failed"]==0
                summary["tests"][label]=counts
        run_check(label+"_probe_parse",[str(godot),"--headless","--path",str(source),"--check-only","--script","res://tools/profile_rendered_night.gd"],env,source,reports,timeout=30,structured=False)
        for name,path in [("world","game/night/night_world.tscn"),("enemy","entities/enemies/shadows/shadow_enemy.tscn")]:
            run_check(label+"_inspect_"+name,[str(godot),"--headless","--path",str(source),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","inspect_scene",json.dumps({"scene_path":"res://"+path})],env,source,reports,timeout=30,structured=False)
    manifests={label:tree_manifest(base/label) for label in labels}
    for label,manifest in manifests.items(): save_report(reports/(label+"_frozen_manifest.json"),manifest)
    base_allowed={"entities/enemies/shadows/shadow_enemy.gd","entities/enemies/shadows/shadow_enemy.tscn","entities/enemies/shadows/enemy_instance_flash.gdshader","entities/enemies/shadows/enemy_instance_flash.gdshader.uid","entities/enemies/shadows/enemy_instance_flash.tres"}
    for label in ("shared","batched"):
        changed=sorted(k for k in set(manifests["baseline"])|set(manifests[label]) if manifests["baseline"].get(k)!=manifests[label].get(k))
        unexpected=[k for k in changed if k not in base_allowed and not (label=="batched" and (k=="game/night/night_world.tscn" or k.startswith("components/enemy_shadow_batches/")))]
        assert not unexpected,unexpected
        p="entities/enemies/shadows/shadow_enemy.gd"; reference=(base/"baseline"/p).read_bytes(); candidate=(base/label/p).read_bytes()
        old=b"(sprite.material as ShaderMaterial).set_shader_parameter"; new=b"sprite.set_instance_shader_parameter"
        assert reference.count(old)==4 and candidate.count(new)==4 and candidate.replace(new,old)==reference
        patch=[]
        for name in changed:
            a=base/"baseline"/name; b=base/label/name
            patch.extend(difflib.unified_diff(a.read_text(encoding="utf-8").splitlines(True) if a.exists() else [],b.read_text(encoding="utf-8").splitlines(True) if b.exists() else [],fromfile="baseline/"+name,tofile=label+"/"+name))
        (reports/(label+".patch")).write_text("".join(patch),encoding="utf-8")
        summary["changed_files"][label]=changed
    assert (base/"shared/entities/enemies/shadows/shadow_enemy.gd").read_bytes()==(base/"batched/entities/enemies/shadows/shadow_enemy.gd").read_bytes()
    max_width=max(len(x.expandtabs(4)) for x in (base/"batched/components/enemy_shadow_batches/batches.gd").read_text().splitlines()); assert max_width<=100
    summary.update(ok=True,status="prepared_only_no_samples",ai_unchanged_except_four_render_calls=True,max_component_line_width=max_width)
except Exception as error:
    summary.update(status="failed",error=repr(error))
finally:
    summary["ended"]=time.time(); save_report(reports/"prepare_summary.json",summary)
print(json.dumps(summary,indent=2),flush=True)
sys.exit(0 if summary["ok"] else 1)
