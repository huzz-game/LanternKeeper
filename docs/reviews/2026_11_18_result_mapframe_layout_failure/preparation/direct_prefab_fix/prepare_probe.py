from pathlib import Path
HERE=Path(__file__).resolve().parent
original=(HERE.parent/'layout_mode_fix/capture_with_overlay_geometry.gd').read_text(encoding='utf-8')
needle='"overlay_nodes": _measure_overlay(page),'
assert original.count(needle)==1
updated=original.replace(needle,needle+'\n\t\t"map_frame_style": _measure_map_frame_style(page),')
updated+='''

func _measure_map_frame_style(page: Control) -> Dictionary:
	var frame: PanelContainer = page.get_node(
		"Margin/Frame/Column/Body/Left/MapFrame") as PanelContainer
	var style: StyleBox = frame.get_theme_stylebox("panel")
	var properties: Dictionary[String, String] = {}
	for item: Dictionary in style.get_property_list():
		var usage: int = int(item["usage"])
		if (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var property_name: String = str(item["name"])
		properties[property_name] = var_to_str(style.get(property_name))
	return {"class": style.get_class(), "stored_properties": properties}
'''
(HERE/'capture_with_style_geometry.gd').write_text(updated,encoding='utf-8')
print('Prepared geometry + full StyleBox storage probe; engine validation pending')
