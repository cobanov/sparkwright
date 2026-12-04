extends Node3D
## A tiny shooting gallery that uses only the public runtime API:
## a turret fires bolts (muzzle_flash + attached projectile_trail), bolts hit
## targets (hit_spark), every fourth hit blows the target up (explosion), and a
## training dummy is slashed now and then (melee_slash).
##
## Run:  godot --path examples res://demo/demo.tscn
## Capture screenshots and quit (used to check the demo in CI or by agents):
##       godot --path examples res://demo/demo.tscn -- --capture /abs/dir

const BOLT_SPEED := 14.0
const FIRE_INTERVAL := 0.35

var _turret: Node3D
var _muzzle: Node3D
var _targets: Array[Node3D] = []
var _bolts: Array[Dictionary] = []
var _fire_timer := 0.0
var _slash_timer := 0.6
var _hits := 0
var _dummy: Node3D
var _capture_dir := ""
var _capture_times := [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	var args := OS.get_cmdline_user_args()
	var ci := args.find("--capture")
	if ci >= 0 and ci + 1 < args.size():
		_capture_dir = args[ci + 1]
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		Engine.max_fps = 60
	_build_world()
	Sparkwright.prewarm([&"muzzle_flash", &"hit_spark", &"projectile_trail", &"explosion", &"melee_slash"], 4)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15171c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("50586a")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.6
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 6, 11)
	cam.look_at_from_position(cam.position, Vector3(0, 0.5, 0))
	cam.fov = 55
	add_child(cam)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("2a2e36")
	ground.material_override = gm
	add_child(ground)

	_turret = _box(Vector3(0.8, 0.6, 0.8), Color("6a7280"))
	_turret.position = Vector3(-6, 0.3, 2)
	add_child(_turret)
	var barrel := _box(Vector3(0.2, 0.2, 1.0), Color("3a3f48"))
	barrel.position = Vector3(0, 0.25, -0.6)
	_turret.add_child(barrel)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.25, -1.15)
	_turret.add_child(_muzzle)

	for i in 3:
		var t := _box(Vector3(0.7, 1.4, 0.2), Color("b0453a"))
		t.position = Vector3(3.0 + i * 1.6, 0.7, -2.0 + i * 1.5)
		add_child(t)
		_targets.append(t)

	_dummy = _box(Vector3(0.5, 1.8, 0.5), Color("8a7a5a"))
	_dummy.position = Vector3(-1.5, 0.9, -3)
	add_child(_dummy)


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	return mi


func _process(delta: float) -> void:
	_time += delta
	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = FIRE_INTERVAL
		_fire()
	_slash_timer -= delta
	if _slash_timer <= 0.0:
		_slash_timer = 1.2
		var x := _dummy.global_transform.translated_local(Vector3(0, -0.9, 0.7))
		Sparkwright.spawn(&"melee_slash", x, {"tint": Color("a0e0ff")})
	_move_bolts(delta)
	_capture()


func _fire() -> void:
	var target := _targets[_rng.randi() % _targets.size()]
	if not target.visible:
		return
	_turret.look_at(Vector3(target.global_position.x, _turret.global_position.y, target.global_position.z))
	Sparkwright.spawn_attached(&"muzzle_flash", _muzzle)
	var bolt := Node3D.new()
	add_child(bolt)
	bolt.global_position = _muzzle.global_position
	var trail := Sparkwright.spawn_attached(&"projectile_trail", bolt, {"tint": Color("60d0ff")})
	_bolts.append({"node": bolt, "trail": trail, "target": target})


func _move_bolts(delta: float) -> void:
	for b in _bolts.duplicate():
		var bolt: Node3D = b.node
		var target: Node3D = b.target
		var to := target.global_position - bolt.global_position
		var step := BOLT_SPEED * delta
		if to.length() <= step:
			_bolts.erase(b)
			_hit(target, bolt.global_position, -to.normalized())
			# Soft stop: the trail stops emitting and its particles fade in place,
			# then the effect returns to the pool. Detach it first so it outlives the bolt.
			var trail = b.trail
			if trail and is_instance_valid(trail):
				var xf: Transform3D = trail.global_transform
				trail.reparent(self)
				trail.global_transform = xf
				trail.stop(Sparkwright.STOP_SOFT)
			bolt.queue_free()
		else:
			bolt.global_position += to.normalized() * step


func _hit(target: Node3D, point: Vector3, normal: Vector3) -> void:
	_hits += 1
	# hit_spark sprays along its local +Y: point +Y along the surface normal.
	var side := normal.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	var xf := Transform3D(Basis(side.normalized(), normal, side.cross(normal).normalized()), point)
	Sparkwright.spawn(&"hit_spark", xf, {"tint": Color("ffb040")})
	if _hits % 4 == 0:
		Sparkwright.spawn(&"explosion", Transform3D(Basis(), Vector3(target.global_position.x, 0, target.global_position.z)))
		target.visible = false
		get_tree().create_timer(1.5).timeout.connect(func(): target.visible = true)


func _capture() -> void:
	if _capture_dir == "" or _capture_times.is_empty():
		return
	if _time >= _capture_times[0]:
		var t: float = _capture_times.pop_front()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_capture_dir.path_join("demo_%04d.png" % int(t * 1000)))
		if _capture_times.is_empty():
			var f := FileAccess.open(_capture_dir.path_join("stats.json"), FileAccess.WRITE)
			f.store_string(JSON.stringify({"hits": _hits, "live": Sparkwright.live_count(), "pooled": Sparkwright.pooled_count()}))
			f.close()
			get_tree().quit()
