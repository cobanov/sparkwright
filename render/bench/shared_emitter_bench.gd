extends Node3D
## Spike (d): one shared GPUParticles3D fed by emit_particle() versus one emitter per
## spawned effect, at a fixed spawn rate. Run with a real window, vsync off:
##   godot --path render res://bench/shared_emitter_bench.tscn -- --mode shared --rate 200
## Modes: per_effect (instantiate + free), pooled (reuse emitters via restart()),
## shared (emit_particle into one emitter). Prints one JSON line with averages.

const BURST := 24
const LIFETIME := 0.5
const WARMUP_S := 1.0
const MEASURE_S := 6.0

var mode := "shared"
var rate := 200.0
var _acc := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _template: GPUParticles3D
var _shared: GPUParticles3D
var _pool: Array[GPUParticles3D] = []
var _pool_next := 0
var _samples_frame: PackedFloat32Array = []
var _samples_process: PackedFloat32Array = []
var _samples_gpu: PackedFloat32Array = []
var _samples_rcpu: PackedFloat32Array = []
var _samples_draw: PackedFloat32Array = []
var _samples_nodes: PackedFloat32Array = []
var _last_us := 0
var _spawned := 0
var _shot := ""
var _shot_done := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--mode": mode = args[i + 1]
		if args[i] == "--rate": rate = float(args[i + 1])
		if args[i] == "--shot": _shot = args[i + 1]
	_rng.seed = 42
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 9, 11)
	add_child(cam)
	cam.look_at(Vector3.ZERO)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("15171c")
	env.environment.glow_enabled = true
	add_child(env)
	_template = _make_emitter(BURST)
	match mode:
		"shared":
			# Enough room for every particle alive at once, plus margin.
			_shared = _make_emitter(int(ceil(rate * LIFETIME * BURST * 1.25)))
			_shared.one_shot = false
			_shared.explosiveness = 0.0
			_shared.amount_ratio = 1.0
			_shared.emitting = false  # emit_particle() works while not emitting (verified)
			# Particles come only from emit_particle(): no regular emission.
			(_shared.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
			_shared.local_coords = false
			_shared.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 10, 24))
			add_child(_shared)
		"pooled":
			for i in int(ceil(rate * LIFETIME * 1.25)) + 4:
				var e := _template.duplicate() as GPUParticles3D
				add_child(e)
				_pool.append(e)
	_last_us = Time.get_ticks_usec()


func _make_emitter(amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = LIFETIME
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, -12, 0)
	pm.damping_min = 2.0
	pm.damping_max = 2.0
	pm.scale_min = 0.05
	pm.scale_max = 0.09
	pm.lifetime_randomness = 0.5
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 0.2, 0, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(3, 2, 1)
	q.material = m
	p.draw_pass_1 = q
	return p


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0
	_last_us = now
	_t += delta
	_acc += rate * delta
	var p0 := Time.get_ticks_usec()
	while _acc >= 1.0:
		_acc -= 1.0
		_spawn(Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-6, 6)))
	var spawn_ms := (Time.get_ticks_usec() - p0) / 1000.0
	if _t > WARMUP_S:
		var vp := get_viewport().get_viewport_rid()
		_samples_frame.append(frame_ms)
		_samples_process.append(spawn_ms)
		_samples_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_samples_rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
		_samples_draw.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_samples_nodes.append(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _shot != "" and not _shot_done and _t > WARMUP_S + 1.0:
		_shot_done = true
		get_viewport().get_texture().get_image().save_png(_shot)
	if _t > WARMUP_S + MEASURE_S:
		_report()
		get_tree().quit()


func _spawn(pos: Vector3) -> void:
	_spawned += 1
	match mode:
		"per_effect":
			var e := _template.duplicate() as GPUParticles3D
			e.position = pos
			e.emitting = true
			e.finished.connect(e.queue_free)
			add_child(e)
		"pooled":
			var e := _pool[_pool_next]
			_pool_next = (_pool_next + 1) % _pool.size()
			e.position = pos
			e.restart()
		"shared":
			var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
			for i in BURST:
				var dir := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(_rng.randf_range(0, 35))).rotated(Vector3.UP, _rng.randf_range(0, TAU))
				var xf := Transform3D(Basis(), pos)
				_shared.emit_particle(xf, dir * _rng.randf_range(4, 9), Color.WHITE, Color.WHITE, flags)


func _report() -> void:
	var out := {
		"mode": mode, "rate": rate, "spawned": _spawned,
		"renderer": RenderingServer.get_current_rendering_method(),
		"frame_ms": _stats(_samples_frame),
		"spawn_cpu_ms": _stats(_samples_process),
		"render_cpu_ms": _stats(_samples_rcpu),
		"gpu_ms": _stats(_samples_gpu),
		"draw_calls": _stats(_samples_draw),
		"nodes": _stats(_samples_nodes),
	}
	print("BENCH ", JSON.stringify(out))


static func _stats(a: PackedFloat32Array) -> Dictionary:
	if a.is_empty():
		return {}
	var s := Array(a)
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	return {"mean": snappedf(sum / s.size(), 0.001), "p95": snappedf(s[int(s.size() * 0.95)], 0.001), "max": snappedf(s[-1], 0.001)}
