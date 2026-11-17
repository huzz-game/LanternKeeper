from pathlib import Path
import hashlib, json, subprocess, tempfile, zipfile, shutil

ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent
COMMIT = 'cca4deefa219392ba9c75681fb4ea1a5775775ee'
OUT.mkdir(parents=True, exist_ok=True)
record = OUT/'source.json'
if record.exists():
    frozen = json.loads(record.read_text(encoding='utf-8'))
    SRC = Path(frozen['path'])
else:
    SRC = Path(tempfile.mkdtemp(prefix='lantern_result_layout_cca4dee_'))/'source'
    SRC.mkdir()
    archive = SRC.parent/'source.zip'
    subprocess.run(['git','archive','--format=zip','-o',str(archive),COMMIT],cwd=ROOT,check=True)
    with zipfile.ZipFile(archive) as package:
        package.extractall(SRC)
    files = {p.relative_to(SRC).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
             for p in SRC.rglob('*') if p.is_file()}
    frozen = {'path':str(SRC),'commit':COMMIT,'method':'git archive committed freeze',
              'engine_started':False,'files':files}
    record.write_text(json.dumps(frozen,indent=2),encoding='utf-8')

PAGE = 'ui/run_end/reference_result/'
B = 'Margin/Frame/Column/Body'
L = B+'/Left'
R = B+'/Right'
F = 'Margin/Frame/Column/Footer'
actions=[]
def configure(path, **properties):
    actions.append({'type':'configure_node','node_path':path,'properties':properties})
def node(parent,name,kind,index=-1,**properties):
    actions.append({'type':'add_node','parent_node_path':parent,'node_name':name,
                    'node_type':kind,'index':index,'properties':properties})
def move(path,parent,index):
    actions.append({'type':'reparent_node','node_path':path,'new_parent_node_path':parent,
                    'keep_global_transform':False,'index':index})
def vec(x,y):
    return {'__type':'Vector2','x':x,'y':y}

# Keep the right column/statistics x-position unchanged: 11 + 604 + 21 = 636.
configure(B, **{'theme_override_constants/separation':0})
node(B,'LeftPadding','Control',0,custom_minimum_size=vec(11,0),mouse_filter=2)
node(B,'ColumnGap','Control',2,custom_minimum_size=vec(21,0),mouse_filter=2)
configure(L,size_flags_stretch_ratio=604.0/544.0)
configure(L+'/MapTitle',custom_minimum_size=vec(0,29),
          **{'theme_override_font_sizes/font_size':1})
configure(L+'/MapFrame',custom_minimum_size=vec(0,378))

# Feedback remains real/focusable/scrollable, beside the existing photo button.
node(L,'PhotoRow','HBoxContainer',2,custom_minimum_size=vec(0,47),
     mouse_filter=2,**{'theme_override_constants/separation':6})
node(L+'/PhotoRow','Balance','Control',0,size_flags_horizontal=3,
     size_flags_stretch_ratio=1.16,mouse_filter=2)
move(L+'/Photo',L+'/PhotoRow',1)
move(L+'/PhotoStatus',L+'/PhotoRow',2)
configure(L+'/PhotoRow/Photo',custom_minimum_size=vec(236,47),
          size_flags_horizontal=0,size_flags_vertical=4)
configure(L+'/PhotoRow/PhotoStatus',custom_minimum_size=vec(0,40),
          size_flags_horizontal=3,size_flags_vertical=4,focus_mode=2)

# Existing transparent border artwork stays for the layout-only A/B phase.
configure(R+'/Arts',size_flags_horizontal=4,**{'theme_override_constants/separation':6})
configure(R+'/Wicks',size_flags_horizontal=4,**{'theme_override_constants/separation':6})
for name in ['ArtOne','ArtTwo','ArtThree','ArtFour']:
    configure(R+'/Arts/'+name,custom_minimum_size=vec(122,128))
for name in ['WickOne','WickTwo','WickThree','WickFour']:
    configure(R+'/Wicks/'+name,custom_minimum_size=vec(124,126))
configure(R+'/ArtsTitle',custom_minimum_size=vec(0,22),
          **{'theme_override_font_sizes/font_size':1})
configure(R+'/ArtsTitle/Caption',offset_top=-0.5,offset_bottom=-0.5)
for name in ['LeftDivider','RightDivider']:
    configure(R+'/ArtsTitle/'+name,offset_top=-12.5,offset_bottom=11.5)
configure(R+'/WicksTitle',custom_minimum_size=vec(0,29),
          **{'theme_override_font_sizes/font_size':1})
