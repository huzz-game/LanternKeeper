"""Future runtime evidence gate; never reconstruct missing runtime rectangles."""
from pathlib import Path
import json,sys

first=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
second=json.loads(Path(sys.argv[2]).read_text(encoding='utf-8'))
results=[]
for a in first['captures']:
    b=next(c for c in second['captures'] if c['file']==a['file'])
    assert a['overlay_nodes']['present'] and b['overlay_nodes']['present']
    before={n['node']:n for n in a['overlay_nodes']['nodes']}
    after={n['node']:n for n in b['overlay_nodes']['nodes']}
    expected={'.','Shadow','TopLeft','TopRight','BottomLeft','BottomRight','Top','Bottom','Left','Right'}
    assert set(before)==set(after)==expected
    assert before['.']['global_rect']==a['geometry']['MapFrame']['rect']
    assert after['.']['global_rect']==b['geometry']['MapFrame']['rect']
    for name,node in before.items():
        other=after[name]
        for key in ['global_rect','position','size','anchors','offsets','layout_mode']:
            assert node[key]==other[key],(a['file'],name,key,node[key],other[key])
        assert node['size'][0]>0 and node['size'][1]>0,(name,'nonpositive size')
        assert node['layout_mode']==(0 if name=='TopLeft' else 1),(name,'layout mode')
        if name in ['TopLeft','TopRight','BottomLeft','BottomRight']:
            assert all(40<value<50 for value in node['size']),(name,'collapsed corner')
        if name in ['Top','Bottom']:
            assert node['size'][0]>400 and 6<node['size'][1]<14,(name,'collapsed edge')
        if name in ['Left','Right']:
            assert node['size'][1]>200 and 6<node['size'][0]<14,(name,'collapsed edge')
        if name=='Shadow':
            assert not node['visible'] and not node['visible_in_tree']
            assert other['visible'] and other['visible_in_tree']
        else:
            assert node['visible']==other['visible'] and node['visible_in_tree']==other['visible_in_tree']
    results.append({'file':a['file'],'runtime_nodes_checked':10,'geometry_exact':True,
                    'visibility_delta_only':'Shadow false -> true'})
print(json.dumps({'passed':True,'pairs':results},indent=2))
