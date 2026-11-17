# Font24 geometry failure after successful cold/warm startup

The corrected independent startup helper instantiates the unchanged font24 prefab, waits120 frames, frees it, awaits existing AudioManager.shutdown(), and then quits. Both cold and warm runs passed without errors or warnings; both recorded audio_shutdown_drained=true. Old failures and caches remain preserved. Short-path startup success does not prove historical cache-error causality.

Both standalone startup manifests measured font string size120x35 and Button combined minimum/actual rect236x49. These are standalone evidence only, not full result-page captures.

The subsequent full result-page capture hit the preserved assertion at capture_photo_states.gd:121 requiring236x47. Its manifest contains captures=[]; no full-page image, input activation or export was produced. This is a new confirmed geometry failure:35 font-line height plus14 vertical padding requires49. It is separate from the previous shader-cache directory error and the first CLI-exit audio leak. The process ended with exit0 while reporting SCRIPT ERROR, so the batch correctly failed. taskkill found no running instance; do not claim forced termination succeeded.

Frozen UI and production bytes remained unchanged during this batch. Offline next candidate retains24 and reduces symmetric margins7/7 to6/6, pressed9/5 to8/4, predicting47 height while preserving native icon y7 normal/y9 pressed. It is included only as an unvalidated proposal, not a passed result.

All original logs, manifests, standalone images, profile cache bytes, helper and scene files are preserved. raw_files.json maps flattened profile entries to original paths and hashes. Local .gitattributes preserves exact bytes.
