"""Godot CLI regressions for inherited scene/static-script loading order.

Uses a disposable project without autoloads and an isolated user-data directory.
Run: python -m unittest tools.tests.test_dispatcher_lifecycle -v
Set GODOT_BIN to the Godot console executable. No production resources are edited.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
DISPATCHER = ROOT / ".agents/skills/godot/scripts/core/dispatcher.gd"
GODOT = os.environ.get("GODOT_BIN") or shutil.which("godot")

PROJECT = 'config_version=5\n[application]\nconfig/name="DispatcherLifecycle"\n'
BASE = '[gd_scene format=3]\n[ext_resource type="Script" path="res://base.gd" id="1"]\n[node name="Base" type="Control"]\nscript = ExtResource("1")\n'
DERIVED = '[gd_scene format=3]\n[ext_resource type="PackedScene" path="res://base.tscn" id="1"]\n[ext_resource type="Script" path="res://derived.gd" id="2"]\n[node name="Derived" instance=ExtResource("1")]\nscript = ExtResource("2")\n'
SCRIPT = 'extends "res://base.gd"\nstatic var slots: Array[int] = []\nfunc take():\n\treturn slots.pop_back()\nfunc give(value):\n\tslots.append(value)\n'
EMPTY = '[gd_scene format=3]\n[node name="Host" type="Control"]\n'


@unittest.skipUnless(GODOT, "Set GODOT_BIN to run Godot lifecycle regressions")
class DispatcherLifecycleTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dispatcher_lifecycle_")
        self.addCleanup(self.temp.cleanup)
        self.project = Path(self.temp.name) / "project"
        self.project.mkdir()
        self.env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
                    "TEMP", "TMP", "TMPDIR"):
            destination = Path(self.temp.name) / key.lower()
            destination.mkdir()
            self.env[key] = str(destination)
        for name, source in {
            "project.godot": PROJECT,
            "base.gd": "extends Control\n",
            "derived.gd": SCRIPT,
            "base.tscn": BASE,
            "derived.tscn": DERIVED,
            "host.tscn": EMPTY,
        }.items():
            self.write(name, source)

    def write(self, name, source):
        (self.project / name).parent.mkdir(parents=True, exist_ok=True)
        (self.project / name).write_text(source, encoding="utf-8", newline="\n")

    def run_operation(self, operation, params, expect_success=True):
        result = subprocess.run(
            [GODOT, "--headless", "--verbose", "--path", str(self.project),
             "--script", str(DISPATCHER), operation, json.dumps(params)],
            cwd=self.project, env=self.env, capture_output=True,
            text=True, encoding="utf-8", timeout=25,
        )
        log = result.stdout + result.stderr
        if expect_success:
            self.assertEqual(result.returncode, 0, log)
            self.assertIsNone(re.search(r"(?m)^(?:SCRIPT ERROR:|ERROR:|WARNING:|\[ERROR\])", log), log)
            self.assertNotIn("Leaked instance:", log)
        return result, log

    def test_inherited_static_scene_inspects_with_or_without_properties(self):
        for properties in (False, True):
            with self.subTest(include_properties=properties):
                result, _ = self.run_operation("inspect_scene", {
                    "scene_path": "res://derived.tscn",
                    "include_properties": properties,
                    "config_warnings": True,
                })
                payload = next(json.loads(line) for line in result.stdout.splitlines()
                               if line.startswith('{"base_scene_path"'))
                self.assertEqual(payload["base_scene_path"], "res://base.tscn")
                self.assertEqual(payload["node_count"], 1)
                self.assertEqual("properties" in payload["nodes"][0], properties)

    def test_plain_scene_with_static_script_remains_clean(self):
        self.write("flat.tscn", BASE.replace("base.gd", "derived.gd"))
        self.run_operation("inspect_scene", {"scene_path": "res://flat.tscn"})

    def test_scene_batch_warms_instanced_scene_inputs(self):
        self.run_operation("scene_batch", {
            "scene_path": "res://host.tscn",
            "actions": [{"type": "instantiate_scene", "parent_node_path": ".",
                         "instance_scene_path": "res://derived.tscn", "node_name": "Child"}],
        })
        self.assertIn('name="Child"', (self.project / "host.tscn").read_text())
        self.run_operation("inspect_scene", {"scene_path": "res://host.tscn"})

    def test_missing_scene_is_still_an_error(self):
        result, log = self.run_operation("inspect_scene", {
            "scene_path": "res://missing.tscn"}, expect_success=False)
        self.assertNotEqual(result.returncode, 0, log)
        self.assertIn("Failed to load PackedScene", log)

    def test_unrelated_scripts_are_not_scanned_or_executed(self):
        self.write("unrelated.gd", "THIS IS INTENTIONALLY NOT VALID GDSCRIPT")
        self.run_operation("inspect_scene", {"scene_path": "res://derived.tscn"})

    def test_check_project_holds_inherited_scene_scripts(self):
        self.run_operation("check_project", {})

    def test_check_project_orders_shared_bases_across_separate_roots(self):
        self.write("aaa_consumer.tscn", '[gd_scene format=3]\n'
                   '[ext_resource type="PackedScene" path="res://base.tscn" id="1"]\n'
                   '[node name="Consumer" type="Control"]\n'
                   '[node name="Base" parent="." instance=ExtResource("1")]\n')
        self.run_operation("check_project", {})

    def test_check_project_respects_subtree_and_gdignore(self):
        self.write("unrelated.gd", "THIS IS INTENTIONALLY NOT VALID GDSCRIPT")
        self.write("outside.tscn", BASE.replace("base.gd", "unrelated.gd"))
        self.write("scope/derived.tscn", DERIVED)
        self.write("scope/ignored/.gdignore", "")
        self.write("scope/ignored/broken.tscn", BASE.replace("base.gd", "unrelated.gd"))
        self.run_operation("check_project", {"project_path": "res://scope"})

    def test_check_project_invalid_declared_script_is_still_an_error(self):
        self.write("broken.gd", "THIS IS INTENTIONALLY NOT VALID GDSCRIPT")
        self.write("broken.tscn", BASE.replace("base.gd", "broken.gd"))
        result, log = self.run_operation("check_project", {}, expect_success=False)
        self.assertNotEqual(result.returncode, 0, log)
        self.assertIn("broken.gd", log)


if __name__ == "__main__":
    unittest.main()
