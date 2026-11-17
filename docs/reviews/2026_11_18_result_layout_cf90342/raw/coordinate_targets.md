# Layout candidate: coordinates and constraints

Status: OFFLINE PREPARATION ONLY. Frozen source `cca4dee`; no engine/import/render/test.
Coordinates below are 1280x720 logical estimates from the approved 1672x941 reference,
prior actual baseline screenshots and current scene arithmetic. They are not newly
measured engine results. Native reference comparison remains 1672x941 without alignment.

| Element | Existing baseline | Approved reference target | Planned initial geometry |
|---|---|---|---|
| Map visible frame | x50..658, y163..487 | about x61..665, y155..534 | Panel x61,y155,w604,h378; rim still old material in layout phase |
| Photo button | x236,y493,w236,h47 | about x258,y540,w231,h47 | x258,y539,w236,h47; width retains real text/font minimum |
| First art control | x686,y278,w122,h112 | visible rim about x712,y278,w106,h94 | control x705,y270,w122,h128; visible rim about x712,y278,w106,h94 |
| Arts row | expands over right column, gap18 | centers closer together | centered width506, gap6, 4 controls122x128 |
| First wick control | x686,y428,w122,h112 | visible rim about x707,y444,w108,h110 | control x701,y435,w124,h126; visible rim about x708,y444,w107,h109 |
| Wicks row | expands over right column, gap18 | centers closer together | centered width514, gap6, 4 controls124x126 |
| PhotoStatus | separate 24px row below button | no static fake status in reference | real text in right side of PhotoRow, width~165,height40; focus/scroll/tooltip retained |
| Detail | 24px row below wicks | no fake replacement | 21px real scrollable line, about y565..586 |
| Statistics | current right-column position | deferred this batch | unchanged styling/data; right-column origin intended unchanged |
| Footer visible content | Notice starts about586; Saved content separate | preserve validated existing actions | bottom anchors keep original global rectangles; verify all three states |

## Container arithmetic to verify

Body horizontal space is expected to stay1180 logical pixels. LeftPadding11 + Left604 +
ColumnGap21 + Right544 =1180. The Left stretch ratio becomes604/544; right origin stays686.
No equipment instance is reparented; inherited children and unique-name ownership stay intact.

Body needs466px instead of450. Left: MapTitle29 + Map378 + PhotoRow47 + 2*6 gap =466.
Right: Statistics120 + ArtsTitle22 + Arts128 + WicksTitle29 + Wicks126 + Detail21 + 5*4 gap =466.
PhotoStatus moves beside the actual button, not into a hidden/removed state. All15 persistent
connections must remain; the photo connection path changes through dispatcher reparenting.

Footer/Layer reserved minimum becomes84 instead of100. Its actual visual children use
bottom anchors: Notice top=-96,bottom=4; Saved top=-100,bottom=0; Divider top=-87,bottom=-83.
This lets the body consume16px while leaving the old footer screen rectangles fixed.
The photo row ends at586, adjacent to the notice band; check for shadows/touch overlap.
Do not accept shifted/clipped footer buttons or unreadable status to achieve frame height.

ArtsTitle layout slot shrinks8px, its decorative children compensate4px to retain their
screen centers. WicksTitle decoration moves about4.5px down to follow the corrected grid.
All labels stay real; five rank dots and wick badges remain supplied by the original component.

## Map aspect plan is separate

Current map render target896x480 cannot fill an inner frame594x368 at uniform scale:
KEEP_ASPECT_CENTERED would leave about50px total vertical blank space. The proposed second
dispatcher plan uses776x480 and centers existing map/scenery/context at(388,240).
The 64*32 world extent at unchanged uniform scale0.234375 remains480x480, entirely within
the viewport. All4096 source cells remain; only extra side terrain context is narrower.
No progress, seed, map renderer, texture or scenery assets are replaced. Residual aspect
error at594px display width is under1px. Actual snapshot export becomes776x480 instead of
896x480: this intentional presentation change must be recorded and the export checked.

## Released-window checks, not performed now

1. Capture unchanged frozen baseline at1280x720 and native-reference1672x941 for
   victory/save-failed/revive; keep two sizes only in the first released window.
2. Apply layout_ops via dispatcher in the independent copy; inspect nested paths and all15
   connections, ensuring reparenting only moved leaf Photo and PhotoStatus.
3. Validate the predicted bounds, real data hash, buttons, keyboard/gamepad, long export
   feedback, five dots/badges and footer rectangles. Check empty-map and cave presentation.
4. Evaluate map_aspect_ops separately with exported image dimensions and all4096 cells intact.
5. Sampled frame resources remain disconnected until corner contamination is solved;
   do not apply partial strips over the old frame and call that complete.
6. No production copy/commit without validation and the coordinator's next integration step.
