from pathlib import Path
import json,sys,hashlib
from PIL import Image
import numpy as np

out=Path(__file__).resolve().parent
phase=sys.argv[1]
before=json.loads((out/'baseline_verified/capture_manifest.json').read_text(encoding='utf-8'))
after=json.loads((out/phase/'capture_manifest.json').read_text(encoding='utf-8'))
byname={x['file']:x for x in before['captures']}
records=[]
for new in after['captures']:
    old=byname[new['file']]
    rec={'file':new['file'],'same_input_progress':old['progress_sha256']==new['progress_sha256'],
      'actual_progress_matches_input':new['actual_progress_sha256']==new['progress_sha256'],
      'actual_progress_cells':new['actual_progress_cells'],'full_world':new['world_fully_inside'],
      'map_viewport':new['map_viewport'],'world_rect_in_viewport':new['world_rect_in_viewport']}
    keys=['node','id','rank','icon','points','points_visible','badge','badge_visible']
    rec['same_equipment']=([{k:s[k] for k in keys} for s in old['slots']]
                           ==[{k:s[k] for k in keys} for s in new['slots']])
    rec['geometry_changes']={k:{'before':old['geometry'][k]['rect'],'after':v['rect']}
      for k,v in new['geometry'].items() if old['geometry'][k]['rect']!=v['rect']}
    rec['footer_bounds_unchanged']=all(old['bounds'][k]==new['bounds'][k]
      for k in ['Status','Retry','Return','Revive','Discard'])
    rec['statistics_bounds_unchanged']=old['geometry']['Statistics']==new['geometry']['Statistics']
    a=np.asarray(Image.open(out/'baseline_verified'/new['file']).convert('RGB'))
    b=np.asarray(Image.open(out/phase/new['file']).convert('RGB'))
    delta=np.any(a!=b,axis=2);y,x=np.where(delta)
    rec['changed_pixel_count']=int(delta.sum())
    rec['changed_bbox']=[int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)] if x.size else None
    h,w=delta.shape
    rec['statistics_changed_pixels']=int(delta[round(120*h/720):round(240*h/720),
       round(696*w/1280):round(1220*w/1280)].sum())
    rec['footer_changed_pixels_below_y590']=int(delta[round(590*h/720):,:].sum())
    if 'photo_export' in new:
        export=new['photo_export'];rec['photo_export']=export
        p=Path(export.get('path','__missing__'))
        rec['export_exists']=p.is_file()
        if p.is_file():
            rec['export_png_size']=list(Image.open(p).size)
            rec['export_sha256']=hashlib.sha256(p.read_bytes()).hexdigest()
        rec['feedback_focused']=new['photo_feedback']['focused']
    assert rec['same_input_progress'] and rec['actual_progress_matches_input']
    assert rec['actual_progress_cells']==4096 and rec['full_world'] and rec['same_equipment']
    records.append(rec)
report={'phase':phase,'pairs':records,
        'source_stable':json.loads((out/phase/'source_hashes.json').read_text())['stable']}
(out/(phase+'_audit.json')).write_text(json.dumps(report,indent=2),encoding='utf-8')
for r in records:
    if r['file']=='controlled_full_victory_1280.png':print(json.dumps(r,indent=2))
print('pairs',len(records),'progress/equipment/full_world PASS',
      'footer bounds',all(r['footer_bounds_unchanged'] for r in records),
      'stats bounds',all(r['statistics_bounds_unchanged'] for r in records),
      'exports',[(r['file'],r.get('photo_export',{}).get('error')) for r in records if 'photo_export' in r])
