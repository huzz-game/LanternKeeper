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


@unittest.skipUnless(lifecycle.GODOT, "Set GODOT_BIN to run scene-save regressions")
class NestedOverridePreservationTests(unittest.TestCase):
    setUp = SceneSavePreservationTests.setUp
    write = SceneSavePreservationTests.write
    run_operation = SceneSavePreservationTests.run_operation
    probe = SceneSavePreservationTests.probe

    def prepare_nested(self, existing=True, two_levels=False):
        child = """[gd_scene format=3]
[node name="Child" type="Control"]
[node name="Visual" type="PanelContainer" parent="."]
[node name="Icon" type="TextureRect" parent="Visual"]
expand_mode = 1
"""
        self.write("child.tscn", child)
        for name, red in [("old_style", 0.3), ("new_style", 0.8)]:
            self.write(name + ".tres", '[gd_resource type="StyleBoxFlat" format=3]\n'
                       '[resource]\nbg_color = Color(%s, 0.2, 0.3, 1)\n' % red)
        self.target = "Child"
        resource = "child.tscn"
        if two_levels:
            self.write("outer.tscn", '[gd_scene format=3]\n'
                       '[ext_resource type="PackedScene" path="res://child.tscn" id="Child"]\n'
                       '[node name="Outer" type="Control"]\n'
                       '[node name="Child" parent="." instance=ExtResource("Child")]\n')
            self.target = "Child/Child"
            resource = "outer.tscn"
        host = ('[gd_scene format=3]\n'
                '[ext_resource type="PackedScene" path="res://' + resource + '" id="Child"]\n'
                '[ext_resource type="StyleBoxFlat" path="res://old_style.tres" id="Style"]\n'
                '[node name="Host" type="Control"]\n'
                '[node name="Child" parent="." instance=ExtResource("Child")]\n'
                '[node name="Untouched" parent="." instance=ExtResource("Child")]\n')
        if existing:
            host += ('[node name="Visual" parent="' + self.target + '" index="0"]\n'
                     'theme_override_styles/panel = ExtResource("Style")\n'
                     '[node name="Icon" parent="' + self.target + '/Visual" index="0"]\n'
                     'self_modulate = Color(0.2, 0.3, 0.4, 1)\n')
        self.write("host.tscn", host)

    def nested_values(self):
        return self.probe("res://host.tscn", 'return ['
                          'scene.get_node("' + self.target + '/Visual").'
                          'get_theme_stylebox("panel").resource_path, '
                          'scene.get_node("' + self.target + '/Visual/Icon").self_modulate.r]')

    def assert_nested_roundtrip(self):
        for _ in range(2):
            self.run_operation("scene_batch", {"scene_path": "res://host.tscn", "actions": [
                {"type": "configure_node", "node_path": "root",
                 "properties": {"process_priority": 2}}
            ]})
        saved = (self.project / "host.tscn").read_text()
        self.assertIn('[editable path="Child"]', saved)
        self.assertNotIn('[editable path="Untouched', saved)
        self.assertIn('instance=ExtResource(', saved)
        values = self.nested_values()
        self.assertEqual(values[0], "res://old_style.tres")
        self.assertAlmostEqual(values[1], 0.2, places=6)
        # An unmodified nested property must continue inheriting from its source.
        child = (self.project / "child.tscn").read_text()
        self.write("child.tscn", child.replace('expand_mode = 1', 'expand_mode = 2'))
        self.assertEqual(self.probe("res://host.tscn", 'return scene.get_node("' +
                                   self.target + '/Visual/Icon").expand_mode'), 2)

    def test_existing_nested_overrides_survive_repeated_unrelated_edits(self):
        self.prepare_nested()
        self.assert_nested_roundtrip()

    def test_two_instance_boundaries_keep_existing_overrides(self):
        self.prepare_nested(two_levels=True)
        self.assert_nested_roundtrip()
        self.assertIn('[editable path="Child/Child"]',
                      (self.project / "host.tscn").read_text())

    def test_new_nested_external_resource_and_property_persist(self):
        self.prepare_nested(existing=False)
        self.run_operation("scene_batch", {"scene_path": "res://host.tscn", "actions": [
            {"type": "configure_node", "node_path": "root/Child/Visual", "properties": {
                "theme_override_styles/panel": {"__resource": "res://new_style.tres"}}},
            {"type": "configure_node", "node_path": "root/Child/Visual/Icon", "properties": {
                "self_modulate": {"__type": "Color", "r": 0.6, "g": 0.3, "b": 0.4, "a": 1}}}
        ]})
        self.run_operation("save_scene", {"scene_path": "res://host.tscn"})
        values = self.nested_values()
        self.assertEqual(values[0], "res://new_style.tres")
        self.assertAlmostEqual(values[1], 0.6, places=6)
        self.assertNotIn('[editable path="Untouched',
                         (self.project / "host.tscn").read_text())

    def test_nested_control_configuration_persists_without_editing_other_instances(self):
        self.prepare_nested(existing=False)
        self.run_operation("configure_control", {"scene_path": "res://host.tscn",
            "node_path": "root/Child/Visual/Icon", "custom_minimum_size": [28, 32]})
        state = self.probe("res://host.tscn", 'return ['
                           'scene.get_node("Child/Visual/Icon").custom_minimum_size.x, '
                           'scene.get_node("Untouched/Visual/Icon").custom_minimum_size.x]')
        self.assertEqual(state, [28, 0])
        self.assertNotIn('[editable path="Untouched',
                         (self.project / "host.tscn").read_text())


if __name__ == "__main__":
    unittest.main()
