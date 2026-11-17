# Upgrade focus and reroll counter — 2026-11-18

Candidate evidence lives at build/upgrade_focus_counter_candidate. Full source was frozen from
4b4715dd62eef779a2d4a12089dd3da1168974e8 using git archive, with archive/file hashes retained.
All Godot imports, dispatcher mutations, captures and tests run in that independent project,
with per-run TEMP/TMP/APPDATA/LOCALAPPDATA. No shared production .godot is written.

## Changes

The former card Focus Label ("◆ 选择 ◆") and 1.12 whole-Frame modulation are replaced with four
small corner brackets. The shader uses local card coordinates, changes only the corner margin,
and gives those marks their own alpha because the atlas margin is transparent. It preserves
CanvasItem tint/alpha. ShaderMaterial.resource_local_to_scene=true keeps each card independent.
Four existing static focus/hover connections and all selection/reroll/skip intent semantics remain.

The 28x28 CountBadge uses the complete generated PNG unchanged, addressed through AtlasTexture
Rect2(359,357,529,539). Alpha=1 outliers outside the subject are not baked away. The real Count
Label stays at Footer/Reroll/Count with its existing model binding, centered with 14px type and
1px outline. Only that label's rectangle changes; cards, footer, dice and skip rectangles do not.

Dispatcher reserialization drops the invalid Level.text="觉醒" override. Actual runtime Level
is HBoxContainer/ReferenceUpgradeRank; Description and Recipe remain Labels at child indices3/4.
The saved scene's five pressed connections and card's four focus/hover connections remain.
rank is not newly exported, its default2 and present(value) are unchanged. The independent F6
awakening sample has not been enhanced to five filled pips; real fill() still supplies rank5.

## Accepted versus rejected evidence

- 00_baseline: first capture helper omitted AudioManager.shutdown(); images exist but exit leak
  diagnostics disqualify it. 01_baseline_clean explicitly awaits normal shutdown and is clean.
- 02_corner_candidate: rejected. Original-gold corner lift was weak on blue/purple and produced
  a broad pale patch on the awakening plate. No production use.
- 03_corner_brackets: rejected. RGB-only brackets inherited transparent atlas-margin alpha and
  were too faint. No production use.
- 04_visible_brackets: accepted for this local change. Both dimensions have22 actual input
  checks and22 recorded states including counts, focus, hover, disabled and text-hidden probes.

At1280x720 each focused card changes764 pixels, including at least220 high-contrast pixels;
at1920x1080 each changes1608 pixels, including588 high-contrast pixels. All changes are inside
the four26x26 logical corner regions; outside-corner pixel difference is0 for every card type.
This spatial proof compares candidate neutral versus candidate focus, not removal of the old
whole-frame modulation. No masks are used in the strict original-reference comparison.

Actual counts0/1/9/10/99 are retained. Text-hidden control frames measure the real glyph pixels,
including outline: all fit the28x28 badge at both sizes. The font's line-height metric is27px,
which is not the glyph's painted height; the1280 painted glyph height is16px. Two-digit99 spans
17px wide at1280,26px at1920. The0 reroll action is disabled and cannot emit a command.

Input checks use real InputEventKey and InputEventJoypadButton events: Enter/Space on each card,
D-pad and A for devices0/3, footer navigation/skip, one-submit guard, mouse hover/click, unavailable
first card, negative count and hidden view. Material independence is checked at each focus step.

## Limits of visual evidence

The22-state suite renders a standalone deterministic UI fixture on the viewport clear color.
It is not a screenshot of natural gameplay and does not establish whole-game visual acceptance.
The full original reference remains docs/gdd/images/ui_04_levelup_cards.jpg, SHA256
ef4ef20bb534c36751efc26e6157273666e94e070ff1fbcc86b3704c75dc1afd.
Original strict full-frame thresholds and letterbox are unchanged, without masking/registration.

| Size | Baseline MAE / SSIM | Candidate MAE / SSIM | Gate |
| --- | --- | --- | --- |
|1280x720|42.072407 /0.467728|41.704871 /0.467464|FAIL|
|1920x1080|42.104577 /0.509837|41.734009 /0.509660|FAIL|

MAE improves while SSIM slightly decreases; neither is a completion percentage. The standalone
background, real item data/art and existing layout differences remain visible and included.
The focal cue and counter's local checks do not override the original strict FAIL.

Isolated full-project lint/validate:0 errors0 warnings. Existing upgrade tests3/3; scene fuzz4/4.
inspect_scene reports24 serialized page nodes/5 connections and14 card nodes/4 connections;
runtime capture additionally records the expanded instances and their types/rectangles.
After the explicit performance-window release, reports/embedded/1280x720 and1920x1080 each
contain one actual-application upgrade overlay capture. The real application starts seed1117,
advances12 physics frames, then is given pending_levels=1 and invokes its normal choice method.
Its real choices are dandelion/firefly/star; no replacement card data or background is supplied.
Both runs verify paused upgrade page, original world visible, HUD hidden, first card focused,
and real keyboard right/left returning focus to the first card. Focus amounts are1/0/0 and the
real reroll count is1. Logs are clean and capture source hashes are unchanged before/after.
These are explicitly forced upgrade-trigger fixtures, not natural leveling or same-frame world
regression. They confirm host composition only; the full original-reference gate remainsFAIL.

Generated counter source SHA256:
7743bd53dc794d519624e40f0f8f8fe70d661041bc3a4a30b332a8bd771d2c49.
Full prompt/source/reference/crop details are in art/counter_medallion_manifest.json.
Central asset-license and generated-asset registry updates belong to the orchestrator.
