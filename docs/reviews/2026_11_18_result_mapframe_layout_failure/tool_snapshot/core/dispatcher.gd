#!/usr/bin/env -S godot --headless --script
extends SceneTree

# We map the global classes to objects or just hardload the utilities to avoid class_name resolution issues.
var utils_script = preload("./utils.gd")

# This script acts as the main entry point (dispatcher) for the Godot skill toolset.
# It delegates each operation to a specific script under the bundled `scripts/` tree.

func _init():
    var args = OS.get_cmdline_args()
    utils_script.debug_mode = "--debug-godot" in args

    var script_index = args.find("--script")
    if script_index == -1:
        utils_script.log_error("Could not find --script argument")
        quit(1)
        return

    var operation_index = script_index + 2
    var params_index = script_index + 3

    if args.size() <= params_index:
        utils_script.log_error("Usage: godot --headless --script dispatcher.gd <operation> <json_params>")
        quit(1)
        return

    var operation = args[operation_index]
    var params_json = args[params_index]

    utils_script.log_info("Operation: " + operation)

    var json = JSON.new()
    var error = json.parse(params_json)
    if error != OK:
        utils_script.log_error("Failed to parse JSON parameters: " + params_json)
        quit(1)
        return

    var params = json.get_data()
    if not (params is Dictionary):
        utils_script.log_error("JSON parameters must be an object: " + params_json)
        quit(1)
        return

    var script_path := _script_path_for(operation)
    if script_path.is_empty():
        utils_script.log_error(_unknown_operation_message(operation))
        quit(1)
        return

    # Reject parameter keys the operation never reads. Without this a misspelled
    # or invented key is silently ignored and the op falls back to its default —
    # e.g. add_node with "parent_path" instead of "parent_node_path" parents the
    # node to the scene root, saves the file, and reports success.
    if not ("--skip-param-check" in args) and not _validate_params(script_path, operation, params):
        quit(1)
        return

    var instance = _instantiate_operation(script_path)
    if instance == null:
        quit(1)
        return
    if not instance.has_method("execute"):
        utils_script.log_error("Operation script has no execute(params) method: " + operation)
        quit(1)
        return

    # Defer so the SceneTree finishes initialization — which registers the
    # project's autoload singletons as global identifiers — before the op loads
    # scripts. Without this, ops like check_project that compile scripts
    # referencing an autoload get false "Identifier not found" failures. The
    # deferred coroutine also lets bake_csg await frames; `await` on a
    # non-coroutine execute() returns immediately, so sync ops are unaffected.
    _run.call_deferred(instance, params, operation)

func _run(instance: Object, params: Dictionary, operation: String) -> void:
    # Godot 4.7.2 can retain unrelated static/self-referencing scripts when an
    # inherited PackedScene loads its base before the overriding derived script.
    # Warm only scripts declared by the operation's scene inputs, and keep them
    # alive until execute() returns. No scene instances or user callbacks run.
    var scene_scripts: Array[Script] = []
    var seen: Dictionary = {}
    _warm_scene_inputs(params, scene_scripts, seen)
    if operation == "check_project":
        _warm_checked_scene_inputs(params, scene_scripts, seen)
    await instance.execute(params)
    scene_scripts.clear()
    # Any op that logged an error exits 1 so shell callers and CI can gate on the
    # exit code instead of parsing stderr.
    quit(1 if utils_script.had_errors else 0)

func _warm_checked_scene_inputs(params: Dictionary, held: Array[Script], seen: Dictionary) -> void:
    # Match check_project's actual scope and .gdignore boundary. Hold only scripts
    # declared by those scenes (including their resource dependencies), not the
    # global class list or unrelated files outside the requested subtree.
    var base_path: String = str(params.get("project_path", ""))
    if not base_path.begins_with("res://"):
        base_path = "res://" + base_path
    if not base_path.ends_with("/"):
        base_path += "/"
    var scanner_path: String = str(get_script().resource_path).get_base_dir().path_join(
        "../utils/uid_utils.gd")
    var scanner: Script = load(scanner_path) as Script
    var paths: Array[String] = []
    for extension: String in [".tscn", ".scn"]:
        paths.assign(paths + scanner.find_files(base_path, extension))
    var declarations: Dictionary = {}
    var resources: Dictionary = {}
    for path: String in paths:
        _collect_declared_script_paths(path, resources, declarations)
    # A separate root may consume a base before the derived scene is visited.
    # Resolve only these declarations' inheritance chains from source/metadata,
    # then compile derived scripts first. No unrelated class path is opened.
    var classes: Dictionary = {}
    for entry: Dictionary in ProjectSettings.get_global_class_list():
        classes[str(entry["class"])] = str(entry["path"])
    var depths: Dictionary = {}
    var ordered: Array = declarations.keys()
    for path: String in ordered:
        _script_inheritance_depth(path, classes, depths)
    ordered.sort_custom(func(a: String, b: String) -> bool:
        return depths[a] > depths[b] if depths[a] != depths[b] else a < b)
    for path: String in ordered:
        if int(depths[path]) > 0 and not seen.has(path):
            seen[path] = true
            var script: Resource = load(path)
            if script is Script:
                held.append(script as Script)
    for path: String in paths:
        _warm_declared_scripts(path, held, seen)

