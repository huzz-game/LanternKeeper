"""Real-engine regressions for editing scene instances without flattening them."""
import json
import unittest

from tools.tests import test_dispatcher_lifecycle as lifecycle


CHILD = '''[gd_scene format=3]
[ext_resource type="Script" path="res://child.gd" id="1"]
[sub_resource type="StyleBoxFlat" id="Style"]
bg_color = Color(0.2, 0.3, 0.4, 1)
[node name="Child" type="Button"]
script = ExtResource("1")
text = "base text"
theme_override_styles/normal = SubResource("Style")
[node name="Inner" type="Label" parent="."]
text = "base inner"
[connection signal="pressed" from="." to="." method="_on_pressed"]
'''
HOST = '''[gd_scene format=3]
[ext_resource type="PackedScene" path="res://child.tscn" id="1"]
[ext_resource type="Script" path="res://host.gd" id="2"]
[node name="Host" type="Control"]
script = ExtResource("2")
[node name="Child" parent="." instance=ExtResource("1")]
[node name="Override" parent="." instance=ExtResource("1")]
text = "host override"
[connection signal="pressed" from="Child" to="." method="_on_child_pressed"]
'''


@unittest.skipUnless(lifecycle.GODOT, "Set GODOT_BIN to run scene-save regressions")
class SceneSavePreservationTests(unittest.TestCase):
    setUp = lifecycle.DispatcherLifecycleTests.setUp
    write = lifecycle.DispatcherLifecycleTests.write
    run_operation = lifecycle.DispatcherLifecycleTests.run_operation

    def prepare_child(self):
        self.write("child.gd", 'extends Button\nvar hits: int = 0\n'
                   'func _on_pressed() -> void:\n\thits += 1\n')
        self.write("host.gd", 'extends Control\nvar hits: int = 0\n'
                   'func _on_child_pressed() -> void:\n\thits += 1\n')
        self.write("child.tscn", CHILD)

    def probe(self, path, code):
        result, _ = self.run_operation("run_gdscript", {"scene_path": path, "code": code})
        return next(json.loads(line)["result"] for line in result.stdout.splitlines()
                    if line.startswith("{") and '"result_type"' in line)

    def test_existing_child_keeps_internal_signals_and_inherited_properties(self):
        self.prepare_child()
        self.write("host.tscn", HOST)
        self.run_operation("scene_batch", {"scene_path": "res://host.tscn", "actions": [
            {"type": "configure_node", "node_path": "root", "properties": {"process_priority": 2}}
        ]})
        self.run_operation("save_scene", {"scene_path": "res://host.tscn"})
        saved = (self.project / "host.tscn").read_text()
        self.assertNotIn('method="_on_pressed"', saved)
        self.assertIn('method="_on_child_pressed"', saved)
        self.assertNotIn('name="Inner"', saved)
        self.assertNotIn("StyleBoxFlat", saved)
        self.write("child.tscn", CHILD.replace("base text", "updated text")
                   .replace("base inner", "updated inner")
                   .replace("Color(0.2, 0.3, 0.4, 1)", "Color(0.7, 0.3, 0.4, 1)"))
        state = self.probe("res://host.tscn", '''var child: Button = scene.get_node("Child")
child.pressed.emit()
return {"child_hits": child.hits, "host_hits": scene.hits, "text": child.text,
    "inner": child.get_node("Inner").text, "override": scene.get_node("Override").text,
    "style_red": child.get_theme_stylebox("normal").bg_color.r}''')
        self.assertEqual(state["child_hits"], 1)
        self.assertEqual(state["host_hits"], 1)
        self.assertEqual(state["text"], "updated text")
        self.assertEqual(state["inner"], "updated inner")
        self.assertEqual(state["override"], "host override")
        self.assertAlmostEqual(state["style_red"], 0.7, places=5)

    def test_new_child_instance_does_not_copy_its_internal_connection(self):
        self.prepare_child()
        self.run_operation("scene_batch", {"scene_path": "res://host.tscn", "actions": [
            {"type": "instantiate_scene", "parent_node_path": "root",
             "instance_scene_path": "res://child.tscn", "node_name": "Child"}
        ]})
        saved = (self.project / "host.tscn").read_text()
        self.assertNotIn('[connection', saved)
        state = self.probe("res://host.tscn", '''var child: Button = scene.get_node("Child")
child.pressed.emit()
return child.hits''')
        self.assertEqual(state, 1)

    def test_saving_inherited_root_preserves_base_and_explicit_override(self):
        self.run_operation("scene_batch", {"scene_path": "res://derived.tscn", "actions": [
            {"type": "configure_node", "node_path": "root", "properties": {"process_priority": 3}}
        ]})
        result, _ = self.run_operation("inspect_scene", {"scene_path": "res://derived.tscn"})
        state = next(json.loads(line) for line in result.stdout.splitlines()
                     if line.startswith('{"base_scene_path"'))
        self.assertEqual(state["base_scene_path"], "res://base.tscn")
        self.write("base.tscn", lifecycle.BASE + 'modulate = Color(0.25, 1, 1, 1)\n')
        values = self.probe("res://derived.tscn",
                            'return [scene.modulate.r, scene.process_priority]')
        self.assertEqual(values, [0.25, 3])


if __name__ == "__main__":
    unittest.main()
