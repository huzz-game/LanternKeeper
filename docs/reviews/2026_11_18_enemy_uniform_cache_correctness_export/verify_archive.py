"""Verify archived evidence bytes; optional Git-index verification, never run Godot."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index", action="store_true")
    args = parser.parse_args()
    manifest = json.loads((ROOT / "archive_manifest.json").read_text(encoding="utf-8"))
    total = 0
    for record in manifest["files"]:
        path = (ROOT / record["archive"]).resolve()
        path.relative_to(ROOT)
        payload = path.read_bytes()
        assert len(payload) == record["bytes"], path
        assert hashlib.sha256(payload).hexdigest() == record["sha256"], path
        if args.index:
            relative = path.relative_to(REPO).as_posix()
            blob = subprocess.check_output(["git", "show", ":" + relative], cwd=REPO)
            assert blob == payload, f"Git index changed evidence bytes: {relative}"
        total += len(payload)
    assert len(manifest["files"]) == manifest["copied_files"]
    assert total == manifest["copied_bytes"]
    assert manifest["performance_runs"] == 0
    print(json.dumps({"ok": True, "files": len(manifest["files"]), "bytes": total,
                      "git_index_checked": args.index, "engine_launched": False}))


if __name__ == "__main__":
    main()
