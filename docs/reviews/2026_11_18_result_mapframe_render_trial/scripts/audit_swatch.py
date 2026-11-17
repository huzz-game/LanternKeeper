from pathlib import Path
import json, sys
import numpy as np
from PIL import Image

run=Path(sys.argv[1])
image=np.asarray(Image.open(run/'swatch.png').convert('RGBA')).astype(int)
pairs=[('top_left',0,0,70,0,60,60),('top_right',160,0,230,0,60,60),
    ('bottom_left',320,0,390,0,60,60),('bottom_right',480,0,550,0,60,60),
    ('top',0,80,130,80,110,14),('bottom',0,110,130,110,120,15),
    ('left',300,80,330,80,15,240),('right',380,80,410,80,15,240)]
rows=[]
for name,rx,ry,sx,sy,w,h in pairs:
    ref=image[ry:ry+h,rx:rx+w];actual=image[sy:sy+h,sx:sx+w]
    delta=np.abs(actual-ref);opaque=ref[:,:,3]==255
    row={'part':name,'rgba_max_delta':int(delta.max()),'alpha_max_delta':int(delta[:,:,3].max()),
         'opaque_rgb_max_delta':int(delta[:,:,:3][opaque].max())}
    row['passed']=row['rgba_max_delta']<=1 and row['opaque_rgb_max_delta']==0
    rows.append(row)
filter_delta=np.abs(image[160:192,0:32,:3]-image[160:192,48:80,:3])
audit={'parts':rows,'filter_max_delta':int(filter_delta.max()),
    'passed':all(x['passed'] for x in rows) and int(filter_delta.max())<=1,
    'reference':'Independent direct RGBA cutouts at 1:1; analytic white-alpha-on-black filtering fixture',
    'threshold_scope':'Swatch quantization only; full-image visual gate is unchanged'}
(run/'swatch_audit.json').write_text(json.dumps(audit,indent=2),encoding='utf-8')
print(json.dumps(audit,indent=2))
raise SystemExit(0 if audit['passed'] else 1)
