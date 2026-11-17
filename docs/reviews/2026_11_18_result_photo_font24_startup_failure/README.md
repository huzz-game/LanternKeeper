# Photo font24 startup failure — stopped, no retry

Source commit46a4e64642e1b7df4954ba10890f19982c510eca. This isolated run was authorized for position22 normal at two sizes and font24 four states at two sizes. Production unchanged. Engine window released immediately on failure.

Position22 produced1280x720 and1672x941 engine captures. Offline verification found unchanged geometry/data and0 changed pixels outside Photo. At1672 the bright icon bounds are[378,717,419,750), text[442,723,583,750); reference[378,717,420,751) and[443,719,596,748). Horizontal placement is improved; glyph width and vertical placement remain different. Normal-only captures did not test new-candidate activation or export.

Font24 passed scoped strict validation, inspect, and13 result tests. Its graphical invocation failed before producing any capture. The full stdout log reports repeated `Condition "err != OK" is true` at `drivers/gles3/shader_gles3.cpp:802`. This is NOT a script assertion or demonstrated button-minimum-size failure. A speculative initial report to root was promptly withdrawn; no font24 layout conclusion is available.

The exact engine source at that line checks failure to create the64-character shader hash directory. The isolated cache root is177 characters long. All14 shader hash directories exist using extended Windows paths; their lengths are257–269 characters. Ordinary absolute-path stat fails with WinError3 on the269-character directory, while extended-path stat succeeds. An earlier interpretation that long directories were missing was withdrawn. This supports investigating Windows path length, but does not prove why22 succeeded and24 failed. No pre22 cache inventory exists, and headless inspect/validation/tests ran between graphics invocations. Do not attribute this to font size or to a proven cold/warm defect.

offline_startup_audit.json preserves cache paths, lengths, timestamps, byte hashes, exact22→24 scene diff and a minimal bounded short-profile startup plan. No new engine process was started for that audit. All existing isolated logs and both Godot/EGL cache files are copied verbatim (cache entries flattened with original paths in raw_files.json to avoid archive path-length loss), as are source/import diagnostics and successful22 images.

Official source references:
- https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/drivers/gles3/shader_gles3.cpp (raw lines800–802)
- https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/drivers/gles3/rasterizer_gles3.cpp (raw lines337–365)

The source copies retain their embedded MIT license. raw_files.json records all copied evidence hashes; local .gitattributes disables text normalization. This archive is failure evidence, not visual or production acceptance.
