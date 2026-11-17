import os, pathlib, subprocess, json, sys, hashlib, time
p=pathlib.Path(__file__).resolve().parent
g="D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
env=os.environ.copy(); env["APPDATA"]=str(p/"userdata"); env["XDG_DATA_HOME"]=str(p/"userdata"); env["PYTHONUTF8"]="1"
report={"runs":[],"started":time.time()}
commands=[[g,"--headless","--path",str(p),"--editor","--import","--quit"]]
for mode in ("local","shared"):
    commands.append([g,"--path",str(p),"--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle","--audio-driver","Dummy","--resolution","640x192","--disable-vsync",f"res://{mode}.tscn"])
for label,cmd in zip(("import","local","shared"),commands):
    result=subprocess.run(cmd,env=env,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=18)
    log=result.stdout+result.stderr
    (p/f"{label}.log").write_text(log,encoding="utf-8")
    report["runs"].append({"label":label,"command":cmd,"returncode":result.returncode,"log":f"{label}.log"})
sys.path.insert(0,str(pathlib.Path(os.environ["TEMP"])/"lantern_preview_pillow"))
from PIL import Image
import numpy as np
report["pixels"]=[]
for phase in range(3):
    a=np.asarray(Image.open(p/f"local_{phase}.png").convert("RGBA")).astype(np.int16)
    b=np.asarray(Image.open(p/f"shared_{phase}.png").convert("RGBA")).astype(np.int16)
    d=np.abs(a-b)
    report["pixels"].append({"phase":phase,"size":list(a.shape),"max_rgba":d.max(axis=(0,1)).tolist(),"different_pixels":int(np.any(d,axis=2).sum()),"nonzero_alpha":int((a[:,:,3]>0).sum())})
a=np.asarray(Image.open(p/"local_0.png").convert("RGBA")).astype(np.int16)
b=np.asarray(Image.open(p/"local_1.png").convert("RGBA")).astype(np.int16)
report["positive_control_changed_pixels"]=int(np.any(a!=b,axis=2).sum())
report["finished"]=time.time()
(p/"comparison.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
print(json.dumps(report,indent=2))
