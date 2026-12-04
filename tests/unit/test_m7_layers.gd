extends SwTestCase
## M7: beam, trail, decal, shake and cue layers, quality levels, sub-emitters and
## shared instancing.

const RUNTIME := "res://addons/sparkwright/runtime/sparkwright.gd"

var sw: Node


func before_each() -> void:
	sw = load(RUNTIME).new()
	sw.name = "SparkwrightM7"
	tree.root.add_child(sw)


func after_each() -> void:
	sw.free()


func _compile(layers: Array, extra: Dictionary = {}) -> Dictionary:
	var doc := {"format": 0, "id": "t", "duration": 0.5, "layers": layers}
	doc.merge(extra, true)
	return SwCompiler.compile(doc, "t.vfx")


func _scene(layers: Array, extra: Dictionary = {}) -> PackedScene:
	var r := _compile(layers, extra)
	assert_eq(r.errors, [], "compile")
	var ps := PackedScene.new()
	ps.pack(r.root)
	r.root.free()
	return ps


func _sparks(extra: Dictionary = {}) -> Dictionary:
	var d := {"id": "sparks", "type": "particles", "emit": {"burst": 6}, "lifetime": 0.2,
		"motion": {"speed": 2.0}, "material": {"shader": "unlit_additive"}}
	d.merge(extra, true)
	return d


func test_beam_spans_from_to() -> void:
	var r := _compile([{"id": "b", "type": "beam", "from": [0, 0, 0], "to": [3, 0, 0], "width": 0.2,
		"material": {"shader": "unlit_additive", "texture": "lib:beam_core"}}])
	assert_eq(r.errors, [])
	var axis := r.root.get_node("b/axis") as Node3D
	var mi := r.root.get_node("b/axis/mesh") as MeshInstance3D
	assert_true(axis.basis.y.is_equal_approx(Vector3.RIGHT), "axis points along the beam: %s" % axis.basis.y)
	assert_almost(mi.scale.y, 3.0, 0.001, "length")
	assert_almost(mi.scale.x, 0.2, 0.001, "width")
	r.root.free()


func test_decal_and_its_tracks() -> void:
	var r := _compile([{"id": "d", "type": "decal", "texture": "lib:crack_radial", "size": [2, 1, 2], "emission": 2.0,
		"animate": {"alpha": {"keys": [[0, 1], [0.5, 0]]}}}])
	assert_eq(r.errors, [])
	var d := r.root.get_node("d") as Decal
	assert_true(d.size.is_equal_approx(Vector3(2, 1, 2)), "size")
	assert_true(d.texture_emission != null, "emission texture")
	var anim: Animation = (r.root.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"play")
	assert_true(anim.find_track(NodePath("d:modulate:a"), Animation.TYPE_VALUE) != -1, "alpha track")
	r.root.free()


func test_trail_records_points_while_moving() -> void:
	sw.register(&"tr", _scene([{"id": "rib", "type": "trail", "lifetime": 0.3, "width": 0.2,
		"material": {"shader": "unlit_additive", "texture": "lib:trail_soft"}}], {"loop": true}))
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var fx = sw.spawn_attached(&"tr", holder)
	var rib := fx.get_node("rib/ribbon") as SwTrail
	for i in 10:
		holder.position.x += 0.2
		await frames(1)
	assert_true(rib.point_count() >= 5, "points recorded: %d" % rib.point_count())
	fx.stop(sw.STOP_HARD)
	assert_eq(rib.point_count(), 0, "hard stop clears the trail")
	holder.free()


func test_cue_fires_signal_on_effect_and_runtime() -> void:
	sw.register(&"c", _scene([_sparks(), {"id": "hit", "type": "cue", "start": 0.05, "name": "impact", "data": {"surface": "stone"}}]))
	var got := []
	sw.effect_cue.connect(func(fx, name, data): got.append([name, data]))
	var fx = sw.spawn(&"c")
	var own := []
	fx.cue.connect(func(name, data): own.append(name))
	await seconds(0.2)
	assert_eq(got.size(), 1, "runtime relayed one cue")
	if got.size() == 1:
		assert_eq(got[0][0], &"impact")
		assert_eq(got[0][1].get("surface"), "stone")
	assert_eq(own, [&"impact"], "effect signal")


func test_shake_reaches_camera_in_range() -> void:
	sw.register(&"s", _scene([_sparks(), {"id": "boom", "type": "shake", "strength": 0.8, "duration": 0.4, "radius": 10}]))
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3)
	var shaker := SwCameraShake.new()
	cam.add_child(shaker)
	tree.root.add_child(cam)
	var far_cam := Camera3D.new()
	far_cam.position = Vector3(0, 0, 50)
	var far_shaker := SwCameraShake.new()
	far_cam.add_child(far_shaker)
	tree.root.add_child(far_cam)
	sw.spawn(&"s")
	await frames(3)
	assert_true(shaker.trauma() > 0.3, "near camera shakes: %s" % shaker.trauma())
	assert_eq(far_shaker.trauma(), 0.0, "camera out of radius does not")
	await seconds(0.5)
	assert_almost(cam.h_offset, 0.0, 0.001, "offset returns to rest")
	cam.free()
	far_cam.free()


