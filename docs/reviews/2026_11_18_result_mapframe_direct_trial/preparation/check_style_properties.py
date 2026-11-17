from pathlib import Path
import json,sys
rim=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
shadow=json.loads(Path(sys.argv[2]).read_text(encoding='utf-8'))
results=[]
for a in rim['captures']:
    b=next(x for x in shadow['captures'] if x['file']==a['file'])
    sa=a['map_frame_style'];sb=b['map_frame_style']
    assert sa['class']==sb['class']=='StyleBoxFlat'
    pa=sa['stored_properties'];pb=sb['stored_properties']
    assert set(pa)==set(pb)
    changed={k:[pa[k],pb[k]] for k in pa if pa[k]!=pb[k]}
    assert changed=={'shadow_size':['3','0']},changed
    results.append({'file':a['file'],'stored_property_count':len(pa),'expected_changes':changed})
print(json.dumps({'passed':True,'pairs':results},indent=2))
