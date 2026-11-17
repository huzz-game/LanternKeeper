from pathlib import Path
import json,hashlib,shutil,subprocess,math
import numpy as np
from PIL import Image

out=Path(__file__).resolve().parent
root=out.parents[2]
frozen=json.loads((out/'source.json').read_text(encoding='utf-8'))
src=Path(frozen['path'])
phases=['baseline_verified','layout_only','aspect_only','aspect_clipped']
manifests={p:json.loads((out/p/'capture_manifest.json').read_text(encoding='utf-8')) for p in phases}
separation=[]
for prior,phase in [('layout_only','aspect_only'),('aspect_only','aspect_clipped')]:
    old={c['file']:c for c in manifests[prior]['captures']}
    for c in manifests[phase]['captures']:
        b=old[c['file']]
        a=np.asarray(Image.open(out/prior/c['file']).convert('RGB'))
        z=np.asarray(Image.open(out/phase/c['file']).convert('RGB'))
        delta=np.any(a!=z,axis=2);h,w=delta.shape
        y,x=np.where(delta)
        outside=delta.copy()
        # Conservative physical display bounds enclosing the actual map control.
        outside[math.floor(155*h/720):math.ceil(533*h/720),
                math.floor(61*w/1280):math.ceil(665*w/1280)]=False
        rec={'prior':prior,'phase':phase,'file':c['file'],
             'geometry_identical':b['geometry']==c['geometry'],'slots_identical':b['slots']==c['slots'],
             'changed_pixels':int(delta.sum()),'outside_map_pixels':int(outside.sum()),
             'bbox':[int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)] if x.size else None}
        assert rec['geometry_identical'] and rec['slots_identical'] and rec['outside_map_pixels']==0
        if 'photo_export' in c:
            old_image=Image.open(b['photo_export']['path']).convert('RGB')
            new_image=Image.open(c['photo_export']['path']).convert('RGB')
            if phase=='aspect_only':
                # Fixed viewport-width reduction, not reference-image registration.
                rec['export_equals_previous_center_776x480']=np.array_equal(
                    np.asarray(old_image.crop((60,0,836,480))),np.asarray(new_image))
            else:
                rec['export_unchanged']=old_image.tobytes()==new_image.tobytes()
                assert rec['export_unchanged']
        separation.append(rec)
(out/'phase_separation.json').write_text(json.dumps(separation,indent=2),encoding='utf-8')

prefix='ui/run_end/reference_result/'
expected={p:h for p,h in frozen['files'].items() if p.startswith(prefix)}
current={p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
         for p in (root/prefix).rglob('*') if p.is_file()}
assert current.keys()==expected.keys()
crlf=[]
for p,h in current.items():
    if h!=expected[p]:
        raw=(root/p).read_bytes()
        assert hashlib.sha256(raw.replace(b'\r\n',b'\n')).hexdigest()==expected[p],p
        crlf.append(p)
status=subprocess.run(['git','status','--porcelain','--',prefix],cwd=root,capture_output=True,text=True,check=True).stdout
assert not status,status
(out/'production_unchanged.json').write_text(json.dumps({'verified':True,
    'base_commit':frozen['commit'],'files':current,'crlf_only':crlf,'git_status':status},indent=2))

candidate=out/'candidate_source';candidate.mkdir(exist_ok=True)
names=['reference_result.tscn','result_flower_map.tscn','map_display_clip.gdshader',
       'map_display_clip.tres','test_result_view.gd']
for name in names:shutil.copy2(src/prefix/name,candidate/name)
for suffix in ['.uid']:
    p=src/prefix/('map_display_clip.gdshader'+suffix)
    if p.exists():shutil.copy2(p,candidate/p.name)
changes=[]
for name in names:
    rel=prefix+name
    digest=hashlib.sha256((src/rel).read_bytes()).hexdigest()
    changes.append({'file':rel,'sha256':digest,'base_sha256':frozen['files'].get(rel)})
(out/'candidate_files.json').write_text(json.dumps({'status':'review_pending_not_merged',
 'files':changes,'excluded':'capture instrumentation and disconnected reference_frame_samples are not production candidate files'},indent=2))

tests=json.loads((out/'validation/tests.log').read_text(encoding='utf-8').splitlines()[0])
assertions=sum(t.get('asserts',0) for t in tests['results'])
summaries={p:json.loads((out/(p+'_visual_summary.json')).read_text()) for p in phases}
table=[]
for state in ['victory','save_failed','revive']:
    vals=[summaries[p][state]['full']['mae'] for p in phases]
    table.append('| '+state+' | '+' | '.join(f'{v:.5f}' for v in vals)+' |')
