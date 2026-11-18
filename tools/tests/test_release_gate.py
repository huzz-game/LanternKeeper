"""Offline release-gate checks. No Godot, export service or real save directory is used."""
from __future__ import annotations

import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch
import zipfile


SPEC = importlib.util.spec_from_file_location("release_gate", Path(__file__).parents[1] / "release_gate.py")
gate = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(gate)


class ReleaseGateTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="lantern_gate_unit_")
        self.root = Path(self.temporary.name)
        self.source = self.root / "live"
        self.source.mkdir()
        self.write("project.godot", '[application]\nconfig/version="0.6.0-rc.1"\n')

    def tearDown(self):
        self.temporary.cleanup()

    def write(self, name, data="example"):
        path = self.source / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data, encoding="utf-8")
        return path

    def test_font_notices_are_readable_outside_the_pck_and_byte_identical(self):
        self.write("assets/fonts/noto_sans_sc/noto_sans_sc.ttf")
        sans = self.write("assets/fonts/noto_sans_sc/ofl.txt", "Original Sans OFL\n")
        prefix = "ui/run_end/reference_result/fonts/"
        self.write(prefix + "result_title_serif.ttf")
        serif = self.write(prefix + "ofl.txt", "Original Serif OFL\n")
        self.write(prefix + "sources.json", '{"modified_family":"Lantern Result Serif"}\n')
        self.write(prefix + "README.md", "Modified subset attribution\n")
        binary = self.root / "binary"
        copied = gate.copy_font_licenses(self.source, binary)
        self.assertEqual(len(copied), 4)
        self.assertEqual((binary / "licenses/noto_sans_sc_ofl.txt").read_bytes(), sans.read_bytes())
        self.assertEqual((binary / "licenses/lantern_result_serif_ofl.txt").read_bytes(),
                         serif.read_bytes())
        for name, digest in copied.items():
            self.assertEqual(gate.fingerprint(binary / "licenses" / name), digest)

    def test_a_present_font_without_its_license_blocks_packaging(self):
        self.write("ui/run_end/reference_result/fonts/result_title_serif.ttf")
        with self.assertRaisesRegex(RuntimeError, "Missing font notice"):
            gate.copy_font_licenses(self.source, self.root / "binary")

    def test_source_filter_retains_runtime_files_and_rejects_secrets(self):
        keep = ["hero.png", "start.gd", "start.gd.uid", "start.tscn", "balance.tres",
                "icon.svg.import", "assets/sound.wav", "addons/plugin/native.dll",
                "docs/licenses/font.txt", "tools/release_gate.py",
                ".agents/skills/godot/scripts/export/export_project.py"]
        deny = [".pixellab", "assets/.PiXeLlAb", "tools/.ENV.production",
                "tools/credentials.json", "tools/api_key.json", "assets/secret.pem",
                "assets/Secret.KEY", "assets/export_credentials.cfg", "assets/_source/raw.png",
                "docs/reviews/private.json", "assets/BUILD/old.png", "build/old.exe",
                "assets/export/raw.png", "tools/export/generated.txt",
                ".godot/imported/a.png", "tools/__pycache__/a.pyc", "tools/id_rsa"]
        for name in keep + deny:
            self.write(name)
        actual = {path.relative_to(self.source).as_posix() for path in gate.source_files(self.source)}
        self.assertTrue(set(keep).issubset(actual))
        self.assertFalse(set(deny) & actual)

    def test_snapshot_is_independent_of_later_live_edits(self):
        path = self.write("game/main.gd", "old content")
        snapshot = self.root / "snapshot"
        manifest = gate.make_snapshot(self.source, snapshot)
        path.write_text("new content", encoding="utf-8")
        self.assertEqual((snapshot / "game/main.gd").read_text(), "old content")
        self.assertEqual(gate.tree_manifest(snapshot), manifest)

    def test_snapshot_rejects_concurrent_edit_of_already_copied_file(self):
        first = self.write("autoloads/a.gd", "initial")
        second = self.write("autoloads/b.gd", "trigger")
        read_bytes = Path.read_bytes

        def mutate(path):
            data = read_bytes(path)
            if path == second.resolve():
                first.write_text("changed", encoding="utf-8")
            return data

        with patch.object(Path, "read_bytes", mutate):
            with self.assertRaisesRegex(RuntimeError, "Source changed"):
                gate.make_snapshot(self.source, self.root / "snapshot")

    def test_snapshot_rejects_new_file_while_copying(self):
        trigger = self.write("autoloads/a.gd")
        read_bytes = Path.read_bytes

        def mutate(path):
            data = read_bytes(path)
            if path == trigger.resolve():
                self.write("autoloads/late.gd")
            return data

        with patch.object(Path, "read_bytes", mutate):
            with self.assertRaisesRegex(RuntimeError, "Source changed"):
                gate.make_snapshot(self.source, self.root / "snapshot")

    def test_snapshot_refuses_destination_inside_live_tree(self):
        with self.assertRaises(ValueError):
            gate.make_snapshot(self.source, self.source / "build/snapshot")

    def test_generated_import_metadata_is_recorded_and_packaged(self):
        self.write("game/main.gd", "extends Node\n")
        self.write("hero.png.import", "old metadata")
        snapshot = self.root / "snapshot"
        before = gate.make_snapshot(self.source, snapshot)
        (snapshot / "game/main.gd.uid").write_bytes(b"uid://example\n")
        (snapshot / "hero.png.import").write_text("new metadata")
        final = gate.tree_manifest(snapshot)
        changes = gate.import_changes(before, final)
        self.assertEqual(changes["added"], ["game/main.gd.uid"])
        self.assertEqual(changes["changed"], ["hero.png.import"])
        package = self.root / "package"
        gate.materialize_source(snapshot, package, final)
        archive = self.root / "source.zip"
        self.assertEqual(gate.archive_tree(package, archive, final), final)
        with zipfile.ZipFile(archive) as bundle:
            self.assertEqual(bundle.read("LanternKeeper/game/main.gd.uid"), b"uid://example\n")
            self.assertEqual(len(bundle.namelist()), len(final))

    def test_game_code_mutation_cannot_be_called_an_import_change(self):
        old = {"game/main.gd": {"bytes": 1, "sha256": "old"}}
        new = {"game/main.gd": {"bytes": 1, "sha256": "new"}}
        with self.assertRaisesRegex(RuntimeError, "Frozen source mutated"):
            gate.import_changes(old, new)
        with self.assertRaises(RuntimeError):
            gate.import_changes(old, {})
        with self.assertRaises(RuntimeError):
            gate.import_changes(old, dict(old, unexpected="new file"))

    def test_materialize_rejects_wrong_manifest(self):
        manifest = gate.tree_manifest(self.source)
        (self.source / "project.godot").write_text("changed")
        with self.assertRaisesRegex(RuntimeError, "differs"):
            gate.materialize_source(self.source, self.root / "package", manifest)

    def test_archive_mismatch_does_not_replace_previous_artifact(self):
        archive = self.root / "source.zip"
        archive.write_bytes(b"previous valid artifact")
        with self.assertRaisesRegex(RuntimeError, "does not match"):
            gate.archive_tree(self.source, archive, {})
        self.assertEqual(archive.read_bytes(), b"previous valid artifact")

    def test_version_is_safe_for_artifact_filename(self):
        self.assertEqual(gate.project_version(self.source), "0.6.0-rc.1")
        for version in ['0.6.0\\..\\private', '0.6.0/../../private', '0.6.0:bad', '0.6.0 bad']:
            self.write("project.godot", f'config/version="{version}"\n')
            with self.assertRaises(ValueError):
                gate.project_version(self.source)

    def test_structured_and_raw_modes_are_distinct(self):
        self.assertTrue(gate.verify_output("Godot Engine v4.7.2\n", 0, False)["ok"])
        with self.assertRaises(ValueError):
            gate.verify_output("Godot Engine v4.7.2\n", 0, True)
        good = json.dumps({"ok": True, "counts": {"errors": 0, "warnings": 0}})
        self.assertTrue(gate.verify_output("Engine log with {braces}\n" + good, 0, True)["ok"])
        with self.assertRaises(ValueError):
            gate.verify_output(good + "\n" + good, 0, True)

    def test_zero_exit_does_not_hide_failed_tests_or_engine_diagnostics(self):
        for message in ["ERROR: broken", "SCRIPT ERROR: missing function", "WARNING: unsafe",
                        "SHADER ERROR: invalid shader", "Resource still in use: AudioStreamWAV",
                        "Leaked instance: Resource:123", "ObjectDB instances leaked at exit",
                        "Parse Error: bad", "\x1b[31mERROR: colored failure\x1b[0m"]:
            with self.assertRaises(RuntimeError):
                gate.verify_output(message, 0, False)
        for key in ["errors", "warnings", "parse_errors", "failed", "risky", "timed_out", "non_test_failures"]:
            with self.assertRaises(RuntimeError):
                gate.verify_output(json.dumps({"ok": True, "counts": {key: 1}}), 0, True)
        with self.assertRaises(RuntimeError):
            gate.verify_output('{"ok": false}', 0, True)
        with self.assertRaises(RuntimeError):
            gate.verify_output("", 1, False)
        with self.assertRaisesRegex(RuntimeError, "shutdown leak"):
            gate.verify_output(json.dumps({"ok": True, "counts": {"info": 1},
                "diagnostics": [{"severity": "info", "category": "exit_leak",
                                 "raw": "ERROR: 2 resources still in use at exit"}]}), 0, True)

    def test_subprocess_environment_isolated_without_mutating_host_environment(self):
        previous = dict(os.environ)
        env = gate.isolated_environment(self.root, Path(sys.executable))
        self.assertEqual(dict(os.environ), previous)
        for name in ["APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME",
                     "XDG_CACHE_HOME", "TEMP", "TMP", "TMPDIR"]:
            self.assertTrue(Path(env[name]).is_relative_to(self.root))
        probe = subprocess.run([sys.executable, "-c", "import tempfile; print(tempfile.gettempdir())"],
                               env=env, capture_output=True, text=True, check=True, timeout=10)
        self.assertEqual(Path(probe.stdout.strip()).resolve(), Path(env["TEMP"]).resolve())

    def test_standalone_cwd_cannot_discover_source_project(self):
        workspace = self.root / "workspace"
        workspace.mkdir()
        (workspace / "source").mkdir()
        (workspace / "source/project.godot").write_text("source")
        cwd = gate.standalone_workdir(workspace)
        self.assertNotEqual(cwd, workspace / "source")
        self.assertFalse(any(cwd.iterdir()))
        bad = self.source / "release_workspace"
        bad.mkdir()
        with self.assertRaisesRegex(RuntimeError, "discover a source project"):
            gate.standalone_workdir(bad)

    def test_packaged_close_waits_for_graphics_and_completed_main_scene_load(self):
        graphics = "Compatibility - Using Device: ANGLE Intel UHD 630\n"
        started = "Loading resource: res://game/night/lantern_keeper.tscn\n"
        complete = "Completed load for: 'res://game/night/lantern_keeper.tscn' remapped 'packed.scn'"
        for incomplete in ("", graphics, complete, graphics + started):
            self.assertFalse(gate.packaged_window_ready(incomplete))
        self.assertTrue(gate.packaged_window_ready(graphics + complete))

    def test_templates_are_copied_to_isolated_userdata_not_shared_by_link(self):
        actual_appdata = self.root / "fake_real_appdata"
        template_dir = actual_appdata / "Godot/export_templates/4.7.2.stable"
        template_dir.mkdir(parents=True)
        source = template_dir / "windows_release_x86_64.exe"
        source.write_bytes(b"official-template-fixture")
        (template_dir / "windows_debug_x86_64.exe").write_bytes(b"debug-fixture")
        env = gate.isolated_environment(self.root / "build", self.root / "engine/Godot.exe")
        with patch.dict(os.environ, {"APPDATA": str(actual_appdata)}):
            copied = gate.copy_windows_templates(
                self.root / "engine/Godot.exe", "4.7.2.stable.official.example", env)
        self.assertIn("windows_release_x86_64.exe", copied)
        base = Path(env["APPDATA"]) / "Godot" if os.name == "nt" else Path(env["XDG_DATA_HOME"]) / "godot"
        target = base / "export_templates/4.7.2.stable/windows_release_x86_64.exe"
        self.assertFalse(target.is_symlink())
        self.assertEqual(target.read_bytes(), source.read_bytes())
        target.write_bytes(b"isolated-modification")
        self.assertEqual(source.read_bytes(), b"official-template-fixture")

    def test_run_check_kills_descendants_on_timeout_and_keeps_output(self):
        self._check_descendant_cleanup(timeout=True)

    def test_run_check_kills_detached_children_after_normal_wrapper_exit(self):
        self._check_descendant_cleanup(timeout=False)

    def _check_descendant_cleanup(self, timeout):
        marker = self.root / "orphan_was_alive.txt"
        child = self.root / "child.py"
        child.write_text(
            "import time\nfrom pathlib import Path\ntime.sleep(1.5)\n"
            f"Path({str(marker)!r}).write_text('orphan')\n", encoding="utf-8")
        parent = self.root / "parent.py"
        parent.write_text(
            "import subprocess,sys,time\n"
            f"subprocess.Popen([sys.executable,{str(child)!r}],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)\n"
            "print('child started',flush=True)\n" + ("time.sleep(60)\n" if timeout else ""),
            encoding="utf-8")
        reports = self.root / "reports"
        env = gate.isolated_environment(self.root, Path(sys.executable))
        args = ("child_cleanup", [sys.executable, str(parent)], env, self.root, reports)
        if timeout:
            with self.assertRaisesRegex(RuntimeError, "timed out"):
                gate.run_check(*args, timeout=0.4, structured=False)
        else:
            self.assertTrue(gate.run_check(*args, timeout=5, structured=False)["report"]["ok"])
        self.assertIn("child started", (reports / "child_cleanup.log").read_text())
        time.sleep(1.7)
        self.assertFalse(marker.exists(), "A child process survived its release check")


if __name__ == "__main__":
    unittest.main()
