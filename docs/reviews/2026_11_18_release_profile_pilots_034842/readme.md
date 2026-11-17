# Original release EXE — two accepted entry pilots

Both authorized short pilots passed after the narrow probe-property fix `eb0f45c`. The earlier rejected attempt is retained separately in `../2026_11_18_release_profile_pilot_034502/`; it was not overwritten, ignored or counted as passed. No formal six-run series or ten-depth progression chain has started.

Production freeze: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Original ZIP SHA-256: `226ba45a5cf571030cbcfc37f24910eadfb22790a0cb819df4cf64d02cf84606`. Actual original EXE SHA-256: `455e0b9e4ba403210391c4ecd8d0c931492901c98f6cf9a14175ffae63a6e894`. External probe SHA-256: `dd12a47501d4cc8385e055578a8695e67d92bda595f530b98ba7b838593bc25d`.

The fix uses `ProjectSettings.has_setting` before querying values, and records skipped non-setting names (`ProjectSettings`, `script`). It changes no production file and introduces no diagnostic whitelist. A new bounded parse and scene inspection passed before the new pilots: one root Node, correct attached script, no connections or configuration warnings.

| Pilot | Warmup seconds | Sample seconds | Frames | Process seconds (30 cap) | Nonce |
|---|---:|---:|---:|---:|---|
| Normal new game | 2.000437 | 5.002618 | 917 | 22.149 | `1b418241401d4d82bab8713f7ced72a1` |
| Stress 180 fixture | 2.007210 | 5.014232 | 299 | 22.291 | `af7316222dfe49519445418243a0c39f` |

Both actual release runs report `debug_build=false`, `editor_feature=false`, Compatibility / `opengl3_angle`, Intel UHD 630 via ANGLE D3D11, Dummy audio, VSync disabled, max FPS 0 and 1280x720. Each had a new isolated user root and fresh initial profile. Start, result and normal production-shutdown markers matched its own nonce. Both stdout/stderr and engine-file logs passed error/warning checks; preserve these separate channels rather than concatenating duplicated markers.

Stress initialization and all 20 population rows retain 180 active enemies and 184 resident nodes, with the complete active index sequence 183 down through 4, first pool index 0 and first active index 183. Normal initialization has no active enemies and records first active index -1 safely. These are different disclosed workloads; stress uses the explicit fixture and is not natural gameplay evidence.

The original ZIP, extracted/copied EXE and every package member, exact single-main-scene override and original/emitted probe files passed before/after SHA checks. The full embedded PCK is protected by the EXE hash. Actual raw/effective setting snapshots are retained as observations; there is no claim of independently verified full engine defaults or each loaded resource's provenance. No per-resource hashes were requested.

Both PNGs were checked for chunk CRCs, decompressed scanline structure and 1280x720 dimensions, and visually inspected as actual gameplay/fixture screenshots. They do not constitute an approved-reference comparison; the production visual gate remains unresolved. The existing validation result's `visual_review_pending` flag is preserved verbatim; `state.json` separately records the completed entry-image review without changing reference visual approval.

These 2+5-second pilots establish entry, integrity and measurement operation only. Do not aggregate their raw frames into a benchmark or infer sustained FPS. Formal sampling remains 10+20 seconds / 60 seconds per process and requires the coordinator's next assigned window. All engine processes exited before this archive was prepared.
