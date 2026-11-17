from pathlib import Path
import hashlib,json
from PIL import Image

out=Path(__file__).resolve().parent
dest=out/'production_gate'
gate=json.loads((dest/'gate_report.json').read_text(encoding='utf-8'))
assert gate['status']=='engine_checks_passed_pending_offline_probe_review'
probe=json.loads((dest/'probe/probe_report.json').read_text(encoding='utf-8'))
prior=json.loads((out/'aspect_clipped/capture_manifest.json').read_text(encoding='utf-8'))
records=[]
for case in probe['cases']:
    assert case['page']=='result'
    assert case['input_cells']==case['actual_cells']==4096
    assert case['input_hash']==case['actual_hash'] and case['world_fully_inside']
    assert case['map_viewport']==[776,480]
    assert case['saved']==(case['state']=='victory')
    assert case['export_exists'] and case['feedback_focused']
    png=Path(case['export_path']);assert png.is_file()
    assert Image.open(png).size==(776,480)
    assert Path(case['controller_tooltip']).resolve()==png.resolve()
    assert '已保存' in case['controller_feedback']
    prior_name='controlled_full_%s_%d.png'%(case['state'],case['viewport'][0])
    previous=next(x for x in prior['captures'] if x['file']==prior_name)
    differences={k:{'previous':previous['geometry'][k]['rect'],'production':v['rect']}
                 for k,v in case['geometry'].items() if previous['geometry'][k]['rect']!=v['rect']}
    assert not differences,differences
    # Actual starter equipment remains data-driven; no fixture rank or art is inserted.
    records.append({'state':case['state'],'size':case['viewport'],
      'data_hash':case['actual_hash'],'full_world':True,'geometry_matches_isolated_candidate':True,
      'export_path':str(png),'export_size':[776,480],
      'export_sha256':hashlib.sha256(png.read_bytes()).hexdigest(),
      'arts':[{'id':a.get('id',''),'rank':a.get('rank',0)} for a in case['arts']],
      'wicks':[{'id':a.get('id',''),'rank':a.get('rank',0)} for a in case['wicks']]})
tests=json.loads((dest/'tests.log').read_text(encoding='utf-8').splitlines()[0])
validate=json.loads((dest/'validate.log').read_text(encoding='utf-8').splitlines()[0])
assert tests['ok'] and tests['counts']['failed']==0 and validate['ok']
assert validate['counts']['errors']==validate['counts']['warnings']==0
report={'status':'numeric_and_export_checks_passed_pending_image_review','cases':records,
        'tests':tests['counts'],'assertions':sum(r.get('asserts',0) for r in tests['results']),
        'validate_counts':validate['counts'],'natural_chain':False,
        'source_distinction':'Current production main controller with new view; forced endings, distinct from original cca4dee QA chain',
        'visual_gate':'Whole-screen strict comparison remains FAIL; approved local change only'}
(dest/'probe_review.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
