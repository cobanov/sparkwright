extends SwTestCase


func _doc(layers: Array, duration := 1.0) -> Dictionary:
	return {"format": 0, "id": "s", "duration": duration, "bounds_radius": 1.0, "layers": layers}


func test_burst_peaks_at_start_and_dies() -> void:
	var s := SwStats.analyze(_doc([{"id": "p", "type": "particles", "emit": {"burst": 20}, "lifetime": 0.5}]))
	assert_eq(s.emitters, 1)
	assert_eq(s.draw_calls, 1)
	assert_eq(s.peak_particles, 20)
	assert_almost(s.end_time, 1.0)
	var late = s.series.filter(func(e): return e.t > 0.55)
	assert_true(late.all(func(e): return e.particles == 0.0), "all dead after lifetime")


func test_rate_reaches_steady_state() -> void:
	var s := SwStats.analyze(_doc([{"id": "p", "type": "particles", "emit": {"rate": 100}, "lifetime": 0.5}], 2.0))
	# Steady state: rate x lifetime = 50.
	assert_true(abs(s.peak_particles - 50) <= 2, "peak %d" % s.peak_particles)


func test_mesh_overdraw_counts_scaled_quad() -> void:
	var s := SwStats.analyze(_doc([{"id": "m", "type": "mesh", "mesh": "lib:quad", "size": 2.0,
		"material": {"shader": "unlit_additive"}}]))
	# 2 m quad = 4 m^2 over a 1 m radius footprint (pi m^2).
	assert_almost(s.peak_overdraw, snappedf(4.0 / PI, 0.01), 0.02)
	assert_eq(s.meshes, 1)


func test_reference_effects_within_budget() -> void:
	# Performance ceilings for the reference effects (PLAN §14).
	var ceilings := {"hit_spark": [64, 4], "muzzle_flash": [32, 8], "explosion": [128, 12],
		"melee_slash": [0, 8], "projectile_trail": [128, 8]}
	for id in ceilings:
		var path := ProjectSettings.globalize_path("res://").path_join("../examples/fx/%s.vfx" % id).simplify_path()
		var c := SwCompiler.check_text(FileAccess.get_file_as_string(path), path)
		var s := SwStats.analyze(c.data)
		assert_true(s.peak_particles <= ceilings[id][0], "%s peak particles %d" % [id, s.peak_particles])
		assert_true(s.draw_calls <= ceilings[id][1], "%s draw calls %d" % [id, s.draw_calls])
