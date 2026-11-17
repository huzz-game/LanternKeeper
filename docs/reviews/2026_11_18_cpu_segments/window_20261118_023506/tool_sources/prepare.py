"""Offline-only preparation. Never launches Godot or samples performance."""
from pathlib import Path
import hashlib,json,subprocess,tempfile,shutil,re,sys

ROOT=Path.cwd()
OUT=ROOT/'build/cpu_profile_prepare_4ae891e'
COMMIT=subprocess.check_output(['git','rev-parse','4ae891e^{commit}'],text=True).strip()
assert COMMIT=='4ae891ee2e76a0320d8e5b3a92f6f7a2839758c7'
WORK=Path(tempfile.mkdtemp(prefix='lantern_cpu_4ae891e_'))
BASE=WORK/'baseline';BASE.mkdir()
denied={'.git','.godot','__pycache__','node_modules','.venv','venv','_source','reviews','evidence','build','dist','exports'}
roots={'.agents','addons','autoloads','core','components','entities','weapons','upgrades','stages','game','ui','assets','localization','tests','docs','tools'}
rows=subprocess.check_output(['git','ls-tree','-rz',COMMIT]).split(b'\0')
manifest={};omitted=[]
reader=subprocess.Popen(['git','cat-file','--batch'],stdin=subprocess.PIPE,stdout=subprocess.PIPE)
for row in rows:
    if not row:continue
    meta,rawname=row.split(b'\t',1);mode,kind,oid=meta.decode().split();name=rawname.decode();rel=Path(name)
    if kind!='blob' or mode=='120000' or any(p in denied for p in rel.parts) or (len(rel.parts)>1 and rel.parts[0] not in roots):
        omitted.append(name);continue
    reader.stdin.write(oid.encode()+b'\n');reader.stdin.flush()
    header=reader.stdout.readline().decode().split();size=int(header[2])
    data=reader.stdout.read(size);assert reader.stdout.read(1)==b'\n'
    assert hashlib.sha1(b'blob '+str(size).encode()+b'\0'+data).hexdigest()==oid
    path=BASE/rel;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
    manifest[name]={'git_blob':oid,'bytes':size,'sha256':hashlib.sha256(data).hexdigest()}
reader.stdin.close();assert reader.wait()==0
(OUT/'commit_source_manifest.json').write_text(json.dumps(manifest,indent=2))
(OUT/'excluded_paths.json').write_text(json.dumps(omitted,indent=2))

# Only synchronous functions are wrapped. The original body is byte-for-byte retained.
targets={
 'game/night/night_world.gd':['_physics_process','_tick_field','_tick_spawning','_tick_enemies','_tick_weapons','_tick_character_effects','_tick_shots','_tick_glimmers','_tick_events','nearest_enemy','area_damage','_draw'],
 'game/bloom/bloom_field.gd':['_process','_draw','tick','illuminate','nearest_flower','fill_polygon','erode'],
 'entities/enemies/shadows/shadow_enemy.gd':['tick','_draw'],
 'components/world_mover/world_mover.gd':['resolve_motion','can_reach'],
 'entities/projectiles/glimmer_shot/glimmer_shot.gd':['tick'],
 'entities/player/ah_ying/lantern_hero.gd':['step'],
}
segments=[];changes={}
for name,functions in targets.items():
    original=(BASE/name).read_text(encoding='utf-8')
    text=original
    for function in functions:
        pattern=rf'^func {re.escape(function)}\((.*?)\) -> ([^:\n]+):\n'
        match=re.search(pattern,text,re.M|re.S)
        assert match,function
        params,ret=match.group(1),match.group(2)
        args=', '.join(p.strip().split(':')[0] for p in params.split(',') if p.strip())
        sid=len(segments);segments.append({'id':sid,'path':name,'function':function,'kind':'inclusive_function_wall_usec'})
        signature=match.group(0)
        wrapper=signature+'\tvar _cpu_started: int = CPU_PROBE.begin()\n'
        call=f'_cpu_body_{function}({args})'
        wrapper+= ('\t'+call+'\n') if ret=='void' else f'\tvar _cpu_result: {ret} = {call}\n'
        wrapper+=f'\tCPU_PROBE.finish({sid}, _cpu_started)\n'
        if ret!='void':wrapper+='\treturn _cpu_result\n'
        wrapper+='\n\n'+signature.replace('func '+function+'(', 'func _cpu_body_'+function+'(',1)
        text=text[:match.start()]+wrapper+text[match.end():]
    # Attach a shared script resource, not a runtime node or an autoload.
    text=re.sub(r'^(extends [^\n]+\n)',r'\1\nconst CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")\n',text,count=1,flags=re.M)
    changes[name]=text

