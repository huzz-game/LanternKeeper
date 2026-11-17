from pathlib import Path
import sys,json,difflib
base=Path(__file__).resolve().parent; reports=base/"reports_final_prepare"; reports.mkdir(exist_ok=False)
sys.path.insert(0,str(base/"baseline/tools"))
from release_gate import run_check,isolated_environment,tree_manifest,result_json
from playtest_nights import save_report
godot=Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
summary={"ok":False,"source_commit":json.loads((base/"freeze.json").read_text())["git_commit"],"scope":"corrected current-version candidate prepared; no new performance samples"}
try:
    assert json.loads((base/"reports_prepare/prepare_summary.json").read_text())["ok"]
    assert json.loads((base/"reports_visual/summary.json").read_text())["ok"]
    for label in ("baseline","candidate"):
        source=base/label; env=isolated_environment(base/(label+"_final_prepare"),godot); env["PYTHONUTF8"]="1"
        run_check(label+"_lint",[sys.executable,str(source/".agents/skills/godot/scripts/debug/lint_project.py"),str(source),"--pretty"],env,source,reports,timeout=30)
        run_check(label+"_probe_parse",[str(godot),"--headless","--path",str(source),"--check-only","--script","res://tools/profile_rendered_night.gd"],env,source,reports,timeout=30,structured=False)
        test=result_json((base/"reports_prepare"/(label+"_root_tests.log")).read_text())
        assert test["counts"]["passed"]==97 and test["counts"]["failed"]==0
        summary[label+"_tests"]=test["counts"]
        lifecycle=json.loads((base/"reports_visual"/label/"lifecycle.json").read_text())
        assert len(lifecycle["rows"])==20
        assert len({tuple(x["pool_ids"]) for x in lifecycle["rows"]})==1
        assert {x["instantiated"] for x in lifecycle["rows"]}=={184}
        assert {x["active"] for x in lifecycle["rows"]}=={0,180}
    manifests={label:tree_manifest(base/label) for label in ("baseline","candidate")}
    for label,manifest in manifests.items(): save_report(reports/(label+"_frozen_manifest.json"),manifest)
    changed=sorted(k for k in set(manifests["baseline"])|set(manifests["candidate"]) if manifests["baseline"].get(k)!=manifests["candidate"].get(k))
    previous=json.loads((base/"reports_prepare/prepare_summary.json").read_text())["changed_files"]
    assert changed==previous
    ref=(base/"baseline/entities/enemies/shadows/shadow_enemy.gd").read_bytes(); cand=(base/"candidate/entities/enemies/shadows/shadow_enemy.gd").read_bytes()
    assert cand.replace(b"sprite.set_instance_shader_parameter",b"(sprite.material as ShaderMaterial).set_shader_parameter")==ref
    for rel in ["core/utils/seeded_rng.gd","core/data/night_profile.gd","core/pool/object_pool.gd","game/night/night_world.gd","components/world_mover/world_mover.gd","tools/profile_rendered_night.gd","tools/shadow_batch_probe/integration.gd"]:
        assert (base/"baseline"/rel).read_bytes()==(base/"candidate"/rel).read_bytes(),rel
    patch=[]
    for name in changed:
        a=base/"baseline"/name; b=base/"candidate"/name
        patch.extend(difflib.unified_diff(a.read_text().splitlines(True) if a.exists() else [],b.read_text().splitlines(True) if b.exists() else [],fromfile="baseline/"+name,tofile="candidate/"+name))
    (reports/"candidate.patch").write_text("".join(patch),encoding="utf-8")
    summary.update(ok=True,status="prepared_only_no_samples",changed_files=changed,visual_pairs=6,ai_unchanged_except_four_render_calls=True)
except Exception as error:
    summary["error"]=repr(error)
finally:
    save_report(reports/"prepare_summary.json",summary)
print(json.dumps(summary,indent=2),flush=True)
sys.exit(0 if summary["ok"] else 1)