func _collect_declared_script_paths(path: String, resources: Dictionary,
        declarations: Dictionary) -> void:
    if resources.has(path) or not ResourceLoader.exists(path):
        return
    resources[path] = true
    for entry: String in ResourceLoader.get_dependencies(path):
        var dependency: String = _declared_dependency_path(entry)
        var extension: String = dependency.get_extension().to_lower()
        if extension == "gd":
            declarations[dependency] = true
        elif extension in ["tscn", "scn", "tres", "res"]:
            _collect_declared_script_paths(dependency, resources, declarations)

func _script_inheritance_depth(path: String, classes: Dictionary, depths: Dictionary) -> int:
    if depths.has(path):
        return int(depths[path])
    depths[path] = 0 # Break invalid inheritance cycles; normal validation still reports them.
    if not FileAccess.file_exists(path):
        return 0
    var declaration: RegEx = RegEx.new()
    declaration.compile("(?m)^extends[ \\t]+(?:\"([^\"]+)\"|'([^']+)'|([A-Za-z_][A-Za-z0-9_]*))")
    var found: RegExMatch = declaration.search(FileAccess.get_file_as_string(path))
    if found == null:
        return 0
    var base: String = found.get_string(1) + found.get_string(2)
    if base.is_empty():
        base = str(classes.get(found.get_string(3), ""))
    elif not base.begins_with("res://") and not base.is_absolute_path():
        base = path.get_base_dir().path_join(base).simplify_path()
    if base.is_empty():
        return 0
    depths[path] = 1 + _script_inheritance_depth(base, classes, depths)
    return int(depths[path])

func _warm_scene_inputs(params: Dictionary, held: Array[Script], seen: Dictionary) -> void:
    for key: String in ["scene_path", "instance_scene_path"]:
        var value: Variant = params.get(key, "")
        if not value is String or str(value).is_empty():
            continue
        var path: String = str(value).replace("\\", "/")
        if not path.begins_with("res://") and not path.is_absolute_path():
            path = "res://" + path
        if path.get_extension().to_lower() in ["tscn", "scn"]:
            _warm_declared_scripts(path, held, seen)
    var actions: Variant = params.get("actions", [])
    if actions is Array:
        for action: Variant in actions:
            if action is Dictionary:
                _warm_scene_inputs(action, held, seen)

func _warm_declared_scripts(path: String, held: Array[Script], seen: Dictionary) -> void:
    if seen.has(path) or not ResourceLoader.exists(path):
        return
    seen[path] = true
    var nested: Array[String] = []
    for entry: String in ResourceLoader.get_dependencies(path):
        var dependency: String = _declared_dependency_path(entry)
        if dependency.is_empty() or seen.has(dependency):
            continue
        var extension: String = dependency.get_extension().to_lower()
        if extension == "gd":
            seen[dependency] = true
            var script: Resource = load(dependency)
            if script is Script:
                held.append(script as Script)
        elif extension in ["tscn", "scn", "tres", "res"]:
            nested.append(dependency)
    # Derived scripts in this scene must load before an inherited base scene.
    for dependency: String in nested:
        _warm_declared_scripts(dependency, held, seen)

func _declared_dependency_path(entry: String) -> String:
    var parts: PackedStringArray = entry.split("::", false)
    for index: int in range(parts.size() - 1, -1, -1):
        if parts[index].begins_with("res://") or parts[index].is_absolute_path():
            return parts[index]
    if not parts.is_empty() and parts[0].begins_with("uid://"):
        var uid: int = ResourceUID.text_to_id(parts[0])
        if uid != ResourceUID.INVALID_ID and ResourceUID.has_id(uid):
            return ResourceUID.get_id_path(uid)
    return ""

