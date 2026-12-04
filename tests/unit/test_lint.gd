extends SwTestCase
## Lint rules added from eval feedback.


func _lint(layers: String) -> Array:
	var data = JSON.parse_string('{"format": 0, "id": "t", "duration": 1.0, "layers": %s}' % layers)
	return SwLint.run(data).map(func(d): return d.message)


func test_billboard_on_plane_warns() -> void:
	var msgs := _lint('[{"id": "a", "type": "mesh", "mesh": "lib:plane", "billboard": "camera", "material": {"shader": "unlit_alpha"}}]')
	assert_true(msgs.any(func(m): return "edge-on" in m), "warning: %s" % [msgs])
	msgs = _lint('[{"id": "a", "type": "mesh", "mesh": "lib:quad", "billboard": "camera", "material": {"shader": "unlit_alpha"}}]')
	assert_false(msgs.any(func(m): return "edge-on" in m), "quad is fine")


func test_all_additive_gets_bright_background_note() -> void:
	var msgs := _lint('[{"id": "a", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive"}}]')
	assert_true(msgs.any(func(m): return "every layer is additive" in m), "note: %s" % [msgs])
	msgs = _lint('[{"id": "a", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive"}},
		{"id": "b", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_alpha"}}]')
	assert_false(msgs.any(func(m): return "every layer is additive" in m), "an alpha layer clears it")
