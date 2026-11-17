from pathlib import Path
import json,subprocess,sys
from PIL import Image
out=Path(__file__).resolve().parent
root=out.parents[2]
phase=sys.argv[1]
summary={}
for state in ['victory','save_failed','revive']:
    ref=root/f'docs/production/reference/result_{state}_landscape_proposal.png'
    filename=f'controlled_full_{state}_1672.png'
    dest=out/f'compare_{phase}_{state}'
    result=subprocess.run([sys.executable,str(root/'tools/visual_compare.py'),str(ref),
       str(out/phase/filename),'--out',str(dest),'--config',str(out/'compare_config.json')],
       capture_output=True,text=True,encoding='utf-8')
    if result.returncode not in [0,1]:raise RuntimeError(result.stdout+result.stderr)
    r=json.loads((dest/'report.json').read_text())
    summary[state]={'full':r['global'],'regions':r['regions'],'passed':r['passed']}
    # Native crop strips only for review; full native-image comparison above is authoritative.
    for name,rect in [('photo_boundary',(60,675,1615,820)),('equipment',(890,320,1605,755))]:
        parts=[Image.open(p).convert('RGB').crop(rect) for p in
            [ref,out/'baseline_verified'/filename,out/phase/filename]]
        sheet=Image.new('RGB',(parts[0].width,parts[0].height*3))
        for i,p in enumerate(parts):sheet.paste(p,(0,i*p.height))
        sheet.save(out/f'{phase}_{state}_{name}.png')
(out/(phase+'_visual_summary.json')).write_text(json.dumps(summary,indent=2))
for state,d in summary.items(): print(state,'MAE',d['full']['mae'],'regions',
                                    [(r['name'],r['mae']) for r in d['regions']])
