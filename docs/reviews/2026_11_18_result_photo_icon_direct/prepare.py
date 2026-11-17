from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np,json,hashlib,shutil

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
spec=json.loads((HERE/'contour.json').read_text(encoding='utf-8'))
reference=ROOT/spec['reference']
assert hashlib.sha256(reference.read_bytes()).hexdigest()==spec['reference_sha256']
x,y,w,h=spec['source_rect_xywh']
original=Image.open(reference)
crop=original.crop((x,y,x+w,y+h))
assert crop.mode=='RGB'
crop.save(HERE/'photo_rgb.png')
ss=8
mask_hi=Image.new('L',(w*ss,h*ss),0)
ImageDraw.Draw(mask_hi).polygon([(round(px*ss),round(py*ss)) for px,py in spec['polygon_local_pixel_edges']],fill=255)
mask=mask_hi.resize((w,h),Image.Resampling.BOX)
mask.save(HERE/'photo_coverage.png')
assert np.array_equal(np.asarray(Image.open(HERE/'photo_rgb.png')),np.asarray(original)[y:y+h,x:x+w])
# Review images are diagnostic only; the source RGB remains separate and exact.
cutout=crop.convert('RGBA');cutout.putalpha(mask)
cutout.save(HERE/'authored_coverage_preview.png')
board=Image.new('RGBA',(w,h),(60,60,60,255));draw=ImageDraw.Draw(board)
for gy in range(0,h,6):
    for gx in range(0,w,6):
        if (gx//6+gy//6)%2==0:draw.rectangle((gx,gy,gx+5,gy+5),fill=(100,100,100,255))
board.alpha_composite(cutout)
board.resize((w*10,h*10),Image.Resampling.NEAREST).save(HERE/'checker_review_10x.png')
overlay=Image.open(ROOT/'build/result_landscape/photo_icon_candidate/reference_icon_crop.png').convert('RGB').resize((610,550),Image.Resampling.NEAREST)
draw=ImageDraw.Draw(overlay)
draw.line([((px+x-370)*10,(py+y-708)*10) for px,py in spec['polygon_local_pixel_edges']+[spec['polygon_local_pixel_edges'][0]]],fill=(0,255,100),width=2)
overlay.save(HERE/'contour_review_10x.png')
shutil.copyfile(ROOT/'build/result_landscape/map_frame_preparation/candidate/geometry_coverage.gdshader',HERE/'geometry_coverage.gdshader')
report={'status':'offline_candidate_not_approved','reference_unchanged':hashlib.sha256(reference.read_bytes()).hexdigest()==spec['reference_sha256'],
    'source_rgb_exact':True,'source_size':[w,h],'logical_1280_size':[w*1280/1672,h*1280/1672],
    'original_alpha_available':False,'coverage_origin':'authored outer contour, interior opaque',
    'engine_started':False,'production_attached':False,
    'files':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in HERE.iterdir() if p.is_file()}}
(HERE/'manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
