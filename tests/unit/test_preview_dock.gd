extends SwTestCase
## Editor preview dock: open, layer mute and solo, scrub, saving param defaults.

const DOC := """{
  "format": 0,
  "id": "dock_test",
  "duration": 1.0,
  "params": {"tint": {"type": "color", "default": "#ff8800"}},
  "layers": [
    {"id": "flash", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive", "color": "$tint"}},
    {"id": "glow", "type": "light", "energy": 2.0}
  ]
}
"""

var dock: SwPreviewDock
var file := ""


func before_each() -> void:
	file = OS.get_user_data_dir().path_join("dock_test_%d.vfx" % Time.get_ticks_usec())
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(DOC)
	f.close()
	dock = SwPreviewDock.new()
	tree.root.add_child(dock)
	dock.open(file)


func after_each() -> void:
	dock.free()
	DirAccess.remove_absolute(file)


func test_open_spawns_the_effect() -> void:
	assert_true(dock.fx != null, "effect spawned")
	assert_true(dock.fx.get_node_or_null("flash/mesh") is MeshInstance3D, "mesh layer")
	assert_true(dock.fx.get_node_or_null("glow") is Light3D, "light layer")
	assert_eq(dock.doc.get("id"), "dock_test")


func test_mute_and_solo_hide_layers_without_touching_visible() -> void:
	var flash := dock.fx.get_node("flash/mesh") as MeshInstance3D
	var glow := dock.fx.get_node("glow") as Light3D
	dock.set_layer_muted("flash", true)
	assert_eq(flash.layers, 0, "muted mesh is on no render layer")
	assert_ne(glow.light_cull_mask, 0, "other layer still lights")
	dock.set_layer_muted("flash", false)
	dock.set_solo("flash")
	assert_eq(flash.layers, 1, "soloed layer renders")
	assert_eq(glow.light_cull_mask, 0, "non-solo light lights nothing")
	dock.set_solo("")
	assert_ne(glow.light_cull_mask, 0, "solo cleared")


func test_seek_holds_the_frame() -> void:
	dock.set_playing(false)
	dock.seek(0.5)
	await frames(3)
	var ap := dock.fx.get_node("AnimationPlayer") as AnimationPlayer
	assert_almost(ap.current_animation_position, 0.5, 0.02, "timeline at the scrubbed time")


func test_save_param_defaults_writes_the_file() -> void:
	dock.set_param("tint", "#2266ff")
	var r := dock.save_param_defaults()
	assert_eq(r.get("ok"), true, "saved: %s" % [r])
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	assert_eq(data.params.tint.default, "#2266ff")
	assert_eq(int(data.format), 0)
	assert_false(FileAccess.get_file_as_string(file).contains("0.0,"), "ints stay ints")


func test_save_with_nothing_changed_is_refused() -> void:
	assert_eq(dock.save_param_defaults().get("ok"), false)