report='''# Result layout candidate — review pending, production unchanged

Frozen source: cca4deefa219392ba9c75681fb4ea1a5775775ee. Engine used only the isolated
source in source.json, isolated APPDATA/TEMP and a bounded120s wrapper. Engine window
has been released; no further engine work is planned without the coordinator's window.

## Four separate stages

- baseline_verified: unchanged frozen product with two-size capture instrumentation.
- layout_only: dispatcher layout plan only, original896x480 viewport/materials.
- aspect_only: layout plus the independent776x480 viewport/centering change. The name
  means aspect-only delta relative to layout_only, not a baseline without layout.
- aspect_clipped: the one authorized targeted fix for actual rectangular map corners
  covering the frame's rounded gold rim. A display-only alpha clip restores the inner
  rounded edge; viewport exports, source RGB and progress data are unchanged.

Each stage has12 main engine screenshots: two data sets x three states x two sizes
(1280x720,1672x941), plus6 focused PhotoStatus screenshots and6 real exported PNGs.
Total valid evidence:72 framebuffer screenshots and24 exported PNGs. Seed42, short
stationary run plus injected result-state flags; controlled_full is a3400-illuminated
cell comparison fixture. These are controlled UI evidence, not natural victory or
release-package proof. The initial baseline/ directory is diagnostic-only: the capture
tool initially failed to scale1672 mouse coordinates, so three clicks missed. It is
retained but excluded from all accepted A/B pairs; baseline_verified fixes the input
coordinate transform and all six actual clicks/export operations succeed.

## Measured geometry and behavior

At1280: MapFrame=(61,155,604,378), versus baseline(50,163,608,324). Photo=(258,539,236,47),
versus(236,493,236,47). PhotoStatus=(500,542,165,40), real/focusable/scrollable with
unchanged tooltip semantics. First art control122x128 gives visible frame about106x94;
wick control124x126 gives about107x109. Five dots, equipment identities/ranks/icons and
wick badge semantics are unchanged.142 nodes and15 persistent connections inspected;
Photo signal is correctly serialized from the new PhotoRow path.

For every12-pair stage: actual map4096 cells/hash equals the input and baseline, all
equipment identities/ranks/icons/point strings/badges match. World extent remains
480x480: baseline[208,0,688,480] within896x480, candidate[148,0,628,480] within776x480.
Both include the entire64x64 world rectangle. Every state/size successfully routes a
real mouse click through action_requested to the capture handler, view.snapshot and
Image.save_png. This uses the real page snapshot and PNG writer but is an isolated
handler, not a claim that the full production controller/save-profile flow was run.
Layout-only exports equal baseline byte hash. Aspect exports are776x480. Corner-clip
exports equal aspect-only bytes. phase_separation.json records the fixed60px-per-side
viewport reduction comparison separately from the untouched full-reference comparison.

Statistics bounds and pixels are identical. All measured existing Footer control
bounds are identical. At1280, pixels belowy590 are identical. At1672, victory has3581
changed Footer pixels (channel delta at most2), revive33 (at most1), and save-failed0.
These small differences are localized to existing button/text rasterization, consistent
with changed ancestor transform arithmetic; their precise cause was not independently
proven. They are retained, not hidden by tolerance or described as zero visual change.

PhotoStatus ends aty582 while Notice begins586. Focus outline and button shadow leave
very tight visual space; no text overlay is evident in the inspected actual screenshots,
but this remains a visual-review concern, not passed merely because rectangles separate.
The Photo button hit rectangle reachesy586. Existing keyboard/gamepad/mouse/focus tests
pass. No extra layout correction was spent here; the single targeted fix addressed the
clear map-corner overlap. Full artwork frame matching remains incomplete: map frame is
still the existing thin rim, and equipment material differs from the approved reference.
The8 original-image straight-edge resources remain disconnected; contaminated corners,
fake map flowers/icons/numbers have never been inserted into the candidate UI.

## Native full-reference metrics

tools/visual_compare.py used original1672x941 approved images, unchanged hashes, zero
excluded regions, no alignment, recoloring or threshold relaxation. Cropped strips are
review aids only. All three strict visual gates remain FAIL. Lower error is not completion.

| State | Baseline | Layout only | Layout + aspect | Final corner fix |
|---|---|---|---|---|
'''+ '\n'.join(table)+f'''

## Validation and delivered files

Isolated lint0 errors/0 warnings; validate95 scenes0 errors/0 warnings. Existing10 tests
passed with{assertions} assertions and0 orphan nodes. One old test initially failed because it
hardcoded light center(448,240); it now verifies the light is at the actual viewport center.
Light radius/authored landmark/source isolation assertions remain. The original failure
is preserved in validation/tests_old_center.log. Capture logs contain no SCRIPT ERROR.
No third size, new image generation, statistics material work, export build or long chain.

candidate_source/ contains the five proposed product/test files; candidate_files.json
lists exact hashes. Capture instrumentation and the disconnected reference-frame sample
assets are excluded from proposed product changes. layout_only/validated_source and
aspect_only/validated_source preserve intermediate resources. production_unchanged.json
verifies all75 owned production files against freeze (CRLF-only checkout differences
explicitly listed) and an empty owned git status. No production copy or commit was made.
'''
(out/'review_handoff.md').write_text(report,encoding='utf-8')
print('phase separation',len(separation),'pairs; outside-map changes all zero')
print('center crop equality',[r['export_equals_previous_center_776x480'] for r in separation if 'export_equals_previous_center_776x480' in r])
print('assertions',assertions,'production unchanged',len(current),'candidate files',len(changes))
