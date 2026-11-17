from pathlib import Path
import hashlib,json,math,subprocess,sys
import numpy as np
from PIL import Image

BASE=Path(__file__).resolve().parent.parent;ROOT=BASE.parents[2]
RUN=BASE/'direct_trial_f121f069';OLD=BASE/'retry_b026172f/phases'
def read(p):return json.loads(p.read_text(encoding='utf-8'))
region_results=[];strict={}
for stage in ['direct_rim','direct_shadow']:
    for row in read(RUN/stage/'capture_manifest.json')['captures']:
        image=np.asarray(Image.open(RUN/stage/row['file']))
        old=np.asarray(Image.open(OLD/'rim_only'/row['file']))
        delta=np.any(image!=old,axis=2);ys,xs=np.where(delta)
        style=row['map_frame_style'];nodes={x['node']:x for x in row['overlay_nodes']['nodes']}
        sx=image.shape[1]/1280;sy=image.shape[0]/720
        shadow=nodes['Shadow']['global_rect'];bound=[math.floor(shadow[0]*sx),math.floor(shadow[1]*sy),math.ceil((shadow[0]+shadow[2])*sx),math.ceil((shadow[1]+shadow[3])*sy)]
        allowed=np.zeros(delta.shape,dtype=bool);allowed[bound[1]:bound[3],bound[0]:bound[2]]=True
        region_results.append({'stage':stage,'file':row['file'],'changed_pixels_vs_previous_rim':int(delta.sum()),
            'changed_bbox':None if not len(xs) else [int(xs.min()),int(ys.min()),int(xs.max()+1),int(ys.max()+1)],
            'pixels_changed_outside_shadow_rect':int((delta & ~allowed).sum()),
            'style_storage_property_count':len(style['stored_properties'])})
    for state in ['victory','save_failed']:
        out=RUN/f'compare_{stage}_{state}'
        command=[sys.executable,str(ROOT/'tools/visual_compare.py'),
            str(ROOT/f'docs/production/reference/result_{state}_landscape_proposal.png'),
            str(RUN/stage/f'controlled_full_{state}_1672.png'),'--config',
            str(ROOT/'build/result_landscape/compare_config.json'),'--out',str(out)]
        result=subprocess.run(command,capture_output=True,text=True,encoding='utf-8')
        (RUN/f'compare_{stage}_{state}.log').write_text(result.stdout+result.stderr,encoding='utf-8')
        assert result.returncode in (0,1),result.stderr
        report=read(out/'report.json')
        assert not report['thresholds_changed_from_default'] and report['excluded_fraction']==0
        strict[f'{stage}_{state}']={'passed':report['passed'],'mae':report['global']['mae']}
report={'status':'GEOMETRY_STYLE_EXPORT_PASS_VISUAL_REVIEW_PENDING',
    'whole_screen_reference_gate':'FAIL','engine_released':True,'production_modified':False,
    'region_results':region_results,'strict_reference_results':strict,
    'limitations':['Controlled UI fixture, not natural gameplay or release evidence.',
    '1672 victory blank PhotoStatus focus outline remains from baseline.',
    '1280 save_failed long feedback remains clipped from baseline.',
    'Placeholder photo glyph is unchanged; separate candidate pending.',
    'Rim and reconstructed shadow appearance still require root visual review.']}
(RUN/'visual_review.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
