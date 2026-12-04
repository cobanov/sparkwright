extends SwTestCase

const DOC := '{"format": 0, "id": "t", "duration": 0.5, "layers": [
	{"id": "a", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive"}},
	{"id": "b", "type": "light", "energy": 2.0}]}'


func test_compile_builds_one_node_per_layer_plus_player() -> void:
	var r := SwCompiler.compile_text(DOC, "t.vfx")
	assert_eq(r.errors, [])
	var root: Node = r.root
	assert_eq(String(root.name), "t")
	assert_eq(root.get_child_count(), 3)
	assert_true(root.get_node_or_null("a") != null, "layer a")
	assert_true(root.get_node_or_null("b") is OmniLight3D, "layer b is a light")
	assert_true(root.get_node_or_null("AnimationPlayer") is AnimationPlayer, "player")
	assert_eq(root.duration, 0.5)
	root.free()


func test_compiled_scene_packs() -> void:
	var r := SwCompiler.compile_text(DOC, "t.vfx")
	var ps := PackedScene.new()
	assert_eq(ps.pack(r.root), OK)
	r.root.free()
	var inst := ps.instantiate()
	assert_eq(inst.get_child_count(), 3)
	inst.free()


func test_syntax_error_reports_line() -> void:
	var r := SwCompiler.compile_text('{\n"format": 0,\n"id": }', "bad.vfx")
	assert_eq(r.root, null)
	assert_eq(r.errors.size(), 1)
	assert_true(String(r.errors[0]).begins_with("bad.vfx:3"), "error names file and line: %s" % [r.errors])


func test_schema_error_has_pointer() -> void:
	var r := SwCompiler.compile_text('{"format": 0, "id": "t", "layers": []}', "t.vfx")
	assert_eq(r.root, null)
	assert_true(r.errors.size() >= 1, "errors")
	assert_true("duration" in str(r.errors), "names missing field: %s" % [r.errors])
