extends SwTestCase


func test_compile_builds_one_node_per_layer() -> void:
	var r := SwCompiler.compile_text('{"format": 0, "id": "t", "layers": [{"id": "a", "type": "mesh"}, {"id": "b", "type": "light"}]}', "t.vfx")
	assert_eq(r.errors, [])
	var root: Node = r.root
	assert_eq(String(root.name), "t")
	assert_eq(root.get_child_count(), 2)
	root.free()


func test_syntax_error_reports_line() -> void:
	var r := SwCompiler.compile_text('{\n"format": 0,\n"id": }', "bad.vfx")
	assert_eq(r.root, null)
	assert_eq(r.errors.size(), 1)
	assert_true(String(r.errors[0]).begins_with("bad.vfx:3"), "error names file and line: %s" % r.errors)
