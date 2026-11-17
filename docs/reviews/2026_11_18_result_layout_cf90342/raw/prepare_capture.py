from pathlib import Path
import json
out=Path(__file__).resolve().parent
src=Path(json.loads((out/'source.json').read_text(encoding='utf-8'))['path'])
p=src/'ui/run_end/reference_result/capture.gd'
original=(out/'capture_original.gd')
if not original.exists(): original.write_bytes(p.read_bytes())
s=original.read_text(encoding='utf-8')
s=s.replace('Vector2i(1280, 720), Vector2i(1920, 1080),\n\t\t\tVector2i(1672, 941)',
            'Vector2i(1280, 720), Vector2i(1672, 941)')
s=s.replace('var _output_directory: String = ""','var _output_directory: String = ""\nvar _export_path: String = ""\nvar _export_record: Dictionary = {}')
s=s.replace('root.add_child(page)\n', 'root.add_child(page)\n\tpage.connect("action_requested", _on_capture_action.bind(page))\n')
old='''\t\t\tcaptures.append({"file": filename, "state": state,
\t\t\t\t"viewport": [root.size.x, root.size.y], "bounds": bounds,
\t\t\t\t"progress_sha256": progress_hash, "progress_cells": cells.size()})'''
new='''\t\t\tvar evidence: Dictionary = _measure(page)
\t\t\tevidence.merge({"file": filename, "state": state,
\t\t\t\t"viewport": [root.size.x, root.size.y], "bounds": bounds,
\t\t\t\t"progress_sha256": progress_hash, "progress_cells": cells.size()})
\t\t\tif prefix == "controlled_full_":
\t\t\t\t_export_path = _output_directory.path_join("export_%s_%d.png" % [state, root.size.x])
\t\t\t\t_export_record = {}
\t\t\t\tvar photo: Button = page.call("get_action_control", "photo") as Button
\t\t\t\tphoto.grab_focus()
\t\t\t\tvar center: Vector2 = photo.get_global_rect().get_center() \\
\t\t\t\t\t* Vector2(root.size) / root.get_visible_rect().size
\t\t\t\tvar motion: InputEventMouseMotion = InputEventMouseMotion.new()
\t\t\t\tmotion.position = center
\t\t\t\tmotion.global_position = center
\t\t\t\tInput.parse_input_event(motion)
\t\t\t\tInput.flush_buffered_events()
\t\t\t\tawait process_frame
\t\t\t\tfor pressed: bool in [true, false]:
\t\t\t\t\tvar click: InputEventMouseButton = InputEventMouseButton.new()
\t\t\t\t\tclick.position = center
\t\t\t\t\tclick.global_position = center
\t\t\t\t\tclick.button_index = MOUSE_BUTTON_LEFT
\t\t\t\t\tclick.pressed = pressed
\t\t\t\t\tInput.parse_input_event(click)
\t\t\t\t\tInput.flush_buffered_events()
\t\t\t\t\tawait process_frame
\t\t\t\tevidence["photo_export"] = _export_record.duplicate(true)
\t\t\t\tif state == "save_failed":
\t\t\t\t\tpage.call("set_photo_status", "花海图保存失败，请检查磁盘权限。".repeat(6))
\t\t\t\t\tevidence["photo_feedback_fixture"] = "Injected long photo error after successful real PNG export"
\t\t\t\tvar feedback: RichTextLabel = page.get_node("%PhotoStatus") as RichTextLabel
\t\t\t\tfeedback.grab_focus()
\t\t\t\tawait process_frame
\t\t\t\tawait RenderingServer.frame_post_draw
\t\t\t\tvar feedback_file: String = "feedback_%s_%d.png" % [state, root.size.x]
\t\t\t\troot.get_texture().get_image().save_png(_output_directory.path_join(feedback_file))
\t\t\t\tevidence["feedback_file"] = feedback_file
\t\t\t\tevidence["photo_feedback"] = {"text": feedback.text,
\t\t\t\t\t"tooltip": feedback.tooltip_text, "scroll_active": feedback.scroll_active,
\t\t\t\t\t"focused": root.gui_get_focus_owner() == feedback}
\t\t\tcaptures.append(evidence)'''
assert old in s
s=s.replace(old,new)
s+='''

func _on_capture_action(action: String, page: Control) -> void:
\tif action != "photo":
\t\treturn
\tvar snapshot: Image = page.call("snapshot") as Image
\tif snapshot == null:
\t\t_export_record = {"error": "snapshot null"}
\t\treturn
\tvar result: Error = snapshot.save_png(_export_path)
\t_export_record = {"path": _export_path, "error": result,
\t\t"size": [snapshot.get_width(), snapshot.get_height()],
\t\t"method": "real mouse -> action_requested -> view.snapshot -> Image.save_png; isolated capture handler"}
\tpage.call("set_photo_status", "花海图已保存（悬停查看位置）", _export_path)


func _measure(page: Control) -> Dictionary:
\tvar geometry: Dictionary = {}
\tvar paths: Dictionary[String, String] = {
\t\t"MapFrame": "Margin/Frame/Column/Body/Left/MapFrame",
\t\t"Statistics": "Margin/Frame/Column/Body/Right/StatisticsMargin",
\t\t"NoticeLayout": "Margin/Frame/Column/Footer/Layer/NoticeLayout",
\t\t"SavedLayout": "Margin/Frame/Column/Footer/Layer/SavedLayout",
\t\t"SavedDivider": "Margin/Frame/Column/Footer/Layer/SavedDivider",
\t\t"Photo": "%Photo", "PhotoStatus": "%PhotoStatus", "Detail": "%Detail",
\t\t"FlowerMap": "%FlowerMap", "TimeValue": "%TimeValue"}
\tfor label: String in paths:
\t\tvar control: Control = page.get_node(paths[label]) as Control
\t\tvar rect: Rect2 = control.get_global_rect()
\t\tgeometry[label] = {"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
\t\t\t"visible": control.is_visible_in_tree(), "focus_mode": control.focus_mode,
\t\t\t"mouse_filter": control.mouse_filter}
\tvar slots: Array[Dictionary] = []
\tfor label: String in ["ArtOne", "ArtTwo", "ArtThree", "ArtFour",
\t\t\t"WickOne", "WickTwo", "WickThree", "WickFour"]:
\t\tvar slot: Button = page.get_node("%" + label) as Button
\t\tvar item: Dictionary = slot.call("get_item_data")
\t\tvar rect: Rect2 = slot.get_global_rect()
\t\tvar border: Control = slot.get_node("Border") as Control
\t\tvar border_rect: Rect2 = border.get_global_rect()
\t\tvar icon: TextureRect = slot.get_node("Visual/Icon") as TextureRect
\t\tvar points: Label = slot.get_node("Points") as Label
\t\tvar rank: Label = slot.get_node("Visual/WickRank") as Label
\t\tslots.append({"node": label, "id": item.get("id", ""), "rank": item.get("rank", 0),
\t\t\t"icon": icon.texture.resource_path if icon.texture != null else "",
\t\t\t"points": points.text, "points_visible": points.visible,
\t\t\t"badge": rank.text, "badge_visible": rank.visible,
\t\t\t"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
\t\t\t"border_rect": [border_rect.position.x, border_rect.position.y,
\t\t\t\tborder_rect.size.x, border_rect.size.y]})
\tvar map_view: NightFlowerMap = page.get_node("%FlowerMap") as NightFlowerMap
\tvar cells: PackedFloat32Array = map_view.field.progress
\tvar half_extent: Vector2 = Vector2.ONE * map_view.field.grid_width * map_view.field.cell_size * 0.5
\tvar minimum: Vector2 = map_view.field.position - half_extent * map_view.field.scale
\tvar maximum: Vector2 = map_view.field.position + half_extent * map_view.field.scale
\treturn {"geometry": geometry, "slots": slots,
\t\t"actual_progress_sha256": cells.to_byte_array().hex_encode().sha256_text(),
\t\t"actual_progress_cells": cells.size(),
\t\t"map_viewport": [map_view.viewport.size.x, map_view.viewport.size.y],
\t\t"world_rect_in_viewport": [minimum.x, minimum.y, maximum.x, maximum.y],
\t\t"world_fully_inside": minimum.x >= 0.0 and minimum.y >= 0.0
\t\t\tand maximum.x <= map_view.viewport.size.x and maximum.y <= map_view.viewport.size.y}
'''
p.write_text(s,encoding='utf-8')
(out/'capture_instrumented.gd').write_text(s,encoding='utf-8')
print('Capture instrumented in isolated source only; two sizes, existing runtime node structure untouched')
