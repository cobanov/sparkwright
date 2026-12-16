extends SwTestCase

func bloom() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://addons/sparkwright/forms/eclipse_bloom.vfx"))


func test_form_schedule_and_geometry() -> void:
	var doc := bloom()
	doc.layers.append({"id":"sound_marker","type":"cue","name":"chime","phase":"flare"})
	var result := SwCompiler.compile(doc)
	assert_true(result.errors.is_empty(),str(result.errors))
	if result.root == null:
		return
	var root: Node = result.root
	var petals: MeshInstance3D = root.get_node("corolla")
	var sparks: MeshInstance3D = root.get_node("sparks")
	assert_eq(petals.mesh.surface_get_array_len(0),51*23*31)
	assert_eq(sparks.mesh.surface_get_array_len(0),360*4)
	for node in [petals,sparks]:
		var start: Vector4 = node.material_override.get_shader_parameter("onset")
		assert_almost(start.y,1.02)
		assert_almost(start.z,2.19)
		assert_almost(start.w,3.85)
	var anim: Animation = root.get_node("AnimationPlayer").get_animation("play")
	var events := anim.find_track(NodePath("."),Animation.TYPE_METHOD)
	assert_true(events >= 0)
	if events >= 0:
		assert_almost(anim.track_get_key_time(events,0),2.19)
	assert_false(doc.layers[2].has("start"))
	assert_eq(SwStats.analyze(doc).meshes,2)
	root.free()


func test_form_retime_and_seek() -> void:
	var doc := bloom()
	doc.phases[0].duration -= 0.2
	doc.layers[0].segments = 6
	doc.layers[0].rings = 1
	var result := SwCompiler.compile(doc)
	assert_true(result.errors.is_empty(),str(result.errors))
	if not result.root:
		return
	var root: Node = result.root
	var node: MeshInstance3D = root.get_node("corolla")
	assert_eq(node.mesh.surface_get_array_len(0),11*7*15)
	var times: Vector4 = node.material_override.get_shader_parameter("onset")
	assert_almost(times.w,3.65)
	var anim: Animation = root.get_node("AnimationPlayer").get_animation("play")
	for id in ["corolla","sparks"]:
		var index := anim.find_track(NodePath(id+":instance_shader_parameters/sw_clock"),Animation.TYPE_VALUE)
		assert_true(index >= 0)
		if index >= 0:
			for t in [4.5,1.5,0.0]:
				assert_almost(anim.value_track_interpolate(index,t),t)
	root.free()


func test_form_invalid_inputs() -> void:
	for edit in [{"rings":9},{"segments":0},{"count":5},{"shape":"unknown"}]:
		var doc := bloom()
		doc.layers[0].merge(edit,true)
		assert_false(SwCompiler.check(doc).errors.is_empty(),str(edit))
	for edit in [{"id":"bud"},{"after":"shed"},{"after":"missing"},{"offset":30}]:
		var doc := bloom()
		doc.phases[1].merge(edit,true)
		assert_false(SwCompiler.check(doc).errors.is_empty(),str(edit))
	var doc := bloom()
	doc.layers[0].motion.open = "absent"
	assert_false(SwCompiler.check(doc).errors.is_empty())
	doc = bloom()
	doc.layers.append({"id":"mark","type":"cue","name":"beat","phase":"flare","start":2})
	assert_false(SwCompiler.check(doc).errors.is_empty())


func test_form_packed_instances_have_independent_clocks() -> void:
	var result := SwCompiler.load_vfx("res://addons/sparkwright/forms/eclipse_bloom.vfx")
	assert_true(result.has("scene"),str(result.get("error","")))
	if not result.has("scene"):
		return
	var a: SwEffect = result.scene.instantiate()
	var b: SwEffect = result.scene.instantiate()
	for fx in [a,b]:
		tree.root.add_child(fx)
		fx.play()
	a.get_node("AnimationPlayer").seek(2.75,true)
	b.get_node("AnimationPlayer").seek(0.5,true)
	var player: AnimationPlayer = a.get_node("AnimationPlayer")
	var track := player.get_animation("play").find_track(NodePath("corolla:instance_shader_parameters/sw_clock"), Animation.TYPE_VALUE)
	assert_true(track >= 0)
	assert_almost(player.current_animation_position,2.75)
	assert_almost(b.get_node("AnimationPlayer").current_animation_position,0.5)
	if DisplayServer.get_name() != "headless":
		for id in ["corolla","sparks"]:
			assert_almost(a.get_node(id).get_instance_shader_parameter("sw_clock"),2.75)
			assert_almost(b.get_node(id).get_instance_shader_parameter("sw_clock"),0.5)
	a.quality = 0
	assert_eq(a.get_node("sparks").layers,0)
	assert_eq(a.get_node("corolla").layers,1)
	a.free()
	b.free()


func test_ward_geometry_and_pooled_contact() -> void:
	var result := SwCompiler.load_vfx("res://addons/sparkwright/forms/prism_ward.vfx")
	assert_true(result.has("scene"),str(result.get("error","")))
	if not result.has("scene"):
		return
	var fx: SwEffect = result.scene.instantiate()
	tree.root.add_child(fx)
	var ward: MeshInstance3D = fx.get_node("ward")
	assert_eq(ward.mesh.surface_get_array_len(0),91*7+144*4)
	assert_eq(ward.mesh.surface_get_array_index_len(0),91*18+144*6)
	var onset: Vector4 = ward.material_override.get_shader_parameter("onset")
	assert_almost(onset.z,2.5)
	assert_almost(onset.w-onset.z,0.47)
	fx.play({"hit_x":-0.6,"hit_y":0.32})
	if DisplayServer.get_name() != "headless":
		assert_almost(ward.get_instance_shader_parameter("hit_x"),-0.6)
		assert_almost(ward.get_instance_shader_parameter("hit_y"),0.32)
	fx.play()
	assert_almost(fx.get_param("hit_x"),0.26)
	if DisplayServer.get_name() != "headless":
		assert_almost(ward.get_instance_shader_parameter("hit_y"),0.14)
	fx.free()


func test_thunderfall_phase_alignment() -> void:
	var path := "res://addons/sparkwright/forms/thunderfall.vfx"
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var built := SwCompiler.compile(doc)
	assert_true(built.errors.is_empty(), str(built.errors))
	if not built.root:
		return
	var ground: MeshInstance3D = built.root.get_node("scar")
	var onset: Vector4 = ground.material_override.get_shader_parameter("onset")
	assert_almost(onset.y, 1.2)
	assert_almost(onset.z, 2.25)
	assert_almost(onset.w, 4.0)
	assert_eq(ground.mesh.surface_get_array_len(0), 4)
	assert_eq(ground.mesh.surface_get_array_index_len(0), 6)
	built.root.free()
	for key in ["hit_x", "gravity"]:
		doc.layers[0][key] = 0.0
		assert_false(SwCompiler.check(doc).errors.is_empty(), key)
		doc.layers[0].erase(key)
