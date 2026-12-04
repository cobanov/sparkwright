@tool
extends EditorPlugin

const VfxImportPlugin := preload("res://addons/sparkwright/import/vfx_import_plugin.gd")
const AUTOLOAD_PATH := "res://addons/sparkwright/runtime/sparkwright.gd"

var _importer: EditorImportPlugin
var _dock: Control
var _last_selected := ""


func _enter_tree() -> void:
	_importer = VfxImportPlugin.new()
	add_import_plugin(_importer)
	_dock = SwPreviewDock.new()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	EditorInterface.get_file_system_dock().selection_changed.connect(_on_selection_changed)
	add_tool_menu_item("Sparkwright: Reimport all effects", _reimport_all)
	# _enable_plugin only runs when the plugin is switched on in Project Settings;
	# a project that lists it as enabled in project.godot would get no autoload.
	# add_autoload_singleton does nothing this early (checked on 4.7.2), so write the
	# setting directly; games read it from project.godot at launch.
	if not ProjectSettings.has_setting("autoload/Sparkwright"):
		ProjectSettings.set_setting("autoload/Sparkwright", "*" + AUTOLOAD_PATH)
		ProjectSettings.save()
	# Godot does not reimport plugin-imported files when the importer's format
	# version changes (checked on 4.7.2), so do it ourselves once the scan is done.
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_scanning():
		fs.filesystem_changed.connect(_reimport_stale, CONNECT_ONE_SHOT)
	else:
		_reimport_stale.call_deferred()


func _enable_plugin() -> void:
	add_autoload_singleton("Sparkwright", AUTOLOAD_PATH)


func _disable_plugin() -> void:
	remove_autoload_singleton("Sparkwright")


func _exit_tree() -> void:
	remove_tool_menu_item("Sparkwright: Reimport all effects")
	var fsd := EditorInterface.get_file_system_dock()
	if fsd and fsd.selection_changed.is_connected(_on_selection_changed):
		fsd.selection_changed.disconnect(_on_selection_changed)
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
	if _importer:
		remove_import_plugin(_importer)
		_importer = null


## Previews the .vfx file selected in the FileSystem dock.
func _on_selection_changed() -> void:
	for p in EditorInterface.get_selected_paths():
		if String(p).ends_with(".vfx") and p != _last_selected:
			_last_selected = p
			_dock.open(p)
			return


## Opening a .vfx (double-click) also previews it.
func _handles(object: Object) -> bool:
	return object is PackedScene and String(object.resource_path).ends_with(".vfx")


func _edit(object: Object) -> void:
	if object is PackedScene and String(object.resource_path).ends_with(".vfx"):
		_last_selected = object.resource_path
		_dock.open(object.resource_path)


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