def span(name,begin_line,end_line,label,indent):
    text=changes[name];assert text.count(begin_line)==1 and text.count(end_line)==1
    sid=len(segments);segments.append({'id':sid,'path':name,'function':label,'kind':'inclusive_block_wall_usec'})
    prefix='\t'*indent
    text=text.replace(begin_line,prefix+f'var _cpu_span_{sid}: int = CPU_PROBE.begin()\n'+begin_line,1)
    text=text.replace(end_line,end_line+prefix+f'CPU_PROBE.finish({sid}, _cpu_span_{sid})\n',1)
    changes[name]=text

span('components/world_mover/world_mover.gd','\t\tvar collision: KinematicCollision2D = move_and_collide(\n',
     '\t\t\tremainder, false, collision_margin, true)\n','native_move_and_collide',2)
span('game/bloom/bloom_field.gd','\t\t_mask_texture.update(_mask)\n',
     '\t\t_mask_texture.update(_mask)\n','native_mask_texture_update',2)
span('game/night/night_world.gd','\t\tfor n: int in range(enemies.size() - 1, -1, -1):\n',
     '\t\t\t\t\tbreak\n\t\tif shot.life <= 0.0:\n','shot_enemy_collision_loop',2)
# The collision-loop end marker contains the following if; place finish before that if.
last=len(segments)-1
changes['game/night/night_world.gd']=changes['game/night/night_world.gd'].replace(
    f'\t\tif shot.life <= 0.0:\n\t\tCPU_PROBE.finish({last}, _cpu_span_{last})\n',
    f'\t\tCPU_PROBE.finish({last}, _cpu_span_{last})\n\t\tif shot.life <= 0.0:\n')

probe=f'''extends RefCounted
## Analysis only: elapsed wall time includes scheduling and instrumentation overhead.
static var enabled: bool = false
static var timed: bool = true
static var usec: PackedInt64Array = PackedInt64Array()
static var calls: PackedInt64Array = PackedInt64Array()


static func configure(with_clock: bool) -> void:
\ttimed = with_clock
\tusec.resize({len(segments)})
\tcalls.resize({len(segments)})
\treset()
\tenabled = true


static func reset() -> void:
\tusec.fill(0)
\tcalls.fill(0)


static func stop() -> void:
\tenabled = false


static func begin() -> int:
\treturn Time.get_ticks_usec() if enabled and timed else 0


static func finish(segment: int, started: int) -> void:
\tif enabled:
\t\tif timed:
\t\t\tusec[segment] += Time.get_ticks_usec() - started
\t\tcalls[segment] += 1
'''

