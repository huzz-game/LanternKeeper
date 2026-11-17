from pathlib import Path
import hashlib,io,json,re,sys
import numpy as np
from PIL import Image
run=Path(sys.argv[1]);source=run/'source';asset=source/'ui/run_end/reference_result/photo_button/art/photo_icon.png'
settings=asset.with_suffix('.png.import').read_text(encoding='utf-8')
assert 'process/fix_alpha_border=false' in settings
cache=re.search(r'^path="res://([^"]+)"',settings,re.M).group(1)
raw=(source/cache).read_bytes();offset=raw.index(b'RIFF');length=int.from_bytes(raw[offset+4:offset+8],'little')+8
assert raw[offset+12:offset+16]==b'VP8L'
decoded=Image.open(io.BytesIO(raw[offset:offset+length])).convert('RGBA')
decoded.save(run/'imported_photo_decoded.png')
expected=np.asarray(Image.open(asset).convert('RGBA'));actual=np.asarray(decoded)
report={'cache':cache,'cache_sha256':hashlib.sha256(raw).hexdigest(),'source_sha256':hashlib.sha256(asset.read_bytes()).hexdigest(),
    'fix_alpha_border':False,'size':list(decoded.size),'full_RGBA_exact':bool(np.array_equal(expected,actual)),
    'changed_pixels':int(np.any(expected!=actual,axis=2).sum())}
(run/'imported_rgba_audit.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report,indent=2));assert report['full_RGBA_exact']
