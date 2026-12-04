extends SwTestCase
## Readability lint: roles, complements, importance tiers, honest areas, dissipation.


func _lint(layers: Array, extra: Dictionary = {}) -> Array:
	var doc := {"format": 0, "id": "t", "duration": 1.0, "layers": layers}
	doc.merge(extra, true)
	return SwLint.run(doc)


func _has(msgs: Array, needle: String) -> bool:
	return msgs.any(func(d): return needle in d.message)


func _flash(id: String, color: String, alpha: float, extra: Dictionary = {}) -> Dictionary:
	var d := {"id": id, "type": "mesh", "mesh": "lib:quad", "billboard": "camera", "size": 1.0,
		"material": {"shader": "unlit_additive", "color": color, "intensity": 2.0},
		"animate": {"alpha": {"keys": [[0, alpha], [0.3, 0]]}}}
	d.merge(extra, true)
	return d


func test_secondary_louder_than_primary_warns() -> void:
	var msgs := _lint([_flash("core", "#ffd080", 0.5, {"role": "primary"}),
		_flash("haze", "#ffe0a0", 1.0, {"role": "secondary"})])
	assert_true(_has(msgs, "steals the focus"), "%s" % [msgs])


func test_small_bright_flecks_are_a_fine_secondary() -> void:
	var sparks := {"id": "flecks", "type": "particles", "role": "secondary", "emit": {"burst": 8}, "lifetime": 0.3,
		"size": {"base": 0.05, "over_life": [[0, 1], [1, 0]]}, "color": {"base": "#ffffff", "intensity": 3.0},
		"material": {"shader": "unlit_additive"}}
	var msgs := _lint([_flash("core", "#ffd080", 0.8, {"role": "primary"}), sparks])
	assert_false(_has(msgs, "steals the focus"), "%s" % [msgs])


func test_secondary_without_primary_warns() -> void:
	assert_true(_has(_lint([_flash("a", "#80c0ff", 0.6, {"role": "secondary"})]), "none is primary"))


func test_complementary_hues_at_full_strength_warn() -> void:
	var msgs := _lint([_flash("a", "#e03020", 1.0), _flash("b", "#20d050", 1.0)])
	assert_true(_has(msgs, "complementary"), "%s" % [msgs])


func test_quiet_complement_in_secondary_is_fine() -> void:
	var msgs := _lint([_flash("a", "#f0d030", 1.0, {"role": "primary"}),
		_flash("b", "#6a40c0", 0.4, {"role": "secondary"})])
	assert_false(_has(msgs, "complementary"), "%s" % [msgs])


func test_particles_that_pop_off_warn() -> void:
	var p := {"id": "p", "type": "particles", "emit": {"burst": 4}, "lifetime": 0.3, "material": {"shader": "unlit_additive"}}
	assert_true(_has(_lint([p]), "pop off"))
	p["color"] = {"over_life": [[0, "#ffffff", 1], [1, "#ff8000", 0]]}
	assert_false(_has(_lint([p]), "pop off"), "fading alpha dissipates")


func test_mesh_cut_off_at_full_alpha_warns() -> void:
	var m := _flash("m", "#80c0ff", 1.0)
	m.animate.alpha.keys = [[0, 1], [0.3, 1]]
	assert_true(_has(_lint([m]), "pops instead of dissipating"))


func test_linear_burst_suggests_ease_out() -> void:
	var m := _flash("m", "#80c0ff", 1.0)
	m.animate["scale"] = {"keys": [[0, 0.2], [0.1, 1.0]]}
	assert_true(_has(_lint([m]), "grows linearly"))
	m.animate.scale["ease"] = "out_cubic"
	assert_false(_has(_lint([m]), "grows linearly"))


func test_importance_basic_must_be_small() -> void:
	assert_true(_has(_lint([_flash("m", "#80c0ff", 1.0)], {"importance": "basic", "bounds_radius": 3.0}), "basic effects are small"))
	assert_false(_has(_lint([_flash("m", "#80c0ff", 1.0)], {"importance": "basic", "bounds_radius": 1.0}), "basic effects are small"))


func test_importance_damage_needs_opaque_primary() -> void:
	assert_true(_has(_lint([_flash("m", "#ff8030", 0.3)], {"importance": "damage"}), "need an opaque"))


func test_importance_defensive_stays_quiet() -> void:
	assert_true(_has(_lint([_flash("m", "#ff2040", 1.0)], {"importance": "defensive"}), "quieter than damage"))


func test_area_needs_a_ground_marker_and_bounds() -> void:
	var msgs := _lint([_flash("m", "#80c0ff", 1.0)], {"area": {"radius": 3.0}, "bounds_radius": 2.0})
	assert_true(_has(msgs, "nothing marks the gameplay area"), "%s" % [msgs])
	assert_true(_has(msgs, "smaller than the gameplay area"))
	var ring := {"id": "ring", "type": "mesh", "mesh": "lib:plane", "size": 6.0, "role": "primary",
		"material": {"shader": "unlit_additive", "texture": "lib:ring_soft"}, "animate": {"alpha": {"keys": [[0, 1], [0.5, 0]]}}}
	msgs = _lint([ring], {"area": {"radius": 3.0}, "bounds_radius": 3.5})
	assert_false(_has(msgs, "nothing marks"), "%s" % [msgs])


func test_area_circle_without_radius_is_an_error() -> void:
	var msgs := _lint([_flash("m", "#80c0ff", 1.0)], {"area": {"shape": "circle"}})
	assert_true(msgs.any(func(d): return d.severity == "error" and d.pointer == "/area"))
