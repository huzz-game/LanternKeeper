"""Read six preserved raw results; no outlier exclusion, correction or engine work."""
from pathlib import Path
import json,sys,statistics,math,hashlib
OUT=Path(__file__).resolve().parent;REPORT=Path(sys.argv[1]).resolve()
summary=json.loads((REPORT/'summary.json').read_text());assert summary['ok'] and len(summary['runs'])==6
def stats(values):
    values=sorted(values)
    return {'mean':statistics.mean(values),'min':values[0],'max':values[-1],
            'stdev':statistics.stdev(values) if len(values)>1 else 0.0}
runs=[]
for index,item in enumerate(summary['runs']):
    d=json.loads(Path(item['report']).read_text());raw=d['raw']['frame_ms'];ordered=sorted(raw)
    assert item['ok'] and len(raw)==d['sample_frames']
    assert math.isclose(statistics.mean(raw),d['main_thread_frame_interval_ms']['mean'],abs_tol=1e-9)
    assert ordered[math.ceil(len(raw)*.95)-1]==d['main_thread_frame_interval_ms']['p95']
    assert ordered[math.ceil(len(raw)*.99)-1]==d['main_thread_frame_interval_ms']['p99']
    runs.append({'order':index+1,'variant':item['variant'],'frames':len(raw),
                 'mean_ms':statistics.mean(raw),'p95_ms':item['frame_ms']['p95'],
                 'p99_ms':item['frame_ms']['p99'],'draw_mean':item['draw_calls']['mean'],
                 'render_cpu_mean_ms':item['render_cpu_ms']['mean'],
                 'observer_mean_ms':item['observer_ms']['mean'],
                 'population_observations':item['population_samples'],
                 'gpu_available':item['render_gpu_ms']['available'],
                 'sample_seconds':d['sample_actual_seconds'],'end_run_state':d['end_run_state'],
                 'device':d['gpu'],'processor':d['processor'],'driver':d['driver'],
                 'engine':d['engine'],'build_context':d['build_context']})
groups={variant:{key:stats([r[key] for r in runs if r['variant']==variant]) for key in ['mean_ms','p95_ms','p99_ms','draw_mean','render_cpu_mean_ms','observer_mean_ms']} for variant in ['baseline','candidate']}
pairs=[]
for offset in [0,2,4]:
    pair=runs[offset:offset+2];b=next(r for r in pair if r['variant']=='baseline');c=next(r for r in pair if r['variant']=='candidate')
    pairs.append({'pair':offset//2+1,'order':[r['variant'] for r in pair],
                  'mean_delta_ms':c['mean_ms']-b['mean_ms'],
                  'mean_reduction_percent':100*(1-c['mean_ms']/b['mean_ms']),
                  'p95_delta_ms':c['p95_ms']-b['p95_ms']})
reductions={key:100*(1-groups['candidate'][key]['mean']/groups['baseline'][key]['mean']) for key in ['mean_ms','p95_ms','p99_ms','draw_mean','render_cpu_mean_ms']}
aggregate={'ok':True,'source_commit':summary['source_commit'],'runs':runs,'groups':groups,
 'paired_differences':pairs,'group_mean_reductions_percent':reductions,
 'population_observations':sum(r['population_observations'] for r in runs),
 'percentile_summary':'Arithmetic mean of three per-run nearest-rank P95/P99 values, not pooled percentiles',
 'caveats':['Three fresh processes per variant; no significance claim; all raw samples retained.',
            'Real-time input scheduling is unchanged but not a frame-identical trajectory; draw count differences are not proof of rendering cuts.',
            'No CPU function/block instrumentation or cumulative timing arrays. Identical common observer cost is retained, never subtracted.',
            'Editor executable, fixed stress fixture, Dummy audio, not exported release/mobile or natural-play evidence.',
            'GPU timing unavailable, not zero GPU execution time. No CPU self-time conclusion from this uninstrumented experiment.']}
(REPORT/'aggregate.json').write_bytes(json.dumps(aggregate,indent=2).encode('utf-8'))
print(json.dumps({'groups':groups,'reductions_percent':reductions,'pairs':pairs,'population_observations':aggregate['population_observations']}))
