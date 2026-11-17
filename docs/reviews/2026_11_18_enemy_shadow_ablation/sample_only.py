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
save_report(reports/"summary.json",summary)
try:
    prepared=json.loads((reports/"prepare_summary.json").read_text(encoding="utf-8"))
    if prepared.get("ok") is not True: raise RuntimeError("Preparation has not passed")
    manifests={label:json.loads((reports/f"{label}_frozen_manifest.json").read_text(encoding="utf-8")) for label in ("baseline","candidate")}
    for label in ("baseline","candidate"):
        if tree_manifest(base/label)!=manifests[label]: raise RuntimeError(label+" changed before sampling")
    for label in ("baseline","candidate"):
        source=base/label
        workspace=base/f"{label}_sample"
        env=isolated_environment(workspace,godot)
        report=reports/f"{label}.json"
        options={"case":"stress_180_fixture","seed":1117,"warmup_seconds":10.0,"sample_seconds":20.0,"report_path":str(report),"screenshot_path":str(reports/f"{label}.png")}
        cmd=[str(godot),"--audio-driver","Dummy","--rendering-driver","opengl3_angle","--path",str(source),"--resolution","1280x720","--rendering-method","gl_compatibility","--disable-vsync","--max-fps","0","--script","res://tools/profile_rendered_night.gd","--",json.dumps(options)]
        entry={"label":label,"command":cmd,"ok":False}
        summary["runs"].append(entry); summary["status"]="sampling_"+label
        save_report(reports/"summary.json",summary)
        run_night(cmd,env,source,reports/f"{label}.log",timeout=45)
        result=json.loads(report.read_text(encoding="utf-8"))
        validate_result(result,"stress_180_fixture",workspace/"userdata",report)
        if tree_manifest(source)!=manifests[label]: raise RuntimeError(label+" source changed during measurement")
        entry.update(ok=True,frame_ms=result["main_thread_frame_interval_ms"],draw_calls=result["draw_calls"],render_cpu_ms=result["render_cpu_ms"],render_gpu_ms=result["render_gpu_ms"],population_records=len(result["population_samples_4hz"]))
        save_report(reports/"summary.json",summary)
        print(json.dumps(entry),flush=True)
    summary.update(ok=True,status="completed")
except Exception as exc:
    summary.update(status="failed",error=repr(exc))
finally:
    summary["ended"]=time.time(); summary["wall_seconds"]=summary["ended"]-summary["started"]
    save_report(reports/"summary.json",summary)
print(json.dumps({"ok":summary["ok"],"status":summary["status"],"report":str(reports/"summary.json"),"error":summary.get("error")}),flush=True)
sys.exit(0 if summary["ok"] else 1)