original_driver=(BASE/'tools/profile_rendered_night.gd').read_text(encoding='utf-8')
driver=original_driver.replace('extends SceneTree\n','extends SceneTree\n\nconst CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")\n',1)
driver=driver.replace('var _app: Node','var _segment_usec: Array[PackedInt64Array] = []\nvar _segment_calls: Array[PackedInt64Array] = []\nvar _physics_frames: PackedInt64Array = PackedInt64Array()\nvar _app: Node',1)
driver=driver.replace('\t_options = decoded as Dictionary','\t_options = decoded as Dictionary\n\tCPU_PROBE.configure(bool(_options.get("cpu_timed", true)))',1)
driver=driver.replace('\tvar sample_started: int = Time.get_ticks_usec()','\tCPU_PROBE.reset()\n\tvar physics_start: int = Engine.get_physics_frames()\n\tvar sample_started: int = Time.get_ticks_usec()',1)
driver=driver.replace('\t\t_frames.append((now - previous) / 1000.0)','\t\t_segment_usec.append(CPU_PROBE.usec.duplicate())\n\t\t_segment_calls.append(CPU_PROBE.calls.duplicate())\n\t\t_physics_frames.append(Engine.get_physics_frames() - physics_start)\n\t\t_frames.append((now - previous) / 1000.0)',1)
driver=driver.replace('\tvar ended: int = Time.get_ticks_usec()','\tvar ended: int = Time.get_ticks_usec()\n\tCPU_PROBE.stop()',1)
driver=driver.replace('\t\t"raw": {','\t\t"cpu_segments": {"timed": CPU_PROBE.timed, "cumulative_usec_by_frame": _segment_usec,\n\t\t\t"cumulative_calls_by_frame": _segment_calls, "physics_frames_by_frame": _physics_frames,\n\t\t\t"caveat": "Inclusive elapsed wall durations; nested spans overlap. Never sum parent/child. No correction or overhead subtraction."},\n\t\t"raw": {',1)
driver=driver.replace('\t\t"process_rolling_max_ms":', '\t\t"active_physics_2d_objects": Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS),\n\t\t"physics_2d_collision_pairs": Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS),\n\t\t"physics_2d_islands": Performance.get_monitor(Performance.PHYSICS_2D_ISLAND_COUNT),\n\t\t"shots": _world.shots.size(), "bloom_ratio": _world.field.ratio(),\n\t\t"instantiated_enemies": _world.get_node("EnemyPool").get_child_count(),\n\t\t"first_enemy_index": _world.enemies[0].get_index(),\n\t\t"process_rolling_max_ms":',1)

# Same observer in all variants. Workload/setup/input code is not edited.
for func in ['_setup_stress','_drive','_set_action','_release_input']:
    pat=rf'^func {func}\(.*?(?=^func |\Z)'
    assert re.search(pat,driver,re.M|re.S).group()==re.search(pat,original_driver,re.M|re.S).group()
for variant in ['baseline','count_only','timed']:
    dest=BASE if variant=='baseline' else WORK/variant
    if variant!='baseline':shutil.copytree(BASE,dest)
    (dest/'tools/cpu_segments.gd').write_bytes(probe.encode('utf-8'))
    (dest/'tools/profile_cpu_segments.gd').write_bytes(driver.encode('utf-8'))
    if variant!='baseline':
        for name,text in changes.items():(dest/name).write_bytes(text.encode('utf-8'))

def full_manifest(root):
    return {p.relative_to(root).as_posix():{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in root.rglob('*') if p.is_file()}
for variant in ['baseline','count_only','timed']:
    (OUT/(variant+'_prepared_manifest.json')).write_text(json.dumps(full_manifest(WORK/variant),indent=2))
(OUT/'segments.json').write_text(json.dumps(segments,indent=2))
report={'status':'prepared_offline_not_engine_validated','engine_started':False,'performance_sampled':False,
 'commit':COMMIT,'workspace':str(WORK),'variants':['baseline','count_only','timed'],
 'segments':len(segments),'committed_files':len(manifest),'exclusions':'Archived evidence/reviews/source packs/caches excluded; all included bytes verified against commit blob OIDs.',
 'production_changed':False,'candidate_optimization':False,'validation_pending':['import','parse/check-only','behavioral equivalence check','clock overhead calibration','exclusive rendered samples']}
(OUT/'prepare_summary.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
