"""Package provider PNG frames into APNG without altering frame pixels."""

import json
import struct
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parent
SIGNATURE = b"\x89PNG\r\n\x1a\n"


def read_chunks(path):
    raw = path.read_bytes()
    if not raw.startswith(SIGNATURE):
        raise ValueError(f"Not a PNG: {path}")
    offset = 8
    chunks = []
    while offset < len(raw):
        size = struct.unpack(">I", raw[offset:offset + 4])[0]
        kind = raw[offset + 4:offset + 8]
        data = raw[offset + 8:offset + 8 + size]
        crc = struct.unpack(">I", raw[offset + 8 + size:offset + 12 + size])[0]
        if zlib.crc32(kind + data) & 0xFFFFFFFF != crc:
            raise ValueError(f"Invalid PNG CRC: {path}")
        chunks.append((kind, data))
        offset += size + 12
    return chunks


def chunk(kind, data):
    return (struct.pack(">I", len(data)) + kind + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))


def main():
    frames = sorted((ROOT / "frames").glob("frame_*.png"))
    if len(frames) != 17:
        raise ValueError(f"Expected 17 frames, got {len(frames)}")
    all_chunks = [read_chunks(path) for path in frames]
    headers = [next(data for kind, data in parts if kind == b"IHDR")
               for parts in all_chunks]
    if any(header != headers[0] for header in headers):
        raise ValueError("Frame PNG formats differ; normalize before packaging")
    width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", headers[0])
    if (width, height, depth, color, interlace) != (256, 256, 8, 6, 0):
        raise ValueError("Expected 256x256 noninterlaced RGBA8 frames")
    output = bytearray(SIGNATURE + chunk(b"IHDR", headers[0]))
    output += chunk(b"acTL", struct.pack(">II", len(frames), 0))
    seq = 0
    for index, parts in enumerate(all_chunks):
        output += chunk(b"fcTL", struct.pack(">IIIIIHHBB",
                        seq, width, height, 0, 0, 1, 12, 0, 0))
        seq += 1
        payload = b"".join(data for kind, data in parts if kind == b"IDAT")
        if index == 0:
            output += chunk(b"IDAT", payload)
        else:
            output += chunk(b"fdAT", struct.pack(">I", seq) + payload)
            seq += 1
    output += chunk(b"IEND", b"")
    target = ROOT / "ah_ying_idle_preview.png"
    target.write_bytes(output)
    verified = read_chunks(target)
    assert sum(kind == b"fcTL" for kind, _ in verified) == 17
    manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
    manifest.update({"downloaded_frames": len(frames), "preview_format": "APNG",
                     "preview_duration_seconds": len(frames) / 12})
    (ROOT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False,
                                                 indent=2) + "\n", encoding="utf-8")
    print(f"Verified APNG: {len(frames)} frames, {len(output)} bytes, 12 fps")


if __name__ == "__main__":
    main()
