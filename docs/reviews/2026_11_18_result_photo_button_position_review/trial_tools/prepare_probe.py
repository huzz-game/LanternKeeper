from pathlib import Path
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[2]
source=(ROOT/'build/result_landscape/map_frame_preparation/production_gate_11bdd400/source/ui/run_end/reference_result/map_frame/capture_integration.gd').read_text(encoding='utf-8')
source=source.replace('var _export_record: Dictionary = {}','var _export_record: Dictionary = {}\nvar _intent_count: int = 0')
start=source.index('func _capture_states(');end=source.index('\n\nfunc _on_capture_action(',start)
replacement='''func _capture_states(page: Control, data: Dictionary, _prefix: String) -> Array[Dictionary]:
	var captures: Array[Dictionary] = []
	var photo: Button = page.call("get_action_control", "photo") as Button
	data["victory"] = true
	data["saved"] = true
	data["can_revive"] = false
	data["can_discard_unsaved"] = false
	data["save_error"] = ""
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1672, 941)]:
		root.size = viewport_size
		_export_path = _output_directory.path_join("export_photo_%d.png" % viewport_size.x)
		for state: String in ["normal", "focus", "pressed", "disabled"]:
			page.call("fill", data)
			root.gui_release_focus()
			_mouse_motion(Vector2.ZERO)
			await _settle()
			assert(photo.get_global_rect().size == Vector2(236.0, 47.0))
			var center: Vector2 = photo.get_global_rect().get_center() \\
				* Vector2(root.size) / root.get_visible_rect().size
			if state == "focus":
				var previous: Control = photo.find_prev_valid_focus()
				assert(previous != null and previous != photo)
				previous.grab_focus()
				await _key_pair(KEY_TAB)
				assert(root.gui_get_focus_owner() == photo)
			elif state == "pressed":
				_mouse_motion(center)
				await _settle()
				_mouse_button(center, true)
				await _settle()
				assert(photo.is_pressed())
			elif state == "disabled":
				photo.disabled = true
				await _settle()
				assert(photo.get_draw_mode() == BaseButton.DRAW_DISABLED)
			else:
				assert(photo.get_draw_mode() == BaseButton.DRAW_NORMAL)
			await RenderingServer.frame_post_draw
			var filename: String = "photo_%s_%d.png" % [state, viewport_size.x]
			root.get_texture().get_image().save_png(_output_directory.path_join(filename))
			var evidence: Dictionary = _measure(page)
			evidence.merge({"file": filename, "state": state,
				"viewport": [root.size.x, root.size.y],
				"button_text": photo.text, "button_disabled": photo.disabled,
				"button_focused": root.gui_get_focus_owner() == photo,
				"draw_mode": photo.get_draw_mode(),
				"icon_path": photo.icon.resource_path if photo.icon != null else "",
				"icon_size": [photo.icon.get_width(), photo.icon.get_height()] \\
					if photo.icon != null else [0, 0],
				"icon_max_width": photo.get_theme_constant("icon_max_width"),
				"expand_icon": photo.expand_icon})
			var before: int = _intent_count
			if state == "pressed":
				_mouse_button(center, false)
				await _settle()
				assert(_intent_count == before + 1)
				evidence["mouse_activation_passed"] = true
			elif state == "disabled":
				_mouse_motion(center)
				_mouse_button(center, true)
				await _settle()
				_mouse_button(center, false)
				await _settle()
				assert(_intent_count == before)
				evidence["disabled_did_not_activate"] = true
			elif state == "focus":
				await _key_pair(KEY_ENTER)
				assert(_intent_count == before + 1)
				await _joy_pair()
				assert(_intent_count == before + 2)
				evidence["keyboard_gamepad_activation_passed"] = true
				evidence["tab_focus_reached_button"] = true
			captures.append(evidence)
		photo.disabled = false
	return captures


func _settle() -> void:
	for frame: int in range(3):
		await process_frame


func _mouse_motion(position: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _mouse_button(position: Vector2, pressed: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.position = position
	click.global_position = position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	Input.parse_input_event(click)
	Input.flush_buffered_events()


func _key_pair(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = keycode
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await _settle()


func _joy_pair() -> void:
	for pressed: bool in [true, false]:
		var joy: InputEventJoypadButton = InputEventJoypadButton.new()
		joy.button_index = JOY_BUTTON_A
		joy.pressed = pressed
		Input.parse_input_event(joy)
		Input.flush_buffered_events()
		await _settle()
'''
source=source[:start]+replacement+source[end:]
source=source.replace('if action != "photo":\n\t\treturn\n\tvar snapshot:',
    'if action != "photo":\n\t\treturn\n\t_intent_count += 1\n\tvar snapshot:')
assert source.count('_intent_count += 1')==1
(HERE/'capture_photo_states.gd').write_text(source,encoding='utf-8')
print('Prepared photo state/input probe; no engine executed')
