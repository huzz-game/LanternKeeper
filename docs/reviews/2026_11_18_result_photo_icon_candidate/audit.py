from pathlib import Path
import hashlib, json
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
files = ["photo_icon_v1.png", "photo_icon_v2.png"]
report = {"provider": "OpenAI built-in image_gen", "transparent_background_requested": True,
          "postprocessing": "none; generator PNG bytes copied unchanged", "candidates": []}
for name in files:
    path = HERE / name
    im = Image.open(path)
    rgba = np.asarray(im)
    alpha = rgba[:, :, 3]
    border = np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]])
    row = {"file": name, "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
           "mode": im.mode, "size": list(im.size), "alpha_min": int(alpha.min()),
           "alpha_max": int(alpha.max()), "transparent_pixels": int((alpha == 0).sum()),
           "translucent_pixels": int(((alpha > 0) & (alpha < 255)).sum()),
           "opaque_pixels": int((alpha == 255).sum()),
           "alpha_bbox": list(im.getchannel("A").getbbox()),
           "border_nonzero_count": int((border > 0).sum()),
           "border_alpha_max": int(border.max()),
           "interior_sample_alpha": {f"{x},{y}": int(alpha[y, x])
                                     for x,y in [(700,430),(700,500),(700,20),(200,500)]}}
    report["candidates"].append(row)
ref = ROOT / "docs/production/reference/result_victory_landscape_proposal.png"
report["approved_reference"] = {"file": str(ref.relative_to(ROOT)),
    "sha256": hashlib.sha256(ref.read_bytes()).hexdigest(), "crop_box": [370,708,431,763],
    "crop_sha256": hashlib.sha256((HERE/"reference_icon_crop.png").read_bytes()).hexdigest()}
report["evaluation"] = {"v1": "rejected: broad translucent haze and thick frame",
    "v2": "transparent candidate only; not approved or attached to production",
    "remaining_visual_differences": ["frame and sun proportions differ from approved crop",
        "reference copper contour/shadow is not pixel-identical", "no engine button-scale review yet"]}
(HERE/"alpha_audit.json").write_text(json.dumps(report, indent=2),encoding="utf-8")
print(json.dumps(report,indent=2))
