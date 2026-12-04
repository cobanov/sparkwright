@tool
extends EditorImportPlugin
## Imports `.vfx` effect files (JSON) as PackedScene resources.

const IMPORTER_VERSION := 1


func _get_importer_name() -> String:
	return "sparkwright.vfx"


func _get_visible_name() -> String:
	return "Sparkwright Effect"


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["vfx"])


func _get_save_extension() -> String:
	return "scn"


func _get_resource_type() -> String:
	return "PackedScene"


func _get_preset_count() -> int:
	return 1


func _get_preset_name(_preset_index: int) -> String:
	return "Default"


func _get_import_options(_path: String, _preset_index: int) -> Array[Dictionary]:
	return []


func _get_option_visibility(_path: String, _option_name: StringName, _options: Dictionary) -> bool:
	return true


func _get_priority() -> float:
	return 1.0


func _get_import_order() -> int:
	# Scenes import after textures and meshes they may reference.
	return IMPORT_ORDER_SCENE


func _get_format_version() -> int:
	return IMPORTER_VERSION


func _can_import_threaded() -> bool:
	return false


func _import(source_file: String, save_path: String, _options: Dictionary,
		_platform_variants: Array[String], _gen_files: Array[String]) -> Error:
	var text := FileAccess.get_file_as_string(source_file)
	if text.is_empty() and FileAccess.get_open_error() != OK:
		push_error("Sparkwright: cannot read %s" % source_file)
		return FileAccess.get_open_error()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("Sparkwright: %s:%d: %s" % [source_file, json.get_error_line(), json.get_error_message()])
		return ERR_PARSE_ERROR
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Sparkwright: %s: top level must be an object" % source_file)
		return ERR_PARSE_ERROR

	# Spike: build a placeholder tree, one child per layer. M1 replaces this with the compiler.
	var root := Node3D.new()
	root.name = String(data.get("id", source_file.get_file().get_basename()))
	for layer in data.get("layers", []):
		var child := Node3D.new()
		child.name = String(layer.get("id", "layer"))
		child.set_meta("sparkwright_type", layer.get("type", ""))
		root.add_child(child)
		child.owner = root
	var scene := PackedScene.new()
	var err := scene.pack(root)
	root.free()
	if err != OK:
		return err
	return ResourceSaver.save(scene, "%s.%s" % [save_path, _get_save_extension()])
