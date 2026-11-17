from pathlib import Path
import json,re,hashlib

OUT=Path(__file__).resolve().parent
frozen=json.loads((OUT/'source.json').read_text(encoding='utf-8'))
SRC=Path(frozen['path'])
prefix='ui/run_end/reference_result/'
rows=[]
results=[]
for plan_file in ['layout_ops.json','map_aspect_ops.json']:
    plan=json.loads((OUT/plan_file).read_text(encoding='utf-8'))
    relative=plan['scene_path'].removeprefix('res://')
    text=(SRC/relative).read_text(encoding='utf-8')
    assert hashlib.sha256((SRC/relative).read_bytes()).hexdigest()==frozen['files'][relative]
    nodes={}
    for block in re.split(r'\n(?=\[)',text):
        if not block.startswith('[node '):continue
        header=block.splitlines()[0]
        name=re.search(r'name="([^"]+)"',header).group(1)
        match=re.search(r'parent="([^"]+)"',header)
        parent=match.group(1) if match else None
        path=name if parent=='.' else (parent+'/'+name if parent else '.')
        props={line.split(' = ',1)[0]:line.split(' = ',1)[1]
               for line in block.splitlines()[1:] if ' = ' in line}
        nodes[path]=props
    initial=set(nodes)
    for action in plan['actions']:
        kind=action['type']
        if kind=='add_node':
            parent=action['parent_node_path'];assert parent in nodes,parent
            path=parent+'/'+action['node_name'];assert path not in nodes
            nodes[path]={};rows.append([plan_file,path,'[add node]',None,action['node_type']])
            for k,v in action['properties'].items():nodes[path][k]=v
        elif kind=='reparent_node':
            old=action['node_path'];parent=action['new_parent_node_path']
            assert old in nodes and parent in nodes
            # Only leaf Photo/PhotoStatus are moved; never re-own instanced subtrees.
            assert not any(p.startswith(old+'/') for p in nodes)
            new=parent+'/'+old.rsplit('/',1)[1]
            nodes[new]=nodes.pop(old)
            rows.append([plan_file,old,'[reparent]',old,new])
        elif kind=='configure_node':
            path=action['node_path'];assert path in nodes,path
            for key,value in action['properties'].items():
                rows.append([plan_file,path,key,nodes[path].get(key,'<default or inherited>'),value])
                nodes[path][key]=value
        else:raise AssertionError(kind)
    results.append({'plan':plan_file,'operations':len(plan['actions']),
                    'node_paths_resolve_offline':True,'source_scene_unchanged':True,
                    'node_count_before':len(initial),'node_count_after':len(nodes),
                    'engine_verified':False})
(OUT/'offline_review.json').write_text(json.dumps({'results':results,'property_delta':rows},indent=2),encoding='utf-8')
def pretty(value):
    return str(value) if not isinstance(value,(dict,list)) else json.dumps(value)
lines=['# Planned property delta — NOT applied or engine validated','',
       'Frozen source: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Existing scene files are unchanged.',
       'New nodes are static dispatcher declarations, not a runtime scene builder.','',
       '| Plan | Node | Property | Before | Planned after |','|---|---|---|---|---|']
for plan,path,key,old,new in rows:
    lines.append('| '+ ' | '.join(pretty(v).replace('|','\\|') for v in [plan,path,key,old,new])+' |')
(OUT/'property_delta.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print(json.dumps(results,indent=2))
