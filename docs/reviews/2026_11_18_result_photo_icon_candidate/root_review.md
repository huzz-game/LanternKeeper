# Root visual review — supersedes candidate status

Both generated versions are rejected. v2 is too wide, its upper-left circle too
large, its frame too thick, and its highlights too plastic compared with the
approved reference. The original prompts and audit are preserved as evidence.

Prompt assumption error: the 61×55 crop canvas was treated as the icon's own
aspect ratio and prompted as a horizontal 1.2:1 frame. The gold frame itself is
approximately crop x8..49/y8..48, near square. Requiring the icon interior to be
transparent was also an added assumption; the approved dark brown inset is part
of the appearance and may be retained. No further generation is planned now.

## Offline feasibility plan only

Investigate the approved original RGB at the measured roughly 41×41-pixel icon
body (around 31 px at logical 1280). Use an exact Atlas region plus a separately
authored outer-silhouette coverage mask, following the map-frame approach. Keep
the original image and its RGB pixels untouched, retain the internal brown inset,
and do not stretch the icon to correct proportions. Boundaries and the local
shadow need inspection at native resolution; if the wood-to-shadow boundary
cannot be separated reliably, report that limitation instead of claiming a clean
cutout. Any mask is authored coverage, not original alpha.

Before adoption, inspect the composite on the real button for wood seams, halo,
scale and contour differences. This plan has no new generated output, authored
mask, production attachment or engine validation yet. Root owns later asset
provenance registration.
