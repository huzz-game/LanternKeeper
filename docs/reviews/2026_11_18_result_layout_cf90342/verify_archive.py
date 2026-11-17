"""Read-only archive integrity check. Does not launch Godot or require build/ files."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

base = Path(__file__).resolve().parent
index = json.loads((base / 'archive_index.json').read_text(encoding='utf-8'))
verified = 0
git_ref = sys.argv[1] if len(sys.argv) > 1 else None
git = subprocess.Popen(['git', 'cat-file', '--batch'], stdin=subprocess.PIPE,
    stdout=subprocess.PIPE) if git_ref else None
for entry in index['raw_records'] + index['committed_source']:
    path = (base / entry['archive']).resolve()
    assert path.is_relative_to(base.resolve()), path
    data = path.read_bytes()
    assert len(data) == entry['bytes'], path
    assert hashlib.sha256(data).hexdigest() == entry['sha256'], path
    if git:
        repo_path = path.relative_to(base.parents[2]).as_posix()
        prefix = '' if git_ref == 'INDEX' else git_ref
        git.stdin.write(f'{prefix}:{repo_path}\n'.encode())
        git.stdin.flush()
        header = git.stdout.readline().decode().strip().split()
        assert len(header) == 3 and header[1] == 'blob', header
        committed = git.stdout.read(int(header[2]))
        assert git.stdout.read(1) == b'\n'
        assert hashlib.sha256(committed).hexdigest() == entry['sha256'], repo_path
    verified += 1
if git:
    git.stdin.close()
    assert git.wait() == 0
assert index['baseline_pairs_total'] == sum(index['baseline_pair_counts'].values()) == 36
assert index['adjacent_separation_pairs'] == 24
assert len(json.loads((base/'raw/phase_separation.json').read_text())) == 24
for phase in ['layout_only', 'aspect_only', 'aspect_clipped']:
    assert len(json.loads((base/f'raw/{phase}_audit.json').read_text())['pairs']) == 12
    for state in ['victory', 'save_failed', 'revive']:
        report = json.loads((base/f'raw/compare_{phase}_{state}/report.json').read_text())
        assert report['passed'] is False
commit = json.loads((base/'raw/production_gate/commit_record.json').read_text())
assert commit['commit'] == index['product_commit']
review = json.loads((base/'raw/production_gate/probe_review.json').read_text())
assert review['actual_images_inspected'] and review['natural_chain'] is False
assert review['status'] == 'passed_with_existing_visual_limits'
print(json.dumps({'verified_files': verified, 'baseline_pairs':36,
    'adjacent_pairs':24, 'whole_screen_visual_gate':'FAIL',
    'product_commit':index['product_commit']}, indent=2))
