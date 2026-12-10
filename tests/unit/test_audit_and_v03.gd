extends SwTestCase
## Regression tests for audit fixes and v0.3 production features.

const RUNTIME := "res://addons/sparkwright/runtime/sparkwright.gd"

var sw: Node


func before_each() -> void:
	sw = load(RUNTIME).new()
	sw.name = "SparkwrightV03Test"
	tree.root.add_child(sw)


func after_each() -> void:
	SwEffect.clear_variant_cache()
	sw.free()


func _pack(doc: Dictionary) -> PackedScene:
	var r := SwCompiler.compile(doc, "%s.vfx" % doc.id)
	assert_eq(r.errors, [], "compile %s" % doc.id)
	var ps := PackedScene.new()
	ps.pack(r.root)
	r.root.free()
	return ps


func test_pool_reuse_resets_params_to_default() -> void:
	sw.register(&"p_reset", _pack({
		"format": 0, "id": "p_reset", "duration": 0.05,
		"params": {"tint": {"type": "color", "default": "#ff0000"}},
		"layers": [{"id": "l", "type": "light", "energy": 1.0, "color": "$tint"}],
	}))
	var fx1 = sw.spawn(&"p_reset", Transform3D.IDENTITY, {"tint": Color(0, 1, 0)})
	assert_true(fx1.get_node("l").light_color.is_equal_approx(Color(0, 1, 0)))
	fx1.stop(sw.STOP_HARD)
	await frames(2)
	var fx2 = sw.spawn(&"p_reset")
	assert_true(fx2 == fx1, "reused pooled instance")
	assert_true(fx2.get_node("l").light_color.is_equal_approx(Color(1, 0, 0)), "default color restored on reuse")


func test_edge_color_param_updates_at_runtime() -> void:
	var loaded := SwCompiler.load_vfx("res://addons/sparkwright/library/archetypes/dissolve_out.vfx")
	assert_false(loaded.has("error"), "dissolve_out loads")
	sw.register(&"dissolve_out", loaded.scene)
	var fx = sw.spawn(&"dissolve_out", Transform3D.IDENTITY, {"tint": Color(0, 1, 1)})
	var mi := fx.get_node("body/mesh") as MeshInstance3D
	var ec = mi.get_instance_shader_parameter("sw_edge_color")
	assert_true(ec is Color and ec.is_equal_approx(Color(0, 1, 1)), "sw_edge_color updated to cyan: %s" % [ec])


func test_variant_cache_is_bounded_and_clearable() -> void:
	SwEffect.clear_variant_cache()
	sw.register(&"vc", _pack({
		"format": 0, "id": "vc", "duration": 0.2,
		"params": {"tint": {"type": "color", "default": "#ffffff"}},
		"layers": [{"id": "p", "type": "particles", "emit": {"burst": 4}, "lifetime": 0.1,
			"color": {"base": "$tint"}, "material": {"shader": "unlit_additive"}}],
	}))
	var fx = sw.spawn(&"vc")
	for i in 270:
		fx.set_param(&"tint", Color(float(i) / 270.0, 0.5, 0.25))
	assert_true(SwEffect._variant_cache.size() <= SwEffect.MAX_VARIANT_CACHE, "cache stays bounded")
	SwEffect.clear_variant_cache()
	assert_eq(SwEffect._variant_cache.size(), 0)


func test_prewarm_suppresses_events_and_fills_pool_synchronously() -> void:
	sw.register(&"pw_ev", _pack({
		"format": 0, "id": "pw_ev", "duration": 0.2,
		"layers": [
			{"id": "c", "type": "cue", "name": "boom", "start": 0.0},
			{"id": "s", "type": "shake", "strength": 0.5, "start": 0.0},
		],
	}))
	var cues := [0]
	var shakes := [0]
	sw.effect_cue.connect(func(_fx, _n, _d): cues[0] += 1)
	sw.shake_requested.connect(func(_o, _s, _d, _f, _r): shakes[0] += 1)
	await sw.prewarm([&"pw_ev"], 2)
	assert_eq(cues[0], 0, "prewarm must not emit cues")
	assert_eq(shakes[0], 0, "prewarm must not emit shakes")
	assert_eq(sw.pooled_count(&"pw_ev"), 2, "pool is immediately filled after prewarm")


