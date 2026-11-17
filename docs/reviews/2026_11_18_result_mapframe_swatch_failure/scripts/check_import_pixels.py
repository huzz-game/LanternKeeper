"""Decode stored lossless WebP payloads without starting Godot."""
from pathlib import Path
import hashlib, io, json, re, sys
import numpy as np
from PIL import Image

run=Path(sys.argv[1]);strict='--strict' in sys.argv
art=run/'source/ui/run_end/reference_result/frame_candidate/art'
rows=[]
for name in ['top_left','top_right','bottom_left','bottom_right','top','bottom','left','right']:
    source=np.asarray(Image.open(art/f'{name}_cutout.png').convert('RGBA'))
    metadata=(art/f'{name}_cutout.png.import').read_text()
    cache=re.search(r'^path="res://([^"]+)"',metadata,re.M).group(1)
    data=(run/'source'/cache).read_bytes();offset=data.index(b'RIFF')
    length=int.from_bytes(data[offset+4:offset+8],'little')+8
    assert data[offset+12:offset+16]==b'VP8L'
    decoded=Image.open(io.BytesIO(data[offset:offset+length])).convert('RGBA')
    decoded.save(run/f'imported_{name}_decoded.png')
    actual=np.asarray(decoded);assert actual.shape==source.shape
    visible=source[:,:,3]>0;rgb_changed=np.any(actual[:,:,:3]!=source[:,:,:3],axis=2)
    row={'part':name,'cache':cache,'cache_sha256':hashlib.sha256(data).hexdigest(),
        'fix_alpha_border': 'process/fix_alpha_border=true' in metadata,
        'alpha_exact':bool(np.array_equal(actual[:,:,3],source[:,:,3])),
        'nonzero_alpha_rgb_exact':bool(np.array_equal(actual[:,:,:3][visible],source[:,:,:3][visible])),
        'full_rgba_exact':bool(np.array_equal(actual,source)),
        'rgb_changed_nonzero_alpha_pixels':int((rgb_changed&visible).sum()),
        'rgb_changed_zero_alpha_pixels':int((rgb_changed&~visible).sum())}
    row['passed']=row['alpha_exact'] and row['nonzero_alpha_rgb_exact'] and not row['fix_alpha_border']
    rows.append(row)
report={'parts':rows,'passed':all(x['passed'] for x in rows),
    'gate':'All alpha bytes exact; RGB exact wherever source alpha is nonzero. Zero-alpha hidden RGB differences are separately reported, never described as full-file identity.'}
(run/'cache_pixel_check.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2))
raise SystemExit(1 if strict and not report['passed'] else 0)
