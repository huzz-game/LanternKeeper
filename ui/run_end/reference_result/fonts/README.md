# Result title font subset

Modified subset of Google Noto Serif SC, renamed **Lantern Result Serif**. This is
not the upstream font distribution. Copyright and SIL OFL 1.1 are retained in
`ofl.txt`. `sources.json` records source URLs/hashes, output hash, family-name
changes, all three actual title strings and each non-.notdef cmap entry.

Only the result Title uses weight 650. Body text continues using the existing
Noto Sans SC weight 550 resource. The subset includes 黎明降临灯火暂歇 and U+0020–007E;
new localized title strings require regenerating and validating this subset.

From the repository root, after placing the exact SHA-verified upstream inputs
at build/font_trial/noto_serif_sc.ttf and build/font_trial/ofl.txt:

```powershell
python -m pip install fonttools==4.68.0
python ui/run_end/reference_result/fonts/rebuild_subset.py --source-font build/font_trial/noto_serif_sc.ttf --license build/font_trial/ofl.txt --output ui/run_end/reference_result/fonts/result_title_serif.ttf
```

The script verifies both upstream hashes, preserves the source timestamp, retains
the variable weight axis, renames name-table IDs 1/4/6/16, and asserts complete cmap
coverage for victory/save_failed/revive. Two independent builds produced identical
SHA-256 6f4a7fcf083862754f91ae294f0eaea81561727cc84d9d63d747af2315df288b.
The runtime test also verifies the actual Label FontVariation resource, family,
weight, glyph coverage, and unchanged body font identity.
