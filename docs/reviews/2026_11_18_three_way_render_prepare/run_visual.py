from pathlib import Path
import sys,json
base=Path(__file__).resolve().parent; reports=base/"reports_visual"; reports.mkdir(exist_ok=False)
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import isolated_environment
from playtest_nights import run_night,save_report
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
summary={"ok":False,"scope":"Fixed-FPS actual main scene visual/lifecycle checks only; no performance","commands":[]}
try:
    for label in ("baseline","shared","batched"):
        source=base/label; output=reports/label; output.mkdir(); env=isolated_environment(base/(label+"_visual"),godot); env["LANTERN_SHADOW_PROBE_OUT"]=str(output)
        command=[str(godot),"--path",str(source),"--resolution","1280x720","--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle","--audio-driver","Dummy","--fixed-fps","60","--debug","--ignore-error-breaks","--verbose","--script","res://tools/shadow_batch_probe/integration.gd"]
        summary["commands"].append({"label":label,"command":command})
        run_night(command,env,source,output/"engine.log",timeout=60)
    sys.path.insert(0,"C:/Users/wps/AppData/Local/Temp/lantern_preview_pillow")
    from PIL import Image
    import numpy as np
    pairs=[]
    for cycle in (0,9):
        for label in ("baseline","shared","batched"):
            pairs.append((label+"_toggle_"+str(cycle),reports/label/f"world_cycle_{cycle}_reference.png",reports/label/f"world_cycle_{cycle}_candidate.png"))
        for label in ("shared","batched"):
            pairs.append(("production_vs_"+label+"_"+str(cycle),reports/"baseline"/f"world_cycle_{cycle}_reference.png",reports/label/f"world_cycle_{cycle}_candidate.png"))
    result=[]
    for name,a,b in pairs:
        left=np.asarray(Image.open(a).convert("RGBA")).astype(np.int16); right=np.asarray(Image.open(b).convert("RGBA")).astype(np.int16); diff=np.abs(left-right); changed=np.any(diff,axis=2)
        result.append({"case":name,"different_pixels":int(changed.sum()),"max_rgba":diff.max(axis=(0,1)).tolist()})
        if changed.any():
            preview=np.zeros_like(left,dtype=np.uint8); preview[:,:,:3]=np.minimum(diff[:,:,:3]*16,255).astype(np.uint8); preview[:,:,3]=255; Image.fromarray(preview).save(reports/(name+"_difference_x16.png"))
    summary.update(ok=all(x["different_pixels"]==0 for x in result),comparisons=result)
except Exception as error:
    summary["error"]=repr(error)
finally:
    save_report(reports/"summary.json",summary)
print(json.dumps(summary,indent=2),flush=True)
sys.exit(0 if summary["ok"] else 1)
