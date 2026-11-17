from pathlib import Path
import hashlib,json
import numpy as np
from PIL import Image

BASE=Path(__file__).resolve().parent.parent
RUN=BASE/'layout_trial_ebde35e3'
OLD=BASE/'retry_b026172f/phases'
def read(path):return json.loads(path.read_text(encoding='utf-8'))
results=[]
baseline=read(OLD/'baseline/capture_manifest.json')['captures']
for stage in ['fixed_rim','fixed_shadow']:
    for row in read(RUN/stage/'capture_manifest.json')['captures']:
        original=next(x for x in baseline if x['file']==row['file'])
        old_pixels=np.asarray(Image.open(OLD/'rim_only'/row['file']))
        pixels=np.asarray(Image.open(RUN/stage/row['file']))
        diff=np.any(pixels!=old_pixels,axis=2)
        nodes={x['node']:x for x in row['overlay_nodes']['nodes']}
        export=f"export_{row['state']}_{row['viewport'][0]}.png"
        results.append({'stage':stage,'file':row['file'],
            'outer_geometry_equal':row['geometry']==original['geometry'],
            'slots_equal':row['slots']==original['slots'],
            'progress_sha256_equal':row['actual_progress_sha256']==original['actual_progress_sha256'],
            'progress_cells':row['actual_progress_cells'],'world_fully_inside':row['world_fully_inside'],
            'export_bytes_equal':(RUN/stage/export).read_bytes()==(OLD/'baseline'/export).read_bytes(),
            'changed_pixels_vs_old_rim':int(diff.sum()),
            'all_ten_nodes_recorded':len(nodes)==10,
            'zero_size_nodes':[n for n,d in nodes.items() if 0 in d['size']],
            'shadow_offsets':nodes['Shadow']['offsets']})
report={'status':'REJECTED_TRUE_GEOMETRY_AND_VISUAL_FAILURE',
    'engine_rerun':False,'checker_modified':False,'production_modified':False,'results':results,
    'finding':'Explicit layout_mode keeps corners placed, but serialized anchors_preset overrides reset Shadow and four edge offsets to zero when the parent is reloaded. This explains the observed geometry, but the responsible serialization path needs an isolated reproduction before changing the dispatcher.'}
(RUN/'offline_review.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
