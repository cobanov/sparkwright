extends SwTestCase
## ADR 0019: erosion, gradient maps, distortion layers, flipbook crossfade, turbulence
## and orbit.


func _compile(layers: Array, extra: Dictionary = {}) -> Dictionary:
	var doc := {"format": 0, "id": "t", "duration": 1.0, "layers": layers}
	doc.merge(extra, true)
	return SwCompiler.compile(doc, "t.vfx")


func _fire(material: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var d := {"id": "fire", "type": "particles", "emit": {"rate": 8}, "lifetime": 0.8,
		"motion": {"speed": 0.5}, "material": material}
	d.merge(extra, true)
	return d


func _mat(r: Dictionary, path: String) -> ShaderMaterial:
	var n: Node = r.root.get_node(path)
	if n is GPUParticles3D:
		var m := (n as GPUParticles3D).draw_pass_1
		return ((m as PrimitiveMesh).material if m is PrimitiveMesh else (n as GPUParticles3D).material_override) as ShaderMaterial
	return (n as GeometryInstance3D).material_override as ShaderMaterial


func _messages(r: Dictionary) -> String:
	var s := ""
	for d in r.diagnostics:
		s += "%s %s %s\n" % [d.severity, d.pointer, d.message]
	return s


func test_flipbook_crossfades_by_default_and_can_step() -> void:
	var on := SwShaderGen.generate({"template": "flipbook", "flipbook": true, "flip_blend": true, "particles": true})
	var off := SwShaderGen.generate({"template": "flipbook", "flipbook": true, "flip_blend": false, "particles": true})
	assert_true("mix(fa, fb_b, fb.z)" in on, "blend variant mixes two frames")
	assert_false("fb_b" in off, "stepping variant fetches one frame")
	var r := _compile([_fire({"shader": "flipbook", "texture": "lib:fire_4x4", "flipbook": {"columns": 4, "rows": 4, "mode": "over_life"}})])
	assert_true("mix(fa, fb_b, fb.z)" in _mat(r, "fire").shader.code, "blend is the default")
	r.root.free()
	r = _compile([_fire({"shader": "flipbook", "texture": "lib:fire_4x4", "flipbook": {"columns": 4, "rows": 4, "mode": "over_life", "blend": false}})])
	assert_false("fb_b" in _mat(r, "fire").shader.code, "blend: false steps")
	r.root.free()


func test_erosion_follows_particle_age_and_mesh_track() -> void:
	var r := _compile([
		_fire({"shader": "unlit_alpha", "texture": "lib:smoke_puff_2x2", "erosion": {"over_life": [[0, 0], [1, 1]], "softness": 0.2}}),
		{"id": "m", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive", "erosion": {}},
			"animate": {"erosion": {"keys": [[0, 0], [1, 1]]}}},
	])
	assert_eq(r.errors, [])
	var pm := _mat(r, "fire")
	assert_true("INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w" in pm.shader.code, "particles read their age")
	assert_true(pm.get_shader_parameter("life_tex") is CurveXYZTexture, "erosion curve texture")
	assert_almost(float(pm.get_shader_parameter("erosion_softness")), 0.2)
	var mm := _mat(r, "m/mesh")
	assert_true("instance uniform float sw_erosion" in mm.shader.code, "meshes use an instance uniform")
	var anim := (r.root.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library("").get_animation("play")
	var found := false
	for i in anim.get_track_count():
		found = found or String(anim.track_get_path(i)).ends_with("instance_shader_parameters/sw_erosion")
	assert_true(found, "animate.erosion becomes a timeline track")
	r.root.free()


func test_gradient_map_params_stay_instance_uniforms() -> void:
	var params := {"tint": {"type": "color", "default": "#ff0000"}, "core": {"type": "color", "default": "#ffffff"}}
	var gm := {"stops": [[0, "#000000", 0], [0.5, "$tint"], [1, "$core"]]}
	var r := _compile([_fire({"shader": "unlit_additive", "gradient_map": gm})], {"params": params})
	assert_eq(r.errors, [])
	var p := r.root.get_node("fire") as GPUParticles3D
	var m := _mat(r, "fire")
	assert_true("instance uniform vec4 sw_ramp1" in m.shader.code, "two parameter slots")
	assert_true(m.get_shader_parameter("ramp_w_tex") is GradientTexture1D, "weights texture")
	assert_true((p.get_instance_shader_parameter("sw_ramp0") as Color).is_equal_approx(Color("#ff0000")), "default of $tint")
	# Fixed stops stay in the ramp, parameter stops are black there and weighted instead.
	var ramp := (m.get_shader_parameter("ramp_tex") as GradientTexture1D).gradient
	assert_true(ramp.get_color(1).is_equal_approx(Color(0, 0, 0, 1)), "parameter stop is black in the ramp")
	var w := (m.get_shader_parameter("ramp_w_tex") as GradientTexture1D).gradient
	assert_true(w.get_color(1).is_equal_approx(Color(1, 0, 0, 1)) and w.get_color(2).is_equal_approx(Color(0, 1, 0, 1)), "weights per slot")
	# Two spawns with different tints share one material: the shader is cached by code.
	var r2 := _compile([_fire({"shader": "unlit_additive", "gradient_map": gm})], {"params": params})
	assert_eq(_mat(r2, "fire").shader, m.shader, "same variant, same Shader")
	r.root.free()
	r2.root.free()


func test_distort_layers_and_implicit_noise() -> void:
	var r := _compile([_fire({"shader": "unlit_additive", "distort": [
		{"noise": "lib:noise_turbulence", "scale": [2, 1], "scroll": [0, 0.5], "strength": 0.08}, {"strength": 0.02}]})])
	var m := _mat(r, "fire")
	assert_true("distort1_tex" in m.shader.code, "two layers")
	assert_true((m.get_shader_parameter("distort0_scale") as Vector2).is_equal_approx(Vector2(2, 1)))
	r.root.free()
	# Erosion noise without distort layers gets one still noise layer.
	r = _compile([_fire({"shader": "unlit_additive", "erosion": {"noise": 0.5}})])
	m = _mat(r, "fire")
	assert_true("distort0_tex" in m.shader.code and not ("distort1_tex" in m.shader.code), "implicit layer")
	assert_almost(float(m.get_shader_parameter("distort0_strength")), 0.0)
	r.root.free()


func test_turbulence_maps_feature_size_and_drift() -> void:
	var r := _compile([_fire({"shader": "unlit_additive"}, {"motion": {"speed": 0.5,
		"turbulence": {"strength": {"min": 0.1, "max": 0.3}, "scale": 1.0, "speed": [0, 0.5, 0], "over_life": [[0, 0], [1, 1]]}}})])
	var pm := (r.root.get_node("fire") as GPUParticles3D).process_material as ParticleProcessMaterial
	assert_true(pm.turbulence_enabled)
	assert_almost(pm.turbulence_influence_min, 0.1)
	assert_almost(pm.turbulence_influence_max, 0.3)
	# One meter features: the shader frequency is 1 / m.
	var freq: float = SwRegistry.CORE.particles.turbulence_frequency(pm.turbulence_noise_scale)
	assert_almost(freq, 1.0, 0.01, "frequency for 1 m features")
	assert_almost(pm.turbulence_noise_speed.y, 0.5 * freq, 0.001, "drift in m/s")
	assert_true(pm.turbulence_influence_over_life is CurveTexture)
	r.root.free()


func test_orbit_turns_around_up_only() -> void:
	var r := _compile([_fire({"shader": "unlit_additive"}, {"motion": {"orbit": 180}})])
	var pm := (r.root.get_node("fire") as GPUParticles3D).process_material as ParticleProcessMaterial
	assert_almost(pm.orbit_velocity_min, 0.5, 0.0001, "turns per second")
	var axes := pm.orbit_velocity_curve as CurveXYZTexture
	assert_true(axes != null, "XYZ curve selects the axis")
	assert_almost(axes.curve_x.sample(0.5), 0.0)
	assert_almost(axes.curve_y.sample(0.5), 1.0)
	assert_almost(axes.curve_z.sample(0.5), 0.0)
	r.root.free()


func test_lint_wants_erosion_on_long_fire_smoke_and_magic_fades() -> void:
	var smoke := _fire({"shader": "unlit_alpha", "texture": "lib:smoke_puff_2x2"}, {"size": {"base": 0.6},
		"color": {"over_life": [[0, "#808080", 1], [1, "#808080", 0]]}})
	var r := _compile([smoke])
	assert_true("fades out by alpha only" in _messages(r), "smoke fading by alpha warns")
	r.root.free()
	smoke.material.erosion = {"over_life": [[0, 0], [1, 1]]}
	r = _compile([smoke])
	assert_false("fades out by alpha only" in _messages(r), "erosion silences it")
	r.root.free()
	var spark := _fire({"shader": "unlit_additive", "texture": "lib:glow_soft"}, {"size": {"base": 0.6},
		"color": {"over_life": [[0, "#ffffff", 1], [1, "#ffffff", 0]]}})
	r = _compile([spark], {"tags": ["fire"]})
	assert_false("fades out by alpha only" in _messages(r), "glows fade by alpha")
	r.root.free()
	var flash := {"id": "flash", "type": "mesh", "mesh": "lib:quad", "size": 1.0,
		"material": {"shader": "unlit_additive", "texture": "lib:muzzle_petal"}, "animate": {"alpha": {"keys": [[0, 1], [0.06, 0]]}}}
	r = _compile([flash])
	assert_false("fades out by alpha only" in _messages(r), "short flashes are exempt")
	r.root.free()


func test_lint_gradient_map_rules() -> void:
	var r := _compile([_fire({"shader": "unlit_additive", "color": "#ff0000", "gradient_map": {"stops": [[0, "#000000"], [1, "#ffffff"]]}},
		{"color": {"over_life": [[0, "#ff8000", 1], [1, "#ff8000", 0]]}})])
	var msg := _messages(r)
	assert_true("material color is ignored with gradient_map" in msg, msg)
	assert_true("colors of color.base and color.over_life are ignored" in msg, msg)
	r.root.free()


func test_refract_reads_the_screen_and_draws_first() -> void:
	var noise := SwShaderGen.generate({"template": "refract", "refract_mode": "noise"})
	var radial := SwShaderGen.generate({"template": "refract", "refract_mode": "radial", "refract_chroma": true})
	assert_true("hint_screen_texture" in noise and "blend_mix" in noise, "screen texture, alpha blend")
	assert_true("refract_noise" in noise and not ("refract_noise" in radial), "noise only in noise mode")
	assert_true("normalize(sw_dir)" in radial and "refract_chroma" in radial, "radial direction and chroma split")
	assert_true("dFdx(VERTEX)" in noise, "offset in meters through VERTEX derivatives")
	var r := _compile([{"id": "shock", "type": "mesh", "mesh": "lib:quad", "billboard": "camera",
		"material": {"shader": "refract", "texture": "lib:ring_soft", "refract": {"mode": "radial", "strength": 0.12, "chroma": 0.4}}}])
	assert_eq(r.errors, [])
	var m := _mat(r, "shock/mesh")
	assert_eq(m.render_priority, SwShaderGen.REFRACT_PRIORITY, "drawn before other transparent objects")
	assert_almost(float(m.get_shader_parameter("refract_strength")), 0.12)
	assert_almost(float(m.get_shader_parameter("refract_chroma")), 0.4)
	r.root.free()


func test_lint_treats_refract_as_lightless() -> void:
	var haze := _fire({"shader": "refract", "texture": "lib:glow_soft", "refract": {"strength": 0.0}},
		{"size": {"base": 0.8}, "color": {"over_life": [[0, "#ff0000", 1], [1, "#ff0000", 0]]}})
	var r := _compile([haze], {"tags": ["fire"]})
	var msg := _messages(r)
	assert_false("fades out by alpha only" in msg, "refract needs no erosion")
	assert_true("refract ignores the colors" in msg, msg)
	assert_true("strength 0 bends nothing" in msg, msg)
	r.root.free()
	# A refract layer next to an additive one does not count as an alpha-blended layer.
	r = _compile([_fire({"shader": "unlit_additive"}), _fire({"shader": "refract"}, {"id": "haze"})])
	assert_true("every layer is additive" in _messages(r), "refract adds no backing")
	r.root.free()
