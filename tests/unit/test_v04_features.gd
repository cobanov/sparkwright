extends SwTestCase
## v0.4.0 regression tests: Nuke-grade shaders (lit_alpha, flow_map, sdf, gradient LUT,
## erosion, polar_uv, mul/sub blends, flipbook crossfade + motion vectors, near_fade),
## PBR Decal normal/ORM, Riot readability upgrades, and AOV render job normalization.


func _lint(layers: Array, extra: Dictionary = {}) -> Array:
	var doc := {"format": 0, "id": "t", "duration": 1.0, "layers": layers}
	doc.merge(extra, true)
	return SwLint.run(doc)


func test_perceptual_luminance_ranks_yellow_above_pure_blue() -> void:
	# Pure blue (#0000ff) has Rec. 709 luma 0.072 while yellow (#ffff00) has 0.928,
	# even though both have max(R,G,B) == 1.0. A yellow secondary should steal focus from a blue primary.
	var blue_primary := {
		"id": "p", "type": "mesh", "role": "primary", "mesh": "lib:quad", "billboard": "camera", "size": 1.0,
		"material": {"shader": "unlit_additive", "color": "#0000ff", "intensity": 1.0},
		"animate": {"alpha": {"keys": [[0, 1.0], [0.5, 0.0]]}},
	}
	var yellow_secondary := {
		"id": "s", "type": "mesh", "role": "secondary", "mesh": "lib:quad", "billboard": "camera", "size": 1.0,
		"material": {"shader": "unlit_additive", "color": "#ffff00", "intensity": 1.0},
		"animate": {"alpha": {"keys": [[0, 0.7], [0.5, 0.0]]}},
	}
	var msgs := _lint([blue_primary, yellow_secondary])
	assert_true(msgs.any(func(d): return "steals the focus" in d.message), "yellow secondary steals focus from dark blue primary: %s" % [msgs])


func test_colorblind_equal_luminance_red_green_warns() -> void:
	# Red #d02020 (luma ~0.22) and dark green #186820 (luma ~0.31) have < 0.22 luma gap.
	var r := {
		"id": "r", "type": "mesh", "mesh": "lib:quad", "billboard": "camera", "size": 1.0,
		"material": {"shader": "unlit_additive", "color": "#d02020", "intensity": 1.0},
		"animate": {"alpha": {"keys": [[0, 0.9], [0.5, 0.0]]}},
	}
	var g := {
		"id": "g", "type": "mesh", "mesh": "lib:quad", "billboard": "camera", "size": 1.0,
		"material": {"shader": "unlit_additive", "color": "#186820", "intensity": 1.0},
		"animate": {"alpha": {"keys": [[0, 0.9], [0.5, 0.0]]}},
	}
	var msgs := _lint([r, g])
	assert_true(msgs.any(func(d): return "colorblindness" in d.message), "expected colorblind warning: %s" % [msgs])


func test_major_without_anticipation_emits_info() -> void:
	var hit := {
		"id": "hit", "type": "mesh", "role": "primary", "mesh": "lib:quad", "billboard": "camera", "size": 2.0,
		"material": {"shader": "unlit_additive", "color": "#ff8030", "intensity": 2.0},
		"animate": {"alpha": {"keys": [[0, 1.0], [0.4, 0.0]]}},
	}
	var msgs := _lint([hit], {"importance": "major", "bounds_radius": 2.5})
	assert_true(msgs.any(func(d): return "no anticipation beat" in d.message), "expected anticipation info: %s" % [msgs])
	hit["start"] = 0.2
	msgs = _lint([hit], {"importance": "major", "bounds_radius": 2.5})
	assert_false(msgs.any(func(d): return "no anticipation beat" in d.message), "delayed primary has anticipation")


func test_aoe_opaque_center_without_ring_emits_negative_space_info() -> void:
	var disc := {
		"id": "fill", "type": "mesh", "role": "primary", "mesh": {"proc": "disc", "radius": 2.0},
		"material": {"shader": "unlit_alpha", "color": "#5080c0"},
		"animate": {"alpha": {"keys": [[0, 0.9], [0.8, 0.0]]}},
	}
	var msgs := _lint([disc], {"area": {"shape": "circle", "radius": 2.0}, "bounds_radius": 2.5})
	assert_true(msgs.any(func(d): return "negative" in d.message or "perimeter ring" in d.message), "expected AoE negative space info: %s" % [msgs])


