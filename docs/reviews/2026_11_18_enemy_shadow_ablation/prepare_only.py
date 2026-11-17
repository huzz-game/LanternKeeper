from pathlib import Path
import sys,json,time,subprocess,hashlib,difflib
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import isolated_environment,tree_manifest,import_changes,verify_output
from playtest_nights import run_night,save_report
from profile_rendered_night import validate_result
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
reports=base/"reports_ready"; reports.mkdir(exist_ok=True)
summary={"ok":False,"status":"preparing","runs":[],"scope":"shared material with shadows versus only Shadow hidden; visual ablation, NOT for live merge", "started":time.time()}
save_report(reports/"prepare_summary.json",summary)
try:
    candidate=base/"candidate"
    env=isolated_environment(base/"candidate_scene_prepare",godot)
    operation=json.loads((base/"scene_operation.json").read_text(encoding="utf-8"))
    run_night([str(godot),"--headless","--path",str(candidate),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","scene_batch",json.dumps(operation)],env,candidate,reports/"scene_operation.log",timeout=30)
    summary["import_metadata_changes"]={}
    for label in ("baseline","candidate"):
        source=base/label
        env=isolated_environment(base/f"{label}_prepare_retry",godot)
        before=tree_manifest(source)
        print("Preparing "+label,flush=True)
        run_night([str(godot),"--headless","--path",str(source),"--import"],env,source,reports/f"{label}_import.log",timeout=120)
        summary["import_metadata_changes"][label]=import_changes(before,tree_manifest(source))
        for check,arguments in (("lint",["--pretty"]),("validate",["--warnings-as-errors"])):
            script="lint_project.py" if check=="lint" else "validate_project.py"
            logfile=reports/f"{label}_{check}.log"
            run_night([sys.executable,str(source/".agents/skills/godot/scripts/debug"/script),str(source)]+arguments,env,source,logfile,timeout=120)
            verify_output(logfile.read_text(encoding="utf-8"),0,True)
        print("Prepared and checked "+label,flush=True)
    candidate=base/"candidate"
    env=isolated_environment(base/"candidate_prepare_retry",godot)
    operation={"scene_path":"res://entities/enemies/shadows/shadow_enemy.tscn"}
    run_night([str(godot),"--headless","--path",str(candidate),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","inspect_scene",json.dumps(operation)],env,candidate,reports/"inspect_scene.log",timeout=20)
    manifests={label:tree_manifest(base/label) for label in ("baseline","candidate")}
    for label,manifest in manifests.items(): save_report(reports/f"{label}_frozen_manifest.json",manifest)
    changed=[k for k in set(manifests["baseline"])|set(manifests["candidate"]) if manifests["baseline"].get(k)!=manifests["candidate"].get(k)]
    allowed={"entities/enemies/shadows/shadow_enemy.tscn"}
    if set(changed)-allowed: raise RuntimeError(f"Unexpected candidate mutations: {set(changed)-allowed}")
    summary["changed_files"]=sorted(changed)
    diff=[]
    for name in sorted(changed):
        a=base/"baseline"/name; b=base/"candidate"/name
        diff.extend(difflib.unified_diff(a.read_text(encoding="utf-8").splitlines(True) if a.exists() else [],b.read_text(encoding="utf-8").splitlines(True) if b.exists() else [],fromfile="baseline/"+name,tofile="candidate/"+name))
    (reports/"candidate.patch").write_text("".join(diff),encoding="utf-8")
    summary.update(ok=True,status="prepared_only_no_samples")
except Exception as exc:
    summary.update(status="failed",error=repr(exc))
finally:
    summary["ended"]=time.time(); summary["wall_seconds"]=summary["ended"]-summary["started"]
    save_report(reports/"prepare_summary.json",summary)
print(json.dumps({"ok":summary["ok"],"status":summary["status"],"report":str(reports/"prepare_summary.json"),"error":summary.get("error")}),flush=True)
sys.exit(0 if summary["ok"] else 1)
