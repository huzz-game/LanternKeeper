from pathlib import Path
import sys,tempfile,json,hashlib,subprocess
ROOT=Path.cwd();sys.path.insert(0,str(ROOT/'tools'))
from release_gate import make_snapshot,tree_manifest,isolated_environment,run_check,result_json
GODOT=Path('D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe')
REPORTS=ROOT/'build/reports/boss_local_pursuit_20261118'
WORK=Path(tempfile.mkdtemp(prefix='lantern_pursuit_frozen_'));SNAP=WORK/'source'
manifest=make_snapshot(ROOT,SNAP)
(REPORTS/'frozen.json').write_text(json.dumps({'workspace':str(WORK),'snapshot':str(SNAP),'fingerprint':hashlib.sha256(json.dumps(manifest,sort_keys=True).encode()).hexdigest()},indent=2),encoding='utf-8')
(REPORTS/'input_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
env=isolated_environment(WORK/'validation_user',GODOT)
def check(name,args,limit=90,structured=True):
 run_check(name,args,env,SNAP,REPORTS,timeout=limit,structured=structured)
 print(name+' PASS',flush=True)
check('clean_import',[str(GODOT),'--headless','--path',str(SNAP),'--import'],120,False)
# Compare the final regression against the original production algorithm, without touching live files.
relative='entities/enemies/shadows/shadow_enemy.gd';file=SNAP/relative;new=file.read_bytes()
old=subprocess.check_output(['git','show','HEAD:'+relative],cwd=ROOT)
(REPORTS/'original_shadow_enemy.gd.txt').write_bytes(old)
file.write_bytes(old)
args=[sys.executable,'-X','utf8','.agents/skills/godot/scripts/test/run_tests.py','.', '--select','test_world_obstacles','--timeout','60','--test-timeout','20','--log-file',str(REPORTS/'final_red_engine.log')]
try:
 try: check('final_red',args,75)
 except RuntimeError:
  result=result_json((REPORTS/'final_red.log').read_text(encoding='utf-8'))
  assert result['counts']['failed']==3 and result['counts']['errors']==0,result['counts']
  print('final_red EXPECTED '+json.dumps(result['counts']),flush=True)
 else: raise RuntimeError('Regression failed to reject original algorithm')
finally:file.write_bytes(new)
check('frozen_lint',[sys.executable,'-X','utf8','.agents/skills/godot/scripts/debug/lint_project.py','.'],30)
check('validate',[sys.executable,'-X','utf8','.agents/skills/godot/scripts/debug/validate_project.py','.','--warnings-as-errors','--timeout','90'],110)
check('all_tests',[sys.executable,'-X','utf8','.agents/skills/godot/scripts/test/run_tests.py','.', '--timeout','110','--test-timeout','20','--log-file',str(REPORTS/'all_tests_engine.log')],130)
for name in ('separated_obstacles','meadow_pursuit'):
 check('inspect_'+name,[str(GODOT),'--headless','--path',str(SNAP),'--script',str(SNAP/'.agents/skills/godot/scripts/core/dispatcher.gd'),'inspect_scene',json.dumps({'scene_path':'res://tests/fixtures/'+name+'.tscn'})],30)
check('smoke',[sys.executable,'-X','utf8','.agents/skills/godot/scripts/debug/smoke_scenes.py','.','--seconds','2','--jobs','4','--fuzz'],150)
post=tree_manifest(SNAP)
(REPORTS/'source_manifest.json').write_text(json.dumps(post,indent=2),encoding='utf-8')
print('VERIFIED '+str(SNAP),flush=True)
