@tool
extends EditorPlugin

const VfxImportPlugin := preload("res://addons/sparkwright/import/vfx_import_plugin.gd")

var _importer: EditorImportPlugin


func _enter_tree() -> void:
	_importer = VfxImportPlugin.new()
	add_import_plugin(_importer)
	add_tool_menu_item("Sparkwright: Reimport all effects", _reimport_all)
	# Godot does not reimport plugin-imported files when the importer's format
	# version changes (checked on 4.7.2), so do it ourselves once the scan is done.
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_scanning():
		fs.filesystem_changed.connect(_reimport_stale, CONNECT_ONE_SHOT)
	else:
		_reimport_stale.call_deferred()


func _enable_plugin() -> void:
	add_autoload_singleton("Sparkwright", "res://addons/sparkwright/runtime/sparkwright.gd")


func _disable_plugin() -> void:
	remove_autoload_singleton("Sparkwright")


func _exit_tree() -> void:
	remove_tool_menu_item("Sparkwright: Reimport all effects")
	if _importer:
		remove_import_plugin(_importer)
		_importer = null


func _reimport_stale() -> void:
	var stale := PackedStringArray()
	for path in _find_effects("res://"):
		var cfg := ConfigFile.new()
		if cfg.load(path + ".import") != OK:
			continue
		if int(cfg.get_value("remap", "importer_version", 0)) < VfxImportPlugin.IMPORTER_VERSION:
			stale.append(path)
	if not stale.is_empty():
		print("Sparkwright: reimporting %d effect(s) built by an older compiler" % stale.size())
		EditorInterface.get_resource_filesystem().reimport_files(stale)


func _reimport_all() -> void:
	var all := _find_effects("res://")
	if not all.is_empty():
		EditorInterface.get_resource_filesystem().reimport_files(all)


static func _find_effects(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.get_extension() == "vfx":
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		if d.begins_with("."):
			continue
		out.append_array(_find_effects(dir_path.path_join(d)))
	return out