func test_v04_shaders_and_pbr_decal_compile() -> void:
	var doc := {
		"format": 0, "id": "v04_all", "duration": 1.2, "bounds_radius": 3.0,
		"layers": [
			{
				"id": "pbr_crater", "type": "decal",
				"texture": "lib:ground_crater_hd", "normal": "lib:ground_crater_normal", "orm": "lib:ground_crater_orm",
				"normal_fade": 0.4, "size": [4.0, 1.0, 4.0],
				"animate": {"alpha": {"keys": [[0, 1.0], [1.0, 0.0]]}},
			},
			{
				"id": "lit_smoke", "type": "particles", "emit": {"burst": 6}, "lifetime": 0.8,
				"color": {"base": "#706864", "over_life": [[0, "#ffffff", 0.7], [1, "#403834", 0.0]]},
				"material": {
					"shader": "lit_alpha", "texture": "lib:smoke_cloud_hd", "normal": "lib:smoke_cloud_normal",
					"normal_scale": 1.1, "backlight": 0.4, "erode": 0.15, "near_fade": 0.5,
				},
			},
			{
				"id": "flow_lut", "type": "mesh", "mesh": "lib:plane", "size": 3.0,
				"material": {
					"shader": "flow_map", "blend": "mul", "polar_uv": true, "packed": true,
					"texture": "lib:fire_packed_rgba", "flow": "lib:flow_vortex_rg", "flow_speed": 0.8, "distortion": 0.12,
					"gradient": [[0.0, "#100218"], [0.5, "#8020c0"], [1.0, "#ffffff"]],
				},
				"animate": {"alpha": {"keys": [[0, 0.8], [1.0, 0.0]]}},
			},
			{
				"id": "rune_sdf", "type": "mesh", "mesh": "lib:plane", "size": 4.0,
				"material": {
					"shader": "sdf", "blend": "add", "texture": "lib:rune_arcane_sdf",
					"sdf_threshold": 0.5, "sdf_softness": 0.03, "edge_width": 0.05, "edge_color": "#ffffff", "edge_intensity": 2.4,
				},
				"animate": {"alpha": {"keys": [[0, 0.9], [1.0, 0.0]]}},
			},
			{
				"id": "fb_smooth", "type": "particles", "emit": {"burst": 4}, "lifetime": 0.6,
				"color": {"over_life": [[0, "#ffffff", 1.0], [1, "#ff8020", 0.0]]},
				"material": {
					"shader": "flipbook", "blend": "sub", "texture": "lib:fire_4x4",
					"flipbook": {"columns": 4, "rows": 4, "mode": "over_life", "blend": true, "motion": "lib:flow_flame_rg", "motion_strength": 0.04},
				},
			},
		],
	}
	var r := SwCompiler.compile(doc, "v04_all.vfx")
	assert_eq(r.errors, [], "v04_all errors: %s" % [r.errors])
	var dec := r.root.get_node("pbr_crater") as Decal
	assert_true(dec.texture_normal != null, "PBR decal normal attached")
	assert_true(dec.texture_orm != null, "PBR decal ORM attached")
	assert_almost(dec.normal_fade, 0.4, 0.001)
	var smoke_mat := r.root.get_node("lit_smoke").draw_pass_1.material as ShaderMaterial
	assert_false("unshaded" in smoke_mat.shader.code, "lit_alpha must be shaded")
	assert_true("NORMAL_MAP" in smoke_mat.shader.code, "lit_alpha uses normal map")
	assert_true("near_fade" in smoke_mat.shader.code, "near_fade compiled")
	var flow_mat := r.root.get_node("flow_lut/mesh").material_override as ShaderMaterial
	assert_true("blend_mul" in flow_mat.shader.code, "blend_mul compiled")
	assert_true("gradient_tex" in flow_mat.shader.code, "1D gradient LUT compiled")
	assert_true("atan(p_c.y" in flow_mat.shader.code, "polar_uv compiled")
	var sdf_mat := r.root.get_node("rune_sdf/mesh").material_override as ShaderMaterial
	assert_true("sdf_threshold" in sdf_mat.shader.code, "sdf template compiled")
	var fb_mat := r.root.get_node("fb_smooth").draw_pass_1.material as ShaderMaterial
	assert_true("blend_sub" in fb_mat.shader.code, "blend_sub compiled")
	assert_true("motion_tex" in fb_mat.shader.code, "flipbook optical-flow motion_tex compiled")
	r.root.free()


func test_render_job_pass_normalization() -> void:
	for p in ["rgb", "grayscale", "overdraw", "alpha", "diff"]:
		var n := SwRenderJob.normalize({"effect": "x.vfx", "out": "/tmp/o", "pass": p})
		assert_false(n.has("error"), "pass %s valid" % p)
		assert_eq(n.job["pass"], p)
	var bad := SwRenderJob.normalize({"effect": "x.vfx", "out": "/tmp/o", "pass": "bogus"})
	assert_true(bad.has("error"), "unknown pass rejected")