func _unknown_operation_message(operation: String) -> String:
    # Never a bare "Unknown operation": say which real names are close and how to
    # list every one of them without reading the reference.
    var message := "Unknown operation: " + operation
    var table: Dictionary = utils_script.operation_table(str(get_script().resource_path))
    var suggestions: PackedStringArray = utils_script.nearest_names(operation, table.keys())
    if not suggestions.is_empty():
        message += " (did you mean " + ", ".join(suggestions) + "?)"
    message += ". Run: help '{}' to list operations"
    return message

func _validate_params(script_path: String, operation: String, params: Dictionary) -> bool:
    var allowed: Dictionary = utils_script.allowed_param_keys(script_path)
    if allowed.is_empty():
        # Sources unreadable (packaged oddly?) — never block the op over that.
        return true
    var ok := _reject_unknown_keys(params, allowed, operation, "")
    # scene_batch / resource_batch / project_batch pass each entry of "actions"
    # through the same implementation, so the same key set applies. Free-form
    # value dictionaries ("properties", "constants", ...) are deliberately never
    # descended into: their keys are user data, not operation parameters.
    if params.get("actions") is Array:
        var index := 0
        for entry in params["actions"]:
            if entry is Dictionary:
                ok = _reject_unknown_keys(entry, allowed, operation, "actions[%d]." % index) and ok
            index += 1
    if not ok:
        return false

    # Second stage. The derived set is a union over everything the operation
    # preloads, so it cannot tell that "script_properties" belongs to
    # attach_script and means nothing to configure_node — the key was accepted,
    # ignored, and the scene reported as saved. The curated catalog can: a key
    # that this operation (or this action type) does not document, but another
    # one does, is a misplaced key.
    var catalog: Dictionary = utils_script.load_catalog(str(get_script().resource_path))
    if catalog.is_empty():
        return true
    ok = _reject_misplaced_keys(params, catalog, operation, "", "")
    if params.get("actions") is Array:
        var action_index := 0
        for entry in params["actions"]:
            if entry is Dictionary:
                ok = _reject_misplaced_keys(entry, catalog, operation, str(entry.get("type", "")), "actions[%d]." % action_index) and ok
            action_index += 1
    return ok

func _reject_misplaced_keys(params: Dictionary, catalog: Dictionary, operation: String, action_type: String, prefix: String) -> bool:
    var curated: Dictionary = utils_script.curated_keys(catalog, operation, action_type)
    if curated.is_empty():
        return true
    var subject := operation if action_type.is_empty() else "%s action \"%s\"" % [operation, action_type]
    var ok := true
    for key in params.keys():
        var name := str(key)
        if curated.has(name) or name == "type":
            continue
        if not action_type.is_empty() and name in utils_script.BATCH_OWNED_KEYS:
            continue
        var owners: PackedStringArray = utils_script.documented_owners(catalog, name)
        if owners.is_empty():
            continue
        ok = false
        var message := "Misplaced parameter for %s: %s%s is not read by it (it belongs to: %s)" % [
            subject, prefix, name, ", ".join(owners.slice(0, 6))]
        var suggestions: PackedStringArray = utils_script.nearest_names(name, curated.keys())
        if not suggestions.is_empty():
            message += "; did you mean " + ", ".join(suggestions) + "?"
        message += ". %s reads: %s. Run: help '{\"op\":\"%s\"}'" % [subject, ", ".join(curated.keys()), operation]
        utils_script.log_error(message)
    return ok

func _reject_unknown_keys(params: Dictionary, allowed: Dictionary, operation: String, prefix: String) -> bool:
    var ok := true
    for key in params.keys():
        var name := str(key)
        if allowed.has(name):
            continue
        ok = false
        var message := "Unknown parameter for %s: %s%s" % [operation, prefix, name]
        var suggestions: PackedStringArray = utils_script.nearest_names(name, allowed.keys())
        if not suggestions.is_empty():
            message += " (did you mean " + ", ".join(suggestions) + "?)"
        message += ". Run: help '{\"op\":\"%s\"}' for the accepted keys and an example" % operation
        utils_script.log_error(message)
    return ok

