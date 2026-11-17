# Short-userdata Photo diagnostic — exit cleanup failure

The assigned batch stopped during its first cold-profile startup. Warm startup and full result-page captures were not run. Production and frozen UI bytes remain unchanged; the engine window was released.

Using the unchanged font24 prefab and ANGLE/Dummy parameters, a shorter isolated APPDATA path allowed graphics initialization and scene loading. The verbose log contains the device banner and14 shader SHA records, with no prior shader_gles3.cpp:802 error. This does not prove the cause of the historical long-path failure.

After120 frames the CLI quit-after path exited with code0 but reported2 leaked ObjectDB instances and1 resource still in use. Verbose details identify AudioStreamWAV/AudioStreamPlaybackWAV and sanctuary_theme.wav. Error-free exit is a gate, so this is a failed run. The guard attempted taskkill after detecting the teardown error, but the process was already gone; the termination log records process not found. It was not a successful clean exit or a killed engine.

The frozen audio manager describes _exit_tree cleanup as best effort and provides an awaited shutdown() for normal application exit. The full result capture probe already calls it, while this direct --quit-after diagnostic did not. A new diagnostic harness may use that existing API, but was not executed in this stopped batch.

No font24 screenshot, visible glyph bounds, or full result-page geometry was measured. Prior13 passing tests and validation cannot replace those missing checks.

The exact plan, command, full verbose log, source hashes, pre/post userdata inventories, failed cleanup and all short-profile file bytes are preserved. Profile entries are flattened to avoid archival path-length issues; raw_files.json maps each to its original path and SHA256. Original long-path evidence remains in the previous archive. No historical cache was cleared.
