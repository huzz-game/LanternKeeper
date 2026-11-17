"""Materialize two complete pinned trees; no checkout, engine, or production edits."""
from pathlib import Path, PurePosixPath
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
BASE = "cca4deefa219392ba9c75681fb4ea1a5775775ee"
TARGET = "entities/enemies/shadows/shadow_enemy.gd"
DESTINATIONS = [ROOT / "baseline_project", ROOT / "candidate_project"]


def safe_path(root: Path, name: str) -> Path:
    relative = PurePosixPath(name)
    if relative.is_absolute() or ".." in relative.parts:
        raise ValueError(f"Unsafe git path: {name}")
    result = root.joinpath(*relative.parts)
    result.resolve().relative_to(root.resolve())
    return result


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


for destination in DESTINATIONS:
    destination.resolve().relative_to(ROOT.resolve())
    if destination.exists():
        raise SystemExit(f"Refusing to overwrite existing tree: {destination}")
tree = subprocess.check_output(["git", "ls-tree", "-r", "-z", BASE], cwd=REPO)
entries = []
for item in tree.split(b"\0"):
    if not item:
        continue
    metadata, raw_name = item.split(b"\t", 1)
    mode, kind, oid = metadata.decode().split()
    name = raw_name.decode("utf-8")
    if kind != "blob" or mode not in ("100644", "100755"):
        raise SystemExit(f"Non-regular tracked entry requires explicit handling: {name}")
    for destination in DESTINATIONS:
        safe_path(destination, name)
    entries.append((name, oid))
for destination in DESTINATIONS:
    destination.mkdir()

records = {}
process = subprocess.Popen(["git", "cat-file", "--batch"], cwd=REPO,
                           stdin=subprocess.PIPE, stdout=subprocess.PIPE)
try:
    for number, (name, oid) in enumerate(entries, 1):
        process.stdin.write((oid + "\n").encode())
        process.stdin.flush()
        returned_oid, kind, raw_size = process.stdout.readline().decode().split()
        assert returned_oid == oid and kind == "blob"
        size = int(raw_size)
        payload = process.stdout.read(size)
        assert len(payload) == size and process.stdout.read(1) == b"\n"
        assert hashlib.sha1(f"blob {size}\0".encode() + payload).hexdigest() == oid
        digest = hashlib.sha256(payload).hexdigest()
        for destination in DESTINATIONS:
            target = safe_path(destination, name)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(payload)
        records[name] = {"git_blob": oid, "sha256": digest, "bytes": size}
        if number % 1000 == 0:
            print(f"Copied {number}/{len(entries)} frozen files to both trees", flush=True)
finally:
    process.stdin.close()
    process.wait(timeout=30)
assert process.returncode == 0

directory = DESTINATIONS[1].relative_to(REPO).as_posix()
patch = ROOT / "candidate.patch"
subprocess.run(["git", "apply", "--check", "--directory=" + directory, str(patch)],
               cwd=REPO, check=True)
subprocess.run(["git", "apply", "--directory=" + directory, str(patch)], cwd=REPO, check=True)
expected_candidate = (ROOT / "candidate" / TARGET).read_bytes()
assert (DESTINATIONS[1] / TARGET).read_bytes() == expected_candidate

overlay = {}
for source in sorted((ROOT / "verification").rglob("*.gd")):
    relative = source.relative_to(ROOT / "verification").as_posix()
    if relative in records:
        raise SystemExit(f"Verification overlay would replace frozen source: {relative}")
    payload = source.read_bytes()
    for destination in DESTINATIONS:
        target = safe_path(destination, relative)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
    overlay[relative] = hashlib.sha256(payload).hexdigest()

differences = []
for name, record in records.items():
    baseline = sha256(DESTINATIONS[0] / name)
    candidate = sha256(DESTINATIONS[1] / name)
    assert baseline == record["sha256"], name
    if baseline != candidate:
        differences.append(name)
assert differences == [TARGET], differences
for name, digest in overlay.items():
    assert sha256(DESTINATIONS[0] / name) == sha256(DESTINATIONS[1] / name) == digest
expected_paths = set(records) | set(overlay)
for destination in DESTINATIONS:
    actual_paths = {p.relative_to(destination).as_posix() for p in destination.rglob("*")
                    if p.is_file()}
    assert actual_paths == expected_paths
    assert not (destination / ".godot").exists()

summary = {"base_commit": BASE, "tracked_files": len(records),
           "frozen_bytes_per_tree": sum(x["bytes"] for x in records.values()),
           "projects": [str(x) for x in DESTINATIONS],
           "runtime_differences": differences, "verification_overlay_sha256": overlay,
           "all_baseline_files_match_git": True, "all_other_candidate_files_match_baseline": True,
           "engine_executed": False, "import_cache_present": False,
           "source_sha256": [sha256(x / TARGET) for x in DESTINATIONS]}
(ROOT / "frozen_file_manifest.json").write_text(json.dumps(records, indent=2), encoding="utf-8")
(ROOT / "frozen_projects.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
print(json.dumps(summary, indent=2), flush=True)