func test_events_at_the_same_time_share_one_key() -> void:
	var r := _compile([_sparks(), {"id": "a", "type": "cue", "name": "a"}, {"id": "b", "type": "shake", "strength": 0.2}])
	var anim: Animation = (r.root.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"play")
	var t := anim.find_track(NodePath("."), Animation.TYPE_METHOD)
	assert_eq(anim.track_get_key_count(t), 1)
	assert_eq(anim.method_track_get_params(t, 0)[0], ["a", "b"])
	r.root.free()


func test_min_quality_hides_layers_below_the_level() -> void:
	sw.register(&"q", _scene([_sparks(), {"id": "extra", "type": "mesh", "mesh": "lib:quad", "min_quality": "high",
		"material": {"shader": "unlit_additive"}}, {"id": "l", "type": "light", "energy": 1.0, "min_quality": "medium"}]))
	sw.set_budget(256, sw.QUALITY_LOW)
	var fx = sw.spawn(&"q")
	assert_eq((fx.get_node("extra/mesh") as MeshInstance3D).layers, 0, "high-only mesh hidden at low")
	assert_eq((fx.get_node("l") as Light3D).light_cull_mask, 0, "medium light hidden at low")
	assert_ne((fx.get_node("sparks") as GPUParticles3D).layers, 0, "unmarked layer shown")
	sw.set_budget(256, sw.QUALITY_HIGH)
	assert_eq((fx.get_node("extra/mesh") as MeshInstance3D).layers, 1, "shown again at high")


func test_sub_emitter_wiring() -> void:
	var r := _compile([_sparks({"sub_emitter": {"layer": "pops", "on": "end", "amount": 3}}),
		{"id": "pops", "type": "particles", "space": "world", "emit": {"burst": 20}, "lifetime": 0.2, "material": {"shader": "unlit_additive"}}])
	assert_eq(r.errors, [])
	var p := r.root.get_node("sparks") as GPUParticles3D
	assert_eq(p.sub_emitter, NodePath("../pops"))
	var pm := p.process_material as ParticleProcessMaterial
	assert_eq(pm.sub_emitter_mode, ParticleProcessMaterial.SUB_EMITTER_AT_END)
	assert_eq(pm.sub_emitter_amount_at_end, 3)
	var anim: Animation = (r.root.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"play")
	assert_eq(anim.find_track(NodePath("pops:emitting"), Animation.TYPE_VALUE), -1, "target never emits on its own")
	r.root.free()


func test_sub_emitter_lint() -> void:
	var data = {"format": 0, "id": "t", "duration": 0.5, "layers": [
		_sparks({"sub_emitter": {"layer": "nope", "on": "end"}})]}
	var msgs := SwLint.run(data).map(func(d): return d.message)
	assert_true(msgs.any(func(m): return "does not exist" in m), "%s" % [msgs])


func test_shared_instancing_feeds_one_emitter() -> void:
	sw.register(&"sh", _scene([_sparks()], {"id": "sh", "instancing": "shared"}))
	var a = sw.spawn(&"sh", Transform3D(Basis(), Vector3(1, 0, 0)))
	var b = sw.spawn(&"sh", Transform3D(Basis(), Vector3(-1, 0, 0)))
	assert_eq(a, null, "shared spawns have no node")
	assert_eq(b, null)
	assert_eq(sw.live_count(), 0, "shared spawns are not live instances")
	var host: Node = sw.get_node("Live/shared_sh")
	var p := host.get_node("sparks") as GPUParticles3D
	assert_eq(p.amount, 6 * sw.SHARED_SLOTS, "budget for many bursts")
	assert_false(p.emitting, "emits only what spawns push")
	assert_false(p.local_coords, "world space")


func test_shared_instancing_lint() -> void:
	var data = {"format": 0, "id": "t", "duration": 0.5, "instancing": "shared", "layers": [
		_sparks(), {"id": "m", "type": "mesh", "mesh": "lib:quad", "material": {"shader": "unlit_additive"}}]}
	var msgs := SwLint.run(data).map(func(d): return d.message)
	assert_true(msgs.any(func(m): return "particles layers only" in m), "%s" % [msgs])


func test_cue_at_time_zero_fires_once_per_play() -> void:
	sw.register(&"c0", _scene([_sparks(), {"id": "hit", "type": "cue", "name": "go"}], {"id": "c0"}))
	var got := []
	sw.effect_cue.connect(func(_fx, name, _data): got.append(name))
	sw.spawn(&"c0")
	await seconds(0.1)
	assert_eq(got.size(), 1, "one cue: %s" % [got])
