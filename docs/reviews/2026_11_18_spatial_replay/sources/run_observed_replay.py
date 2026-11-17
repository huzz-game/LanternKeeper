"""Execution-only orchestration of two bounded frozen-source QA batches."""
import hashlib,json,os,sys,tempfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"))
from playtest_nights import run_night,parse_log,save_report
from release_gate import make_snapshot,tree_manifest,import_changes,isolated_environment,run_check
GODOT=Path(os.environ["GODOT_BIN"])
BATCHES=[[("ah_ying","crystal",1217),("xing_chuan","crystal",1219)]]
BASE=ROOT/"build/playtest_reports"/("observed_replay_"+time.strftime("%Y%m%d_%H%M%S")+"_"+str(os.getpid()))
BASE.mkdir(parents=True)
print("REPORT_DIRECTORY "+str(BASE),flush=True)
summary={"ok":False,"batches":[],"scope":"same-policy observation replay of original failed cases 1217 and 1219",
         "original_1117_1119_results":"independent; not overwritten or combined",
         "automatic_revives":0,"visual_approval":"not_evaluated",
         "performance_caveat":"headless fixed-60; concurrent root import/export diagnostics; wall time is not performance evidence"}
overall_start=time.monotonic()
for batch_index,cases in enumerate(BATCHES,1):
 reports=BASE/("batch_"+str(batch_index));reports.mkdir()
 report={"ok":False,"batch":batch_index,"cases":cases,"runs":[],"max_batch_wall_seconds":540,
         "per_run_wall_limit":150,"profile_mode":"explicit_isolated_unlock_fixture",
         "fixture_is_earned_progress":False,"fresh_profile_per_case":True}
 started=time.monotonic();deadline=started+540
 try:
  with tempfile.TemporaryDirectory(prefix="lantern_extended_qa_") as temporary:
   workspace=Path(temporary);snapshot=workspace/"source"
   original=make_snapshot(ROOT,snapshot)
   report["input_fingerprint"]=hashlib.sha256(json.dumps(original,sort_keys=True).encode()).hexdigest()
   save_report(reports/"input_manifest.json",original)
   previous_root=ROOT/"docs/reviews/2026_11_17_extended_natural_qa/original"
   comparisons={}
   for previous_batch in (1,2):
    prior=json.loads((previous_root/("batch_"+str(previous_batch))/"input_manifest.json").read_text(encoding="utf-8"))
    changed=sorted(p for p in prior.keys() & original.keys() if prior[p]!=original[p])
    comparisons[str(previous_batch)]={"added":sorted(original.keys()-prior.keys()),"removed":sorted(prior.keys()-original.keys()),"changed":changed,
     "changed_gameplay_paths":[p for p in changed if p.startswith(("autoloads/","core/","components/","entities/","weapons/","upgrades/","stages/","game/"))]}
   save_report(reports/"original_source_comparison.json",comparisons)
   print("SOURCE_COMPARISON "+json.dumps(comparisons),flush=True)

   save_report(reports/"playtest.json",report)
   env=isolated_environment(workspace/"import_user",GODOT)
   run_check("clean_import",[str(GODOT),"--headless","--path",str(snapshot),"--import"],env,snapshot,reports,timeout=min(90,deadline-time.monotonic()),structured=False)
   run_check("driver_check",[str(GODOT),"--headless","--path",str(snapshot),"--script",str(snapshot/"tools/playtest_nights.gd"),"--check-only"],env,snapshot,reports,timeout=30,structured=False)
   imported=tree_manifest(snapshot);report["import_changes"]=import_changes(original,imported)
   save_report(reports/"source_manifest.json",imported)
   for hero,map_id,seed in cases:
    available=min(150,deadline-time.monotonic())
    if available<20:raise RuntimeError("Batch deadline left insufficient time")
    env=isolated_environment(workspace/("seed_"+str(seed)),GODOT)
    options={"seed":seed,"radius":105.0,"wall_limit":available-10,"character":hero,"map":map_id,
             "unlock_fixture":True,"isolated_user_root":env["APPDATA"]}
    command=[str(GODOT),"--headless","--fixed-fps","60","--debug","--verbose","--ignore-error-breaks",
             "--path",str(snapshot),"--script",str(snapshot/"tools/playtest_nights.gd"),"--",json.dumps(options)]
    name="seed_"+str(seed);log=reports/(name+".log");error=None;run_start=time.monotonic()
    print(json.dumps({"batch":batch_index,"started_seed":seed,"hero":hero,"map":map_id,"fingerprint":report["input_fingerprint"]}),flush=True)
    try:run_night(command,env,snapshot,log,available)
    except Exception as exc:error=type(exc).__name__+": "+str(exc)
    output=log.read_text(encoding="utf-8") if log.exists() else ""
    result,events,diagnostics=parse_log(output)
    if tree_manifest(snapshot)!=imported:error="QA run modified the frozen source; results rejected"
    valid=(error is None and not diagnostics and result is not None and result.get("completed") is True
           and result.get("settled") is True and result.get("returned_to_menu") is True
           and result.get("revives")==0 and result.get("hero")==hero and result.get("map")==map_id
           and result.get("depth")==1 and result.get("unlock_fixture") is True)
    entry={"seed":seed,"hero":hero,"map":map_id,"technical_ok":valid,"result":result,"error":error,
           "diagnostics":diagnostics,"log":str(log),"event_count":len(events),
           "last_event":events[-1] if events else None,"wall_seconds":round(time.monotonic()-run_start,3)}
    report["runs"].append(entry);save_report(reports/"playtest.json",report)
    print(json.dumps({"batch":batch_index,"seed":seed,"technical_ok":valid,"reason":result.get("reason") if result else None,"time":result.get("time") if result else None,"error":error}),flush=True)
   report["ok"]=len(report["runs"])==len(cases) and all(r["technical_ok"] for r in report["runs"])
 except Exception as exc:
  report["error"]=type(exc).__name__+": "+str(exc)
 finally:
  report["wall_seconds"]=round(time.monotonic()-started,3);save_report(reports/"playtest.json",report)
  summary["batches"].append({"report":str(reports/"playtest.json"),**report});save_report(BASE/"summary.json",summary)
 if "error" in report:
  print("BATCH_PREPARATION_FAILED "+report["error"],flush=True)
  break
summary["wall_seconds"]=round(time.monotonic()-overall_start,3)
summary["ok"]=len(summary["batches"])==1 and all(b["ok"] for b in summary["batches"])
save_report(BASE/"summary.json",summary)
print(json.dumps({"summary":str(BASE/"summary.json"),"ok":summary["ok"]}),flush=True)
raise SystemExit(0 if summary["ok"] else 1)
