"""Real-engine regressions for local ViewportTexture inheritance and overrides."""
import unittest
from tools.tests import test_dispatcher_lifecycle as lifecycle
from tools.tests import test_scene_save_preservation as preservation

MAP = '''[gd_scene format=3]
[sub_resource type="ViewportTexture" id="MapTexture"]
resource_local_to_scene = true
viewport_path = NodePath("SubViewport")
[node name="Map" type="TextureRect"]
texture = SubResource("MapTexture")
expand_mode = 1
[node name="SubViewport" type="SubViewport" parent="."]
size = Vector2i(32, 32)
[node name="HostViewport" type="SubViewport" parent="."]
size = Vector2i(48, 48)
'''
HOST = '''[gd_scene format=3]
[ext_resource type="PackedScene" path="res://map.tscn" id="Map"]
{resource}
[node name="Host" type="Control"]
[node name="Map" parent="." instance=ExtResource("Map")]
{override}
'''
OVERRIDE = '''[sub_resource type="ViewportTexture" id="HostTexture"]
resource_local_to_scene = true
viewport_path = NodePath("HostViewport")
'''


@unittest.skipUnless(lifecycle.GODOT, "Set GODOT_BIN to run viewport-save regressions")
class ViewportTexturePreservationTests(unittest.TestCase):
    setUp = preservation.SceneSavePreservationTests.setUp
    write = preservation.SceneSavePreservationTests.write
    run_operation = preservation.SceneSavePreservationTests.run_operation
    probe = preservation.SceneSavePreservationTests.probe

    def prepare(self, explicit=False):
        self.write("map.tscn", MAP)
        self.write("host.tscn", HOST.format(resource=OVERRIDE if explicit else "",
                   override='texture = SubResource("HostTexture")' if explicit else ""))

    def rename_base_viewport(self):
        self.write("map.tscn", MAP.replace('NodePath("SubViewport")',
                   'NodePath("RenamedViewport")').replace('name="SubViewport"',
                   'name="RenamedViewport"'))

    def assert_texture(self, expected):
        value = self.probe("res://host.tscn", '''var texture: ViewportTexture = scene.get_node("Map").texture
return {"path": str(texture.viewport_path),
    "valid": texture.get_local_scene().has_node(texture.viewport_path)}''')
        self.assertEqual(value, {"path": expected, "valid": True})

    def test_no_host_override_inherits_later_base_viewport_rename(self):
        self.prepare()
        for _ in range(2):
            self.run_operation("save_scene", {"scene_path": "res://host.tscn"})
        self.assertNotIn('type="ViewportTexture"', (self.project / "host.tscn").read_text())
        self.rename_base_viewport()
        self.assert_texture("RenamedViewport")

    def test_existing_explicit_host_local_texture_remains_valid(self):
        self.prepare(explicit=True)
        self.run_operation("scene_batch", {"scene_path": "res://host.tscn", "actions": [
            {"type": "configure_node", "node_path": "root", "properties": {"process_priority": 2}}]})
        self.rename_base_viewport()
        self.assert_texture("HostViewport")
        self.assertIn('type="ViewportTexture"', (self.project / "host.tscn").read_text())

    def test_new_explicit_local_texture_remains_valid(self):
        self.prepare()
        self.run_operation("configure_node", {"scene_path": "res://host.tscn",
            "node_path": "root/Map", "properties": {"texture": {
                "__resource_type": "ViewportTexture", "properties": {
                    "resource_local_to_scene": True,
                    "viewport_path": {"__type": "NodePath", "value": "HostViewport"}}}}})
        self.rename_base_viewport()
        self.assert_texture("HostViewport")

    def test_explicit_indexed_texture_edit_remains_valid(self):
        self.prepare()
        self.run_operation("configure_node", {"scene_path": "res://host.tscn",
            "node_path": "root/Map", "indexed_properties": {
                "texture:viewport_path": {"__type": "NodePath", "value": "HostViewport"}}})
        self.rename_base_viewport()
        self.assert_texture("HostViewport")

    def test_existing_explicit_override_equal_to_base_is_not_erased(self):
        self.prepare(explicit=True)
        host = (self.project / "host.tscn").read_text()
        self.write("host.tscn", host.replace('NodePath("HostViewport")', 'NodePath("SubViewport")'))
        self.run_operation("save_scene", {"scene_path": "res://host.tscn"})
        self.write("map.tscn", MAP.replace('NodePath("SubViewport")', 'NodePath("HostViewport")'))
        self.assert_texture("SubViewport")

    def test_explicit_indexed_write_equal_to_base_is_not_erased(self):
        self.prepare()
        self.run_operation("configure_node", {"scene_path": "res://host.tscn",
            "node_path": "root/Map", "indexed_properties": {
                "texture:viewport_path": {"__type": "NodePath", "value": "SubViewport"}}})
        self.write("map.tscn", MAP.replace('NodePath("SubViewport")', 'NodePath("HostViewport")'))
        self.assert_texture("SubViewport")

    def test_new_instance_inherits_later_base_change(self):
        self.prepare()
        self.write("host.tscn", '[gd_scene format=3]\n[node name="Host" type="Control"]\n')
        self.run_operation("instantiate_scene", {"scene_path": "res://host.tscn",
            "parent_node_path": "root", "instance_scene_path": "res://map.tscn", "node_name": "Map"})
        self.rename_base_viewport()
        self.assert_texture("RenamedViewport")

    def test_inherited_root_local_texture_keeps_base_binding(self):
        self.prepare()
        self.write("derived_map.tscn", '[gd_scene format=3]\n'
                   '[ext_resource type="PackedScene" path="res://map.tscn" id="Map"]\n'
                   '[node name="DerivedMap" instance=ExtResource("Map")]\n')
        self.run_operation("save_scene", {"scene_path": "res://derived_map.tscn"})
        self.rename_base_viewport()
        state = self.probe("res://derived_map.tscn", 'return ['
                           'str(scene.texture.viewport_path), '
                           'scene.texture.get_local_scene().has_node(scene.texture.viewport_path)]')
        self.assertEqual(state, ["RenamedViewport", True])


if __name__ == "__main__":
    unittest.main()
