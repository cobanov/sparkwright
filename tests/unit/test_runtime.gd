extends SwTestCase
## Runtime: spawn, finish, pooling, soft/hard stop, params, budget, quality.

const RUNTIME := "res://addons/sparkwright/runtime/sparkwright.gd"

var sw: Node


func before_each() -> void:
	sw = load(RUNTIME).new()
	sw.name = "SparkwrightTest"
	tree.root.add_child(sw)


func after_each() -> void:
	sw.free()


func _scene(doc: Dictionary) -> PackedScene:
	var base := {"format": 0, "id": "t", "duration": 0.2, "layers": [
		{"id": "glow", "type": "mesh", "mesh": "lib:quad", "billboard": "camera",
			"material": {"shader": "unlit_additive", "texture": "lib:glow_soft", "color": "$tint"}},
		{"id": "sparks", "type": "particles", "emit": {"burst": 8}, "lifetime": 0.1,
			"motion": {"speed": 1.0}, "material": {"shader": "unlit_additive"}},
		{"id": "light", "type": "light", "energy": 1.0, "color": "$tint"}],
		"params": {"tint": {"type": "color", "default": "#ff0000"}}}
	base.merge(doc, true)
	var r := SwCompiler.compile(base, "t.vfx")
	assert_eq(r.errors, [], "compile")
	var ps := PackedScene.new()
	ps.pack(r.root)
	r.root.free()
	return ps


func test_spawn_finishes_and_returns_to_pool() -> void:
	sw.register(&"t", _scene({}))
	var fx = sw.spawn(&"t", Transform3D(Basis(), Vector3(1, 2, 3)))
	assert_true(fx != null, "spawned")
	assert_eq(sw.live_count(), 1)
	assert_true(fx.global_position.is_equal_approx(Vector3(1, 2, 3)), "placed")
	var done := [false]
	fx.finished.connect(func(): done[0] = true)
	await seconds(0.45)
	assert_true(done[0], "finished emitted")
	await frames(2)
	assert_eq(sw.live_count(), 0)
	assert_eq(sw.pooled_count(&"t"), 1)
	var again = sw.spawn(&"t")
	assert_true(again == fx, "pooled instance reused")
	assert_eq(sw.pooled_count(&"t"), 0)


func test_unknown_effect_returns_null_with_error() -> void:
	expected_errors = ["unknown effect 'nope'"]
	assert_eq(sw.spawn(&"nope"), null)


func test_loop_soft_stop_drains_then_finishes() -> void:
	sw.register(&"loop", _scene({"id": "loop", "loop": true}))
	var fx = sw.spawn(&"loop")
	await seconds(0.5)
	assert_true(fx.is_playing(), "loop keeps playing past duration")
	fx.stop(sw.STOP_SOFT)
	assert_true(fx.is_stopping(), "stopping")
	assert_true(fx.is_playing(), "still playing while draining")
	await seconds(0.3)
	assert_false(fx.is_playing(), "finished after drain")


func test_hard_stop_is_immediate() -> void:
	sw.register(&"loop", _scene({"id": "loop", "loop": true}))
	var fx = sw.spawn(&"loop")
	await frames(2)
	fx.stop(sw.STOP_HARD)
	assert_false(fx.is_playing(), "stopped")
	assert_false(fx.visible, "hidden")


func test_params_reach_instance_uniform_and_light() -> void:
	sw.register(&"t", _scene({}))
	var fx = sw.spawn(&"t", Transform3D.IDENTITY, {"tint": Color(0, 1, 0)})
	var mesh: GeometryInstance3D = fx.get_node("glow/mesh")
	var c = mesh.get_instance_shader_parameter("sw_tint")
	assert_true(c is Color and c.is_equal_approx(Color(0, 1, 0)), "mesh tint %s" % [c])
	var light: OmniLight3D = fx.get_node("light")
	assert_true(light.light_color.is_equal_approx(Color(0, 1, 0)), "light color %s" % [light.light_color])
	fx.set_param(&"tint", "#0000ff")
	assert_true(light.light_color.is_equal_approx(Color(0, 0, 1)), "hex string accepted")
	assert_eq(fx.get_param(&"tint"), Color(0, 0, 1))


func test_budget_evicts_lower_priority() -> void:
	sw.register(&"low", _scene({"id": "low", "priority": 10, "loop": true}))
	sw.register(&"high", _scene({"id": "high", "priority": 90, "loop": true}))
	sw.set_budget(2)
	var a = sw.spawn(&"low")
	var b = sw.spawn(&"low")
	assert_true(a != null and b != null, "two fit")
	var h = sw.spawn(&"high")
	assert_true(h != null, "high priority admitted")
	assert_false(a.is_playing(), "oldest low-priority evicted")
	assert_eq(sw.live_count(), 2)
	var h2 = sw.spawn(&"high")
	assert_true(h2 != null and not b.is_playing(), "evicts remaining low")
	var h3 = sw.spawn(&"high")
	assert_true(h3 != null and not h.is_playing(), "equal priority evicts the oldest")
	sw.set_budget(2)
	var l = sw.spawn(&"low")
	assert_eq(l, null, "lower priority refused when full of higher")


func test_quality_sets_amount_ratio() -> void:
	sw.register(&"t", _scene({}))
	sw.set_budget(256, sw.QUALITY_LOW)
	var fx = sw.spawn(&"t")
	var p: GPUParticles3D = fx.get_node("sparks")
	assert_almost(p.amount_ratio, 0.35)


func test_prewarm_fills_pool() -> void:
	sw.register(&"t", _scene({}))
	await sw.prewarm([&"t"], 3)
	await frames(2)
	assert_eq(sw.pooled_count(&"t"), 3)


func test_spawn_attached_follows_and_survives_parent_free() -> void:
	sw.register(&"loop", _scene({"id": "loop", "loop": true}))
	var holder := Node3D.new()
	tree.root.add_child(holder)
	holder.position = Vector3(5, 0, 0)
	var fx = sw.spawn_attached(&"loop", holder)
	assert_true(fx.get_parent() == holder, "child of holder")
	assert_true(fx.global_position.is_equal_approx(Vector3(5, 0, 0)), "at holder")
	holder.queue_free()
	await frames(2)
	assert_eq(sw.live_count(), 0, "forgotten when parent is freed")


func test_spawns_vary_particle_seeds() -> void:
	sw.register(&"t", _scene({}))
	var a = sw.spawn(&"t")
	var sa: int = a.get_node("sparks").seed
	var b = sw.spawn(&"t")
	var sb: int = b.get_node("sparks").seed
	assert_true(a.get_node("sparks").use_fixed_seed, "seed pinned in the scene")
	assert_ne(sa, sb, "each spawn draws its own seed")
