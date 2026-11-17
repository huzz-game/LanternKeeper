from pathlib import Path
import sys,json,time
root=Path(r"E:/code/huzz-game/LanternKeeper"); base=Path(__file__).resolve().parent; reports=base/"reports_production"
sys.path.insert(0,str(root/"tools"))
from release_gate import run_check,isolated_environment
from playtest_nights import save_report
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"); env=isolated_environment(base/"production_userdata",godot); env["PYTHONUTF8"]="1"
summary={"ok":False,"scope":"actual production repository checks after shared-material-only merge","started":time.time()}
try:
    run_check("production_import",[str(godot),"--headless","--path",str(root),"--import"],env,root,reports,timeout=120,structured=False)
    for name,script,extra in [("lint","debug/lint_project.py",["--pretty"]),("validate","debug/validate_project.py",["--warnings-as-errors"]),("root_tests","test/run_tests.py",[])]:
        result=run_check("production_"+name,[sys.executable,str(root/".agents/skills/godot/scripts"/script),str(root),*extra],env,root,reports,timeout=150)
        if name=="root_tests":
            summary["tests"]=result["report"]["counts"]
            assert summary["tests"]["passed"]==98 and summary["tests"]["failed"]==0
    run_check("production_inspect_enemy",[str(godot),"--headless","--path",str(root),"--script",".agents/skills/godot/scripts/core/dispatcher.gd","inspect_scene",json.dumps({"scene_path":"res://entities/enemies/shadows/shadow_enemy.tscn"})],env,root,reports,timeout=30,structured=False)
    reference=(base/"before/entities/enemies/shadows/shadow_enemy.gd").read_bytes(); current=(root/"entities/enemies/shadows/shadow_enemy.gd").read_bytes()
    assert current.replace(b"sprite.set_instance_shader_parameter",b"(sprite.material as ShaderMaterial).set_shader_parameter")==reference
    assert not (root/"components/enemy_shadow_batches").exists()
    summary.update(ok=True,ai_unchanged_except_four_render_calls=True)
except Exception as error:
    summary["error"]=repr(error)
finally:
    summary["ended"]=time.time(); save_report(reports/"summary.json",summary)
print(json.dumps(summary,indent=2),flush=True)
sys.exit(0 if summary["ok"] else 1)
