"""Deterministic geometric masks/crops explicitly requested for offline review.

Does not launch Godot, touch production resources, or generate replacement RGB art.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

here = Path(__file__).resolve().parent
root = here.parents[2]
spec = json.loads((here/'contours.json').read_text())
source_path = root/spec['source']
source_bytes = source_path.read_bytes()
assert hashlib.sha256(source_bytes).hexdigest() == spec['source_sha256']
source = Image.open(source_path)
assert source.mode == 'RGB' and source.size == (1672,941)
art = here/'candidate/art'
art.mkdir(parents=True,exist_ok=True)
review = here/'review'
review.mkdir(exist_ok=True)
records=[]
assets={}
checker = Image.new('RGB',(480,480))
dc=ImageDraw.Draw(checker)
for y in range(0,480,24):
    for x in range(0,480,24):
        value=70 if (x//24+y//24)%2 else 180
        dc.rectangle((x,y,x+23,y+23),fill=(value,value,value))
for name,part in spec['parts'].items():
    x,y,w,h=part['source_rect']
    crop=source.crop((x,y,x+w,y+h))
    # Exact subpixel-center point-in-polygon avoids Pillow's inclusive endpoint
    # raster adding a faint, unintended row outside a declared straight edge.
    yy,xx=np.meshgrid((np.arange(h*8)+0.5)/8,(np.arange(w*8)+0.5)/8,indexing='ij')
    inside=np.zeros((h*8,w*8),dtype=bool)
    polygon=part['polygon']
    for (ax,ay),(bx,by) in zip(polygon,polygon[1:]+polygon[:1]):
        if ay!=by:
            inside ^= ((ay>yy)!=(by>yy)) & (xx < (bx-ax)*(yy-ay)/(by-ay)+ax)
    mask=Image.fromarray(np.rint(inside.reshape(h,8,w,8).mean(axis=(1,3))*255).astype('uint8'))
    rgba=crop.convert('RGBA');rgba.putalpha(mask)
    crop.save(art/f'{name}_rgb.png');mask.save(art/f'{name}_coverage.png')
    rgba.save(art/f'{name}_cutout.png')
    assert np.array_equal(np.asarray(rgba)[:,:,:3],np.asarray(crop))
    for point in part['excluded_probe_points']:
        assert mask.getpixel(tuple(point))==0,(name,point)
    values=np.asarray(rgba)
    retained=values[:,:,3]>0
    # Diagnostic only, never used to derive the mask or recolor/remove pixels.
    blue_dominant=retained & (values[:,:,2].astype(int)>values[:,:,0].astype(int)+12)
    records.append({'name':name,'source_rect':part['source_rect'],
        'rgb_exactly_equals_source_crop':True,'coverage_pixels':int(retained.sum()),
        'excluded_probe_points_zero':True,
        'blue_dominant_diagnostic_pixels':int(blue_dominant.sum()),
        'alpha_origin':'authored geometry, not source alpha'})
    assets[name]=(crop,mask,rgba)
    if '_' in name:
        page=Image.new('RGB',(1500,570),(25,25,30));d=ImageDraw.Draw(page)
        d.text((12,8),f'OFFLINE ASSET DIAGNOSTIC: {name} | source {part["source_rect"]}',fill='white')
        original=crop.resize((480,480),Image.Resampling.NEAREST)
        annotation=original.copy();ad=ImageDraw.Draw(annotation)
        points=[(a*8,b*8) for a,b in part['polygon']]
        ad.line(points+[points[0]],fill=(50,255,70),width=2)
        for px,py in part['excluded_probe_points']:
            ad.ellipse((px*8-4,py*8-4,px*8+4,py*8+4),fill=(255,20,150))
        display=checker.copy();large=rgba.resize((480,480),Image.Resampling.NEAREST)
        display.paste(large,(0,0),large)
        page.paste(annotation,(10,48));page.paste(mask.resize((480,480),Image.Resampling.NEAREST).convert('RGB'),(510,48));page.paste(display,(1010,48))
        d.text((10,30),'Source / green coverage contour / magenta exclusion probes',fill='white')
        d.text((510,30),'New geometric coverage (not recovered alpha)',fill='white')
        d.text((1010,30),'Unchanged source RGB through new coverage',fill='white')
        d.text((10,544),'Not a game screenshot. No color-keying or source RGB repaint. Mixed edge detail can be lost.',fill='white')
        page.save(review/f'{name}_contour_review.png')

# Diagnostic assembly uses only the eight independently masked clean crops.
# Sampling the full top span would retain the original overlapping title plaque.
frame=Image.new('RGBA',(791,500),(0,0,0,0))
for name,position in [('top_left',(0,0)),('top_right',(731,0)),('bottom_left',(0,439)),('bottom_right',(731,439))]:
    frame.alpha_composite(assets[name][2],position)
for name,position,size in [('top',(60,0),(671,14)),('bottom',(60,485),(671,15)),
                           ('left',(0,60),(15,379)),('right',(776,60),(15,379))]:
    # Only the long axis changes; corners and cross-section thickness do not.
    frame.alpha_composite(assets[name][2].resize(size,Image.Resampling.BILINEAR),position)
frame.save(review/'assembled_frame_cutout.png')
# Shadow is reconstructed geometry, deliberately kept separate from source RGB.
# Padding accommodates blur; no game screenshot is modified to create this view.
padding=12
silhouette=Image.new('L',(791+2*padding,500+2*padding))
ImageDraw.Draw(silhouette).rounded_rectangle((padding+2,padding+2,padding+789,padding+498),radius=43,fill=255)
shifted=Image.new('L',silhouette.size);shifted.paste(silhouette,(0,2))
blur=np.asarray(shifted.filter(ImageFilter.GaussianBlur(2.0))).astype(float)
outer=(255-np.asarray(silhouette).astype(float))/255.0
shadow_alpha=Image.fromarray(np.rint(blur*outer*0.55).astype('uint8'))
shadow=Image.new('RGBA',silhouette.size,(0,0,0,0));shadow.putalpha(shadow_alpha)
shadow.save(art/'reconstructed_shadow_diagnostic.png')
panel=Image.new('RGBA',silhouette.size,(38,22,46,255))
plain=panel.copy();plain.alpha_composite(frame,(padding,padding))
shaded=panel.copy();shaded.alpha_composite(shadow);shaded.alpha_composite(frame,(padding,padding))
sheet=Image.new('RGB',(plain.width*2,plain.height+35),(20,20,25));d=ImageDraw.Draw(sheet)
sheet.paste(plain.convert('RGB'),(0,35));sheet.paste(shaded.convert('RGB'),(plain.width,35))
d.text((12,10),'OFFLINE ASSET ONLY: rim on flat background',fill='white')
d.text((plain.width+12,10),'Rim + reconstructed shadow; no game render',fill='white')
sheet.save(review/'rim_shadow_asset_comparison.png')

report={'status':'offline_geometric_candidate_not_imported_not_engine_verified',
    'source':spec['source'],'source_sha256':spec['source_sha256'],'source_mode':'RGB',
    'original_alpha_available':False,'source_rgb_recolored':False,'parts':records,
    'preview_assembly':'Four exact corner crops plus separately masked edge strips, bilinear long-axis scaling only; not a full-reference crop or game screenshot.',
    'shadow':{'origin':'reconstructed geometry, not extracted source alpha',
              'native_blur_sigma':2.0,'offset':[0,2],'opacity':0.55,'padding':padding,
              'status':'diagnostic separate layer; not selected or attached'},
    'production_modified':False,'engine_started':False,'whole_screen_visual_gate':'FAIL'}
report['files']=[{'path':p.relative_to(here).as_posix(),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
    for p in sorted(art.glob('*.png'))]
(here/'candidate_manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps({'parts':records,'status':report['status']},indent=2))