configure(R+'/WicksTitle/Caption',offset_top=5.0,offset_bottom=5.0)
for name in ['LeftDivider','RightDivider']:
    configure(R+'/WicksTitle/'+name,offset_top=-7.0,offset_bottom=17.0)
configure(R+'/Detail',custom_minimum_size=vec(0,21))

# Body receives 16 extra logical pixels. Footer content remains bottom anchored
# at its original global rectangles, rather than being pushed down by minimum size.
configure(F,custom_minimum_size=vec(0,84))
configure(F+'/Layer',custom_minimum_size=vec(0,84))
configure(F+'/Layer/NoticeLayout',anchor_top=1.0,anchor_bottom=1.0,
          offset_top=-96.0,offset_bottom=4.0)
configure(F+'/Layer/SavedLayout',anchor_top=1.0,anchor_bottom=1.0,
          offset_top=-100.0,offset_bottom=0.0)
configure(F+'/Layer/SavedDivider',anchor_top=1.0,anchor_bottom=1.0,
          offset_top=-87.0,offset_bottom=-83.0)
configure('Margin/Frame/Column/TitlePlate/Backdrop',grow_horizontal=1,grow_vertical=1)
plan={'scene_path':'res://'+PAGE+'reference_result.tscn','actions':actions}
(OUT/'layout_ops.json').write_text(json.dumps(plan,indent=2),encoding='utf-8')
aspect={'scene_path':'res://'+PAGE+'result_flower_map.tscn','actions':[
 {'type':'configure_node','node_path':'SubViewport',
  'properties':{'size':{'__type':'Vector2i','x':776,'y':480}}},
 *[{'type':'configure_node','node_path':'SubViewport/'+name,
    'properties':{'position':vec(388,240)}}
   for name in ['TerrainContext','BloomField','MeadowScenery']]]}
(OUT/'map_aspect_ops.json').write_text(json.dumps(aspect,indent=2),encoding='utf-8')

# Untouched approved source and disconnected proposed sampling resources only.
art=SRC/PAGE/'art/reference_frame_samples'
art.mkdir(parents=True,exist_ok=True)
reference=SRC/'docs/production/reference/result_victory_landscape_proposal.png'
raw=art/'approved_result_victory.png'
shutil.copy2(reference,raw)
rects={
    'map_top':(170,201,110,10),'map_bottom':(180,691,120,10),
    'map_left':(79,300,11,240),'map_right':(859,300,11,240),
    'equipment_top':(1125,360,82,10),'equipment_bottom':(1125,480,82,10),
    'equipment_left':(1094,390,11,69),'equipment_right':(1226,390,13,69)}
for name,rect in rects.items():
    text='[gd_resource type="AtlasTexture" format=3]\n\n'
    text+='[ext_resource type="Texture2D" path="res://'+PAGE+'art/reference_frame_samples/approved_result_victory.png" id="Source"]\n\n'
    text+='[resource]\natlas = ExtResource("Source")\nregion = Rect2('+', '.join(map(str,rect))+')\nfilter_clip = true\n'
    (art/(name+'.tres')).write_text(text,encoding='utf-8')
manifest={'status':'offline_unconnected_candidates_not_imported_or_validated',
 'source':'docs/production/reference/result_victory_landscape_proposal.png',
 'sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'size':[1672,941],'mode':'RGB',
 'original_bytes_unchanged':raw.read_bytes()==reference.read_bytes(),
 'regions_xywh':rects,'corners_not_created':'Contaminated by map foliage or icon glow; no rectangular corner assets are wired.',
 'constraints':'No source color editing, no fake center/map/icons/text, no shader yet, original strict full reference remains unchanged.'}
(art/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
(OUT/'sampling_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')

changed=[]
for p in (SRC/PAGE).rglob('*'):
    if not p.is_file():continue
    rel=p.relative_to(SRC).as_posix();digest=hashlib.sha256(p.read_bytes()).hexdigest()
    if frozen['files'].get(rel)!=digest:
        changed.append({'file':rel,'status':'added' if rel not in frozen['files'] else 'modified',
                        'sha256':digest})
assert all(c['status']=='added' and '/reference_frame_samples/' in c['file'] for c in changed)
assert hashlib.sha256((SRC/PAGE/'reference_result.tscn').read_bytes()).hexdigest()==frozen['files'][PAGE+'reference_result.tscn']
(OUT/'file_delta.json').write_text(json.dumps({'actual_isolated_changes':changed,
  'planned_existing_scene_change':'layout_ops.json not applied; requires released engine window',
  'production_changes':[],'engine_started':False},indent=2),encoding='utf-8')
print(json.dumps({'source':str(SRC),'commit':COMMIT,'planned_operations':len(actions),
                  'new_disconnected_files':len(changed),'engine_started':False}))