func test_soft_stop_on_particles_only_has_no_error() -> void:
	sw.register(&"p_only", _pack({
		"format": 0, "id": "p_only", "duration": 0.4, "loop": true,
		"layers": [{"id": "p", "type": "particles", "emit": {"rate": 10}, "lifetime": 0.1,
			"material": {"shader": "unlit_additive"}}],
	}))
	var fx = sw.spawn(&"p_only")
	await frames(2)
	fx.stop(sw.STOP_SOFT)
	await frames(2)
	assert_true(fx.is_stopping(), "soft stopping cleanly without empty tween")


func test_min_quality_suppresses_cue_and_shake_events() -> void:
	sw.register(&"q_ev", _pack({
		"format": 0, "id": "q_ev", "duration": 0.2,
		"layers": [
			{"id": "c", "type": "cue", "name": "hi", "start": 0.0, "min_quality": "high"},
			{"id": "s", "type": "shake", "strength": 0.5, "start": 0.0, "min_quality": "high"},
		],
	}))
	var fired := [0]
	sw.effect_cue.connect(func(_fx, _n, _d): fired[0] += 1)
	sw.shake_requested.connect(func(_o, _s, _d, _f, _r): fired[0] += 1)
	sw.set_budget(256, sw.QUALITY_LOW)
	sw.spawn(&"q_ev")
	await frames(3)
	assert_eq(fired[0], 0, "high-only cue and shake suppressed on low quality")


func test_stats_delayed_mesh_uses_layer_clock() -> void:
	var st := SwStats.analyze({
		"format": 0, "id": "delayed", "duration": 1.0, "bounds_radius": 2.0,
		"layers": [{
			"id": "m", "type": "mesh", "start": 0.5, "duration": 0.2, "mesh": "lib:quad",
			"material": {"shader": "unlit_additive"},
			"animate": {"alpha": {"keys": [[0, 1], [0.2, 0]]}},
		}],
	}, 0.05)
	assert_true(st.peak_sprite_area_m2 > 0.5, "delayed mesh reports non-zero peak area: %s" % st.peak_sprite_area_m2)


func test_unlit_alpha_and_dissolve_blend_modes() -> void:
	var code_alpha := SwShaderGen.generate({"template": "unlit_alpha", "blend": "add"})
	assert_true("blend_mix" in code_alpha, "unlit_alpha stays blend_mix even if blend: add passed")
	var code_diss := SwShaderGen.generate({"template": "dissolve"})
	assert_true("blend_mix" in code_diss, "dissolve defaults to blend_mix")


func test_preview_dock_survives_invalid_vfx_and_resets_preprocess() -> void:
	var dock := SwPreviewDock.new()
	tree.root.add_child(dock)
	var bad_path := OS.get_user_data_dir().path_join("sw_bad_test.vfx")
	var f := FileAccess.open(bad_path, FileAccess.WRITE)
	f.store_string('{"format": 0, "id": "broken"}')
	f.close()
	dock.open(bad_path)
	assert_eq(dock.fx, null, "invalid effect leaves fx null without crashing stats")
	DirAccess.remove_absolute(bad_path)
	dock.open("res://addons/sparkwright/library/archetypes/impact_spark.vfx")
	dock.seek(0.25)
	dock.restart_effect()
	var p := dock.fx.get_node("sparks") as GPUParticles3D
	assert_almost(p.preprocess, 0.0, 0.001, "restart resets preprocess to 0")
	dock.free()


func test_camera_shake_preserves_external_offsets() -> void:
	var cam := Camera3D.new()
	cam.h_offset = 0.42
	cam.v_offset = -0.15
	var shaker := SwCameraShake.new()
	cam.add_child(shaker)
	tree.root.add_child(cam)
	await frames(2)
	cam.h_offset = 0.77
	await frames(2)
	assert_almost(cam.h_offset, 0.77, 0.001, "idle shake does not overwrite external h_offset")
	shaker.add_shake(Vector3.ZERO, 0.6, 0.08, 20.0, 15.0)
	await seconds(0.15)
	assert_almost(cam.h_offset, 0.77, 0.001, "external h_offset restored after shake ends")
	cam.free()


