# Authorized production integration receipt

Production commit: `1f1a03281ff087f80c9bcaf31edfd9d61fb86986`.
Combined gate archive: `84001ea`.

The coordinating reviewer authorized this apply after the combined gates and manual review of the four actual warning frames. The commit changes exactly 13 paths: three production GDScripts, six formal helper/test/fixture files and four genuine new GDScript UID files. Existing three production UID companions remain unchanged. No camera, zoom, UI, asset, tuning resource or natural-chain file was changed by this commit.

The 16-file integration payload (including the three unchanged UID companions) was verified against committed Git objects. The initial raw-byte comparison rejected the three production scripts because the evidence directory preserves CRLF bytes while production Git text attributes normalize them to LF. A complete comparison then established that those three committed blobs differ **only by CRLF→LF conversion**; the other 13 payload files match exactly. `receipt.json` preserves both candidate raw and production blob byte lengths and SHA256 values. No archived input, gate result or original hash was rewritten to conceal that distinction.

The tested code content is identical after this line-ending conversion. The independent combined snapshot passed the 36 selected regressions, both new scene inspections and full strict validation. This receipt does not claim the shared working tree's concurrently developed camera/UI changes were included in those gates; the coordinating task owns final integrated validation and release freezing.
