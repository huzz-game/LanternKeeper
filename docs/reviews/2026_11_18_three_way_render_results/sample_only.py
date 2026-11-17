from pathlib import Path
import sys,json,time
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import isolated_environment,tree_manifest
from playtest_nights import run_night,save_report
from profile_rendered_night import validate_result
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
prepared=base/"reports_prepare"
reports=base/"reports_samples"
if reports.exists(): raise RuntimeError("Refusing to overwrite previous samples")
reports.mkdir()
summary={"ok":False,"status":"initializing","started":time.time(),"runs":[],"scope":"same committed AI and lifecycle; rendering-only three-way comparison; editor executable, not release export"}
try:
    prep=json.loads((prepared/"prepare_summary.json").read_text())
    if not prep.get("ok"): raise RuntimeError("prepare_only must pass")
    summary["source_commit"]=prep["source_commit"]
    visual=json.loads((base/"reports_visual/summary.json").read_text())
    if not visual.get("ok"): raise RuntimeError("Actual-world visual proof must pass")
    manifests={label:json.loads((prepared/(label+"_frozen_manifest.json")).read_text()) for label in ("baseline","shared","batched")}
    for label in ("baseline","shared","batched"):
        if tree_manifest(base/label)!=manifests[label]: raise RuntimeError(label+" changed before samples")
    labels=("baseline","shared","batched")
    for repeat in range(1,4):
        # Balance the position in each three-run block; each variant occupies each slot once.
        order=labels[repeat-1:]+labels[:repeat-1]
        for label in order:
            name=f"{repeat}_{label}"; source=base/label; workspace=base/(name+"_sample")
            env=isolated_environment(workspace,godot)
            report_path=reports/(name+".json")
            options={"case":"stress_180_fixture","seed":1117,"warmup_seconds":10.0,"sample_seconds":20.0,"report_path":str(report_path),"screenshot_path":str(reports/(name+".png"))}
            command=[str(godot),"--audio-driver","Dummy","--rendering-driver","opengl3_angle","--path",str(source),"--resolution","1280x720","--rendering-method","gl_compatibility","--disable-vsync","--max-fps","0","--script","res://tools/profile_rendered_night.gd","--",json.dumps(options)]
            entry={"repeat":repeat,"label":label,"command":command,"ok":False}; summary["runs"].append(entry); summary["status"]="sampling_"+name
            save_report(reports/"summary.json",summary)
            run_night(command,env,source,reports/(name+".log"),timeout=60)
            result=json.loads(report_path.read_text(encoding="utf-8"))
            validate_result(result,"stress_180_fixture",workspace/"userdata",report_path)
            for row in result["population_samples_4hz"]:
                if row["instantiated_enemies"]!=184 or row["first_enemy_index"]!=0: raise RuntimeError("Pool size or indices changed")
                if label=="batched":
                    if not row["shadow_batch_enabled"] or row["shadow_contract"]: raise RuntimeError("Candidate structural contract failed")
                    if row["shadow_instances"]+row["original_visible_shadows"]!=180: raise RuntimeError("Shadow coverage lost")
                    if row["shadow_runtime_reason"]:
                        if row["shadow_runtime_reason"] not in ("near_anchor","near_enemy") or row["shadow_instances"]!=0 or row["original_visible_shadows"]!=180: raise RuntimeError("Invalid fallback state")
                    elif row["shadow_instances"]!=180 or row["original_visible_shadows"]!=0: raise RuntimeError("Invalid batched state")
                if label!="batched" and (row["shadow_batch_present"] or row["original_visible_shadows"]!=180): raise RuntimeError("Baseline shadow coverage changed")
            if tree_manifest(source)!=manifests[label]: raise RuntimeError(label+" source changed during measurement")
            entry.update(ok=True,frame_ms=result["main_thread_frame_interval_ms"],draw_calls=result["draw_calls"],render_cpu_ms=result["render_cpu_ms"],render_gpu_ms=result["render_gpu_ms"],population_records=len(result["population_samples_4hz"]),probe_ms=result["probe_and_input_overhead_ms"])
            if label=="batched":
                first=result["population_samples_4hz"][0]; last=result["population_samples_4hz"][-1]
                entry["shadow_fallback_observed_interval"]={"start_seconds":first["seconds"],"end_seconds":last["seconds"],"note":"Cumulative per-process-frame counters differenced between first and last 4Hz observations; excludes edge fractions","processed_frames":last["shadow_processed_frames"]-first["shadow_processed_frames"],"batched_frames":last["shadow_batched_frames"]-first["shadow_batched_frames"],"fallback_frames":last["shadow_fallback_frames"]-first["shadow_fallback_frames"],"reasons":{k:last["shadow_fallback_counts"][k]-first["shadow_fallback_counts"][k] for k in last["shadow_fallback_counts"]}}
            save_report(reports/"summary.json",summary)
            print(json.dumps(entry),flush=True)
    summary.update(ok=True,status="completed")
except Exception as error:
    summary.update(status="failed",error=repr(error))
finally:
    summary["ended"]=time.time(); save_report(reports/"summary.json",summary)
print(json.dumps({"ok":summary["ok"],"status":summary["status"],"error":summary.get("error"),"report":str(reports/"summary.json")}),flush=True)
sys.exit(0 if summary["ok"] else 1)