func _instantiate_operation(script_path: String) -> Object:
    var operation_script = load(script_path)
    if not (operation_script is GDScript):
        utils_script.log_error("Could not load script for operation at path: " + script_path)
        return null
    var instance = operation_script.new()
    if instance == null:
        utils_script.log_error("Operation script failed to instantiate (parse error?): " + script_path)
        return null
    return instance

func _script_path_for(operation: String) -> String:
    # Map operations to their specific files based on the dispatcher script's location.
    var local_dir = get_script().resource_path.get_base_dir()
    match operation:
        "create_scene":
            return local_dir.path_join("../scene/create_scene.gd")
        "add_node":
            return local_dir.path_join("../scene/add_node.gd")
        "scene_batch":
            return local_dir.path_join("../scene/scene_batch.gd")
        "instantiate_scene":
            return local_dir.path_join("../scene/instantiate_scene.gd")
        "configure_node":
            return local_dir.path_join("../scene/configure_node.gd")
        "configure_control":
            return local_dir.path_join("../scene/configure_control.gd")
        "attach_script":
            return local_dir.path_join("../scene/attach_script.gd")
        "connect_signal":
            return local_dir.path_join("../scene/connect_signal.gd")
        "disconnect_signal":
            return local_dir.path_join("../scene/disconnect_signal.gd")
        "remove_node":
            return local_dir.path_join("../scene/remove_node.gd")
        "reparent_node":
            return local_dir.path_join("../scene/reparent_node.gd")
        "reorder_node":
            return local_dir.path_join("../scene/reorder_node.gd")
        "load_sprite":
            return local_dir.path_join("../scene/load_sprite.gd")
        "build_sprite_frames":
            return local_dir.path_join("../scene/build_sprite_frames.gd")
        "save_scene":
            return local_dir.path_join("../scene/save_scene.gd")
        "export_mesh_library":
            return local_dir.path_join("../mesh/export_mesh_library.gd")
        "get_uid":
            return local_dir.path_join("../utils/get_uid.gd")
        "resave_resources":
            return local_dir.path_join("../utils/resave_resources.gd")
        "check_project":
            return local_dir.path_join("../debug/check_project.gd")
        "inspect_project":
            return local_dir.path_join("../inspect/inspect_project.gd")
        "inspect_scene":
            return local_dir.path_join("../inspect/inspect_scene.gd")
        "inspect_resource":
            return local_dir.path_join("../inspect/inspect_resource.gd")
        "resource_batch":
            return local_dir.path_join("../resource/resource_batch.gd")
        "build_tileset":
            return local_dir.path_join("../resource/build_tileset.gd")
        "paint_tilemap":
            return local_dir.path_join("../scene/paint_tilemap.gd")
        "paint_gridmap":
            return local_dir.path_join("../scene/paint_gridmap.gd")
        "bake_collision":
            return local_dir.path_join("../scene/bake_collision.gd")
        "collision_from_sprite":
            return local_dir.path_join("../scene/collision_from_sprite.gd")
        "bake_csg":
            return local_dir.path_join("../scene/bake_csg.gd")
        "build_theme":
            return local_dir.path_join("../resource/build_theme.gd")
        "gltf_export":
            return local_dir.path_join("../export/gltf_export.gd")
        "build_replication_config":
            return local_dir.path_join("../resource/build_replication_config.gd")
        "build_animation":
            return local_dir.path_join("../scene/build_animation.gd")
        "build_animation_tree":
            return local_dir.path_join("../scene/build_animation_tree.gd")
        "setup_audio_buses":
            return local_dir.path_join("../audio/setup_audio_buses.gd")
        "set_import_options":
            return local_dir.path_join("../import/set_import_options.gd")
        "project_batch":
            return local_dir.path_join("../project/project_batch.gd")
        "audit_imports":
            return local_dir.path_join("../import/audit_imports.gd")
        "inspect_tilemap":
            return local_dir.path_join("../inspect/inspect_tilemap.gd")
        "inspect_image":
            return local_dir.path_join("../inspect/inspect_image.gd")
        "draw_image":
            return local_dir.path_join("../assets/draw_image.gd")
        "process_image":
            return local_dir.path_join("../assets/process_image.gd")
        "run_gdscript":
            return local_dir.path_join("../utils/run_gdscript.gd")
        "inspect_audio":
            return local_dir.path_join("../inspect/inspect_audio.gd")
        "add_export_preset":
            return local_dir.path_join("../export/add_export_preset.gd")
        "help":
            return local_dir.path_join("../core/help.gd")
        _:
            return ""
