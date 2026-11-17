# Reduced nested-Control reproduction fixture — NOT RUN

This offline reduction has one host and an instanced prefab containing only
Shadow and Top. No art, game code, shader, external asset or runtime-built layout
is needed. Only Shadow.visible is edited. The scene is deliberately tiny for an
independent tool repair, but it has not been imported, inspected or executed.
Do not call it a verified minimal reproduction.

In a separately released engine window, copy the frozen dispatcher core into
`tool_core/`, lint/import with a timeout, inspect both scenes, and capture
`measure.gd` output BEFORE editing. Execute scene_batch with `operation.json`,
save the resulting host source, then launch a fresh process to capture AFTER.
Expected: only Shadow.visible changes, all anchors/offsets/sizes stay identical.
If offsets are zeroed or Top height is zero, the reduction reproduces the defect.
If not, preserve that negative result and extend the fixture to the original
two-level instance nesting; do not infer a successful reproduction.

Authoritative observed failure remains in the full layout_trial_ebde35e3 archive.
No dispatcher patch is included, and no production file is touched.
