"""Summarize preserved raw data without removing samples or subtracting overhead."""
from pathlib import Path
import sys,json,math,statistics,hashlib
OUT=Path(__file__).resolve().parent
REPORT=Path(sys.argv[1]).resolve()
summary=json.loads((REPORT/'summary.json').read_text())
assert summary['ok'] and len(summary['runs'])==9
segments=json.loads((OUT/'segments.json').read_text())
def stats(values):
    s=sorted(values);assert s
    return {'count':len(s),'mean':statistics.mean(s),'min':s[0],'max':s[-1],
            'p50':s[math.ceil(len(s)*0.5)-1],'p95':s[math.ceil(len(s)*0.95)-1],
            'p99':s[math.ceil(len(s)*0.99)-1]}
all_runs=[]
for item in summary['runs']:
    result=json.loads(Path(item['report']).read_text())
    cpu=result['cpu_segments'];variant=item['variant']
    totals=cpu['cumulative_usec_by_frame'][-1];calls=cpu['cumulative_calls_by_frame'][-1]
    steps=cpu['physics_frames_by_frame'][-1]
    assert cpu['timed']==(variant=='timed')
    if variant=='baseline':assert not any(calls) and not any(totals)
    elif variant=='count_only':assert any(calls) and not any(totals)
    else:assert any(calls) and any(totals)
    assert all(a<=b for a,b in zip(cpu['physics_frames_by_frame'],cpu['physics_frames_by_frame'][1:]))
    measurements=[]
    for definition in segments:
        i=definition['id'];previous=0;deltas=[]
        for frame in cpu['cumulative_usec_by_frame']:
            deltas.append((frame[i]-previous)/1000);previous=frame[i]
        measurements.append(dict(definition,calls=calls[i],inclusive_ms=totals[i]/1000,
            calls_per_physics_step=calls[i]/steps,
            inclusive_ms_per_physics_step=totals[i]/1000/steps,
            inclusive_ms_per_observed_frame=totals[i]/1000/result['sample_frames'],
            usec_per_call=totals[i]/calls[i] if calls[i] else None,
            inclusive_ms_per_frame_distribution=stats(deltas)))
    all_runs.append({'variant':variant,'report':item['report'],'seconds':result['sample_actual_seconds'],
        'physics_steps':steps,'frames':result['sample_frames'],'frame_ms':stats(result['raw']['frame_ms']),
        'draw_calls':stats(result['raw']['draw_calls']),'render_cpu_ms':stats(result['raw']['render_cpu_ms']),
        'observer_ms':stats(result['raw']['probe_ms']),
        'gpu_available':result['render_gpu_ms']['available'],
        'segments':measurements,'population_samples':len(result['population_samples_4hz']),
        'active_physics_2d_objects':stats([p['active_physics_2d_objects'] for p in result['population_samples_4hz']]),
        'physics_2d_collision_pairs':stats([p['physics_2d_collision_pairs'] for p in result['population_samples_4hz']])})
groups={}
for variant in ['baseline','count_only','timed']:
    runs=[r for r in all_runs if r['variant']==variant]
    groups[variant]={metric:stats([r['frame_ms'][metric] for r in runs]) for metric in ['mean','p95','p99']}
    groups[variant]['observer_mean_ms']=stats([r['observer_ms']['mean'] for r in runs])
    groups[variant]['draw_calls_mean']=stats([r['draw_calls']['mean'] for r in runs])
    groups[variant]['render_cpu_mean_ms']=stats([r['render_cpu_ms']['mean'] for r in runs])
timed=[r for r in all_runs if r['variant']=='timed']
ranking=[]
for definition in segments:
    i=definition['id'];rows=[r['segments'][i] for r in timed]
    ranking.append(dict(definition,
        ms_per_physics_step=stats([r['inclusive_ms_per_physics_step'] for r in rows]),
        ms_per_observed_frame=stats([r['inclusive_ms_per_observed_frame'] for r in rows]),
        calls_per_physics_step=stats([r['calls_per_physics_step'] for r in rows]),
        usec_per_call=stats([r['usec_per_call'] for r in rows if r['usec_per_call'] is not None]) if any(r['calls'] for r in rows) else None))
ranking.sort(key=lambda r:r['ms_per_observed_frame']['mean'],reverse=True)
cal=json.loads((REPORT/'clock_calibration.json').read_text())
calibration={str(mode):stats([r['wall_usec']/r['iterations'] for r in cal['rows'] if r['mode']==mode]) for mode in range(3)}
base=groups['baseline']['mean']['mean']
aggregate={'ok':True,'commit':summary['commit'],'runs':all_runs,'group_run_statistics':groups,
    'inclusive_ranking':ranking,'calibration_wall_usec_per_iteration':calibration,
    'count_only_fullframe_mean_delta_percent':100*(groups['count_only']['mean']['mean']/base-1),
    'timed_fullframe_mean_delta_percent':100*(groups['timed']['mean']['mean']/base-1),
    'caveats':['Three independent runs per group; range and raw data retained; no significance claim.',
    'Inclusive elapsed wall time, not CPU busy time. Ancestor and descendant timings overlap. Exclusive self time not measured.',
    'Per-physics-step normalization of render callbacks is a ratio only, not a physics cost attribution.',
    'Instrumentation and observer costs retained; synthetic calibration is not subtracted.',
    'Fixed 180-enemy fixture, editor executable, ANGLE, Dummy audio, not release or mobile performance.',
    'CPU render timing and frame boundaries are not aligned for subtraction. GPU zero-only samples unavailable.']}
(REPORT/'aggregate.json').write_text(json.dumps(aggregate,indent=2),encoding='utf-8')
lines=['# CPU segmentation investigation','',f"Frozen source: `{summary['commit']}`.",'',
 'All preflight gates and nine rendered runs passed. No production changes or candidate optimizations.',
 '', '| Variant | Mean frame ms (3-run range) | P95 ms (3-run range) | Observer mean ms |',
 '|---|---:|---:|---:|']
for variant,g in groups.items():
    m=g['mean'];p=g['p95'];lines.append(f"| {variant} | {m['mean']:.3f} ({m['min']:.3f}–{m['max']:.3f}) | {p['mean']:.3f} ({p['min']:.3f}–{p['max']:.3f}) | {g['observer_mean_ms']['mean']:.4f} |")
lines+=['','The P95 column averages the three independently computed P95 values; it is not a pooled P95.',
 '', '| Inclusive segment | Mean ms per observed frame | Mean ms per physics step (normalization only) |',
 '|---|---:|---:|']
for r in ranking:
    lines.append(f"| {r['path']}::{r['function']} | {r['ms_per_observed_frame']['mean']:.4f} | {r['ms_per_physics_step']['mean']:.4f} |")
lines+=['','Caveats:','']+['- '+c for c in aggregate['caveats']]
lines+=['','Raw results, exact command lines, screenshots, import/parse/behavior/calibration logs and frozen manifests are retained in this directory.']
(REPORT/'readme.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
manifest={p.relative_to(REPORT).as_posix():{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in REPORT.rglob('*') if p.is_file() and p.name!='evidence_manifest.json'}
(REPORT/'evidence_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps({'groups':groups,'count_delta_percent':aggregate['count_only_fullframe_mean_delta_percent'],'timed_delta_percent':aggregate['timed_fullframe_mean_delta_percent'],'top_segments':ranking[:8],'calibration':calibration}))