func test_set_beam_retargets_without_clobbering_width() -> void:
	sw.register(&"dyn_beam", _pack({
		"format": 0, "id": "dyn_beam", "duration": 0.4,
		"layers": [{
			"id": "ray", "type": "beam", "from": [0, 0, 0], "to": [0, 0, -2], "width": 0.2,
			"material": {"shader": "unlit_additive"},
			"animate": {"width": {"keys": [[0, 1.0], [0.4, 0.2]]}},
		}],
	}))
	var fx = sw.spawn(&"dyn_beam")
	fx.set_beam(&"ray", Vector3(0, 1, 0), Vector3(0, 1, -7))
	await frames(3)
	var mi := fx.get_node("ray/axis/mesh") as MeshInstance3D
	assert_almost(mi.scale.y, 7.0, 0.01, "beam length kept while animate.width plays")


func test_speed_scale_updates_player_and_particles() -> void:
	sw.register(&"spd", _pack({
		"format": 0, "id": "spd", "duration": 0.5,
		"layers": [{"id": "p", "type": "particles", "emit": {"burst": 4}, "lifetime": 0.2,
			"material": {"shader": "unlit_additive"}}],
	}))
	var fx = sw.spawn(&"spd")
	fx.speed_scale = 0.25
	assert_almost(fx.get_node("AnimationPlayer").speed_scale, 0.25)
	assert_almost(fx.get_node("p").speed_scale, 0.25)


func test_v03_format_features_and_capabilities() -> void:
	var doc := {
		"format": 0, "id": "pro_fx", "duration": 0.6,
		"layers": [
			{
				"id": "swirl", "type": "particles", "emit": {"burst": 8}, "lifetime": 0.4,
				"motion": {"speed": 1.0, "orbit": 180, "turbulence": {"strength": 1.2, "scale": 3.0, "speed": 1.0}},
				"collision": {"mode": "bounce", "bounce": 0.5, "friction": 0.2},
				"color": {"over_life": [[0, "#ffffff", 1], [1, "#ff8844", 0]]},
				"material": {"shader": "unlit_additive"},
			},
			{
				"id": "warp", "type": "mesh", "mesh": "lib:quad", "billboard": "camera",
				"material": {"shader": "distortion", "distortion": 0.04, "scroll": [0.2, 0.2]},
				"animate": {"position": {"keys": [[0, [0, 0, 0]], [0.6, [0, 1, 0]]]}, "alpha": {"keys": [[0, 1], [0.6, 0]]}},
			},
		],
	}
	var r := SwCompiler.compile(doc, "pro_fx.vfx")
	assert_eq(r.errors, [], "pro_fx compiles cleanly")
	var pm := r.root.get_node("swirl").process_material as ParticleProcessMaterial
	assert_almost(pm.orbit_velocity_min, 0.5, 0.001, "180 deg/s = 0.5 rot/s")
	assert_true(pm.turbulence_enabled, "turbulence enabled")
	assert_eq(pm.collision_mode, ParticleProcessMaterial.COLLISION_RIGID)
	r.root.free()
	var compat_diags := SwLint.run(doc, "pro_fx.vfx", "compatibility")
	assert_true(compat_diags.any(func(d): return "collision" in d.message and d.severity == "warning"), "compatibility warns on collision")
	assert_true(compat_diags.any(func(d): return "distortion" in d.message and d.severity == "warning"), "compatibility warns on distortion")


func test_all_shipped_archetypes_compile_without_errors_or_warnings() -> void:
	var dir := DirAccess.open("res://addons/sparkwright/library/archetypes")
	var count := 0
	for f in dir.get_files():
		if not f.ends_with(".vfx"):
			continue
		count += 1
		var path := "res://addons/sparkwright/library/archetypes/" + f
		var r := SwCompiler.compile_text(FileAccess.get_file_as_string(path), path)
		if r.root:
			r.root.free()
		assert_eq(r.errors, [], "%s errors" % f)
		assert_eq(r.warnings, [], "%s warnings" % f)
	assert_eq(count, 28, "expected 28 shipped archetypes")
