from pathlib import Path
import sys,json,os,time,traceback
base=Path(__file__).resolve().parent; source=base/"source"; reports=base/"reports_round16_lifecycle_fallback"; reports.mkdir(exist_ok=True)
sys.path.insert(0,str(source/"tools"))
from release_gate import isolated_environment,run_check
from playtest_nights import run_night
binary=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
env=isolated_environment(base/"userdata",binary)
env["LANTERN_SHADOW_PROBE_OUT"]=str(reports)
report={"ok":False,"scope":"fixed-state pixel equivalence; no performance samples"}
try:
    command=[str(binary),"--path",str(source),"--resolution","1280x720","--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle","--audio-driver","Dummy","--fixed-fps","60","--debug","--ignore-error-breaks","--verbose","res://tools/shadow_batch_probe/fixture.tscn"]
    report["command"]=command
    run_night(command,env,source,reports/"fixture.log",timeout=60)
    sys.path.insert(0,"C:/Users/wps/AppData/Local/Temp/lantern_preview_pillow")
    from PIL import Image
    import numpy as np
    fixture=json.loads((reports/"fixture_report.json").read_text(encoding="utf-8"))
    cases=sorted({row["case"] for row in fixture["cases"]})
    result=[]
    for label in cases:
        a=np.asarray(Image.open(reports/f"{label}_reference.png").convert("RGBA")).astype(np.int16)
        b=np.asarray(Image.open(reports/f"{label}_candidate.png").convert("RGBA")).astype(np.int16)
        difference=np.abs(a-b)
        changed=np.any(difference,axis=2)
        yy,xx=np.where(changed)
        item={"case":label,"different_pixels":int(changed.sum()),"max_rgba":difference.max(axis=(0,1)).tolist(),"nonzero_alpha_reference":int((a[:,:,3]>0).sum()),"bbox":None if not len(xx) else [int(xx.min()),int(yy.min()),int(xx.max())+1,int(yy.max())+1]}
        result.append(item)
        if changed.any():
            image=np.zeros_like(a,dtype=np.uint8); image[:,:,:3]=np.minimum(difference[:,:,:3]*16,255).astype(np.uint8); image[:,:,3]=255
            Image.fromarray(image).save(reports/f"{label}_difference_x16.png")
    report.update(cases=result,ok=all(row["different_pixels"]==0 for row in result))
except Exception as error:
    report["error"]=repr(error)
finally:
    (reports/"comparison.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
print(json.dumps(report,indent=2),flush=True)
sys.exit(0 if report["ok"] else 1)
