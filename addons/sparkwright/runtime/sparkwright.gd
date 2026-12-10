extends Node
## The `Sparkwright` autoload: spawn, pool, budget and quality for compiled effects.
##   var fx := Sparkwright.spawn(&"hit_spark_small", global_transform, {tint = Color.CYAN})
##   fx.stop(Sparkwright.STOP_SOFT)
##   Sparkwright.spawn_attached(&"muzzle_flash", $Muzzle)
##   Sparkwright.prewarm([&"hit_spark_small"])
##   Sparkwright.set_budget(200, Sparkwright.QUALITY_HIGH)
## Effects are found by file name: res://**/hit_spark_small.vfx has id hit_spark_small.

const STOP_SOFT := SwEffect.StopMode.SOFT
const STOP_HARD := SwEffect.StopMode.HARD
const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2
const QUALITY_RATIO := [0.35, 0.65, 1.0]
const SETTING_PATHS := "sparkwright/runtime/effect_paths"

var max_live_effects := 256
var max_pool_per_effect := 32
var quality := QUALITY_HIGH

var _paths := {}
var _scenes := {}
var _scanned := false
var _pools := {}
var _live: Array[SwEffect] = []
var _live_root: Node3D
var _pool_root: Node
var _shared := {}           # effect id -> SwEffect hosting the shared emitters
var _not_shared := {}       # effect ids known to be pooled
var _rng := RandomNumberGenerator.new()

## Bursts each shared emitter can hold at once (its particle budget is count * slots).
const SHARED_SLOTS := 48


func _ready() -> void:
	_live_root = Node3D.new()
	_live_root.name = "Live"
	add_child(_live_root)
	_pool_root = Node.new()
	_pool_root.name = "Pool"
	_pool_root.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_pool_root)


## Maps an effect id to a .vfx path, a compiled .scn/.tscn path or a PackedScene.
## Imported .vfx files are found automatically; register is for everything else.
func register(id: StringName, source: Variant) -> void:
	_paths[id] = source
	_scenes.erase(id)
	_not_shared.erase(id)
	if _shared.has(id):
		var old_shared: Node = _shared[id]
		if is_instance_valid(old_shared):
			old_shared.queue_free()
		_shared.erase(id)
	if _pools.has(id):
		for fx in _pools[id]:
			if is_instance_valid(fx):
				fx.queue_free()
		_pools.erase(id)


## Frees all pooled (idle) effect instances and clears the particle variant cache.
func clear_pools() -> void:
	for id in _pools:
		for fx in _pools[id]:
			if is_instance_valid(fx):
				fx.queue_free()
	_pools.clear()
	SwEffect.clear_variant_cache()


func has_effect(id: StringName) -> bool:
	var src = _path_for(id)
	return src is PackedScene or String(src) != ""


## Emitted when a `cue` layer of any live effect fires.
signal effect_cue(fx: SwEffect, name: StringName, data: Dictionary)
## Emitted by `shake` layers; SwCameraShake nodes listen to it.
signal shake_requested(origin: Vector3, strength: float, duration: float, frequency: float, radius: float)

## Spawns an effect at `xform` (world space). Returns null if the effect is unknown or
## the budget refused it. Effects with `"instancing": "shared"` also return null: the
## spawn feeds a shared emitter and has no node of its own.
func spawn(id: StringName, xform: Transform3D = Transform3D.IDENTITY, params: Dictionary = {}) -> SwEffect:
	if _shared.has(id):
		_emit_shared(_shared[id], xform)
		return null
	if not _not_shared.has(id):
		var host := _shared_host(id)
		if host:
			_emit_shared(host, xform)
			return null
		if not _not_shared.has(id):
			return null
	var fx := _take(id)
	if fx == null:
		return null
	_live_root.add_child(fx)
	fx.global_transform = xform
	_start(fx, params)
	return fx


## Spawns an effect as a child of `node`, following it. If `node` is freed while the
## effect plays, the effect is freed with it.
func spawn_attached(id: StringName, node: Node3D, params: Dictionary = {}, offset: Transform3D = Transform3D.IDENTITY) -> SwEffect:
	if _shared.has(id):
		_emit_shared(_shared[id], node.global_transform * offset)
		return null
	if not _not_shared.has(id):
		var host := _shared_host(id)
		if host:
			_emit_shared(host, node.global_transform * offset)
			return null
		if not _not_shared.has(id):
			return null
	var fx := _take(id)
	if fx == null:
		return null
	node.add_child(fx)
	fx.transform = offset
	_start(fx, params)
	return fx


## Loads effects, fills their pools and draws each once so shaders compile at level
## load instead of on first spawn. Suppresses cue/shake events while prewarming.
func prewarm(ids: Array, count: int = 1) -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	for id in ids:
		if _shared_host(StringName(id)):
			continue
		var list: Array = _pools.get(StringName(id), [])
		var made: Array[SwEffect] = []
		for i in maxi(count - list.size(), 0):
			var fx := _instantiate(StringName(id))
			if fx == null:
				break
			made.append(fx)
		for fx in made:
			fx._suppress_events = true
			_live_root.add_child(fx)
			if cam:
				fx.global_transform = cam.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, 0, -2))
			fx.play()
		if not made.is_empty():
			await get_tree().process_frame
			await get_tree().process_frame
		for fx in made:
			if not is_instance_valid(fx):
				continue
			fx.stop(STOP_HARD)
			fx._suppress_events = false
			fx.transform = Transform3D.IDENTITY
			_release(fx)


func set_budget(max_live: int = 256, quality_level: int = QUALITY_HIGH) -> void:
	max_live_effects = maxi(1, max_live)
	quality = clampi(quality_level, QUALITY_LOW, QUALITY_HIGH)
	for fx in _live:
		fx.amount_ratio = QUALITY_RATIO[quality]
		fx.quality = quality


func live_count() -> int:
	return _live.size()


func pooled_count(id: StringName = &"") -> int:
	if id != &"":
		return _pools.get(id, []).size()
	var n := 0
	for k in _pools:
		n += _pools[k].size()
	return n


## Stops every live effect.
func stop_all(mode: int = STOP_HARD) -> void:
	for fx in _live.duplicate():
		fx.stop(mode)


func _take(id: StringName) -> SwEffect:
	var list: Array = _pools.get(id, [])
	var fx: SwEffect = null
	while not list.is_empty() and fx == null:
		var cand = list.pop_back()
		if is_instance_valid(cand):
			fx = cand
	if fx == null:
		fx = _instantiate(id)
		if fx == null:
			return null
	else:
		_pool_root.remove_child(fx)
	if not _admit(fx):
		_release(fx)
		return null
	return fx


func _instantiate(id: StringName) -> SwEffect:
	var scene := _scene_for(id)
	if scene == null:
		return null
	var fx := scene.instantiate() as SwEffect
	if fx == null:
		push_error("Sparkwright: effect '%s' is not a compiled Sparkwright effect" % id)
		return null
	fx.autoplay = false
	fx.runtime = self
	fx.finished.connect(_on_finished.bind(fx))
	fx.tree_exiting.connect(_on_exiting.bind(fx))
	return fx


## Budget: refuse or evict by priority, oldest first among equals.
func _admit(fx: SwEffect) -> bool:
	if _live.size() < max_live_effects:
		return true
	var victim: SwEffect = null
	for other in _live:
		if other.priority <= fx.priority and (victim == null or other.priority < victim.priority):
			victim = other
	if victim == null:
		return false
	victim.stop(STOP_HARD)
	return true


func _start(fx: SwEffect, params: Dictionary) -> void:
	_live.append(fx)
	fx.quality = quality
	fx.amount_ratio = QUALITY_RATIO[quality]
	fx.play(params)


func _on_finished(fx: SwEffect) -> void:
	_live.erase(fx)
	if is_instance_valid(fx) and not fx.is_queued_for_deletion():
		_release.call_deferred(fx)


func _release(fx: SwEffect) -> void:
	if not is_instance_valid(fx) or fx.is_playing():
		return
	_live.erase(fx)
	if fx.get_parent() == _pool_root:
		return
	if fx.get_parent():
		fx.get_parent().remove_child(fx)
	var list: Array = _pools.get(fx.effect_id, [])
	if list.size() >= max_pool_per_effect:
		fx.queue_free()
		return
	fx.visible = false
	fx.speed_scale = 1.0
	_pool_root.add_child(fx)
	list.append(fx)
	_pools[fx.effect_id] = list


func _on_exiting(fx: SwEffect) -> void:
	# Freed together with an attached parent: forget it.
	if fx.get_parent() and fx.get_parent().is_queued_for_deletion():
		_live.erase(fx)


func _scene_for(id: StringName) -> PackedScene:
	if _scenes.has(id):
		return _scenes[id]
	var src = _path_for(id)
	if src is PackedScene:
		_scenes[id] = src
		return src
	var path := String(src)
	if path == "":
		push_error("Sparkwright: unknown effect '%s'. Known: %s" % [id, ", ".join(_known_ids())])
		return null
	var scene: PackedScene = null
	if path.get_extension() == "vfx" and not ResourceLoader.exists(path):
		# Not imported (absolute path, tool, test): compile from source.
		var r := SwCompiler.load_vfx(path)
		if r.has("error"):
			push_error("Sparkwright: %s" % r.error)
			return null
		scene = r.scene
	else:
		scene = load(path) as PackedScene
	if scene == null:
		push_error("Sparkwright: %s did not load as a scene" % path)
		return null
	_scenes[id] = scene
	return scene


func _path_for(id: StringName) -> Variant:
	if _paths.has(id):
		return _paths[id]
	if not _scanned:
		_scan()
	return _paths.get(id, "")


func _known_ids() -> Array:
	if not _scanned:
		_scan()
	var ids := _paths.keys().map(func(k): return String(k))
	ids.sort()
	return ids


func _scan() -> void:
	_scanned = true
	var roots: PackedStringArray = ProjectSettings.get_setting(SETTING_PATHS, PackedStringArray(["res://"]))
	for r in roots:
		_scan_dir(r)


func _scan_dir(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		# Exported games list foo.vfx.import / foo.vfx.remap instead of foo.vfx.
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.get_extension() == "vfx":
			var id := StringName(name.get_basename())
			var full := dir_path.path_join(name)
			if not _paths.has(id):
				_paths[id] = full
			elif String(_paths[id]) != full:
				push_warning("Sparkwright: duplicate effect id '%s' at %s (keeping %s)" % [id, full, _paths[id]])
	for d in dir.get_directories():
		if d.begins_with(".") or (dir_path == "res://" and d == "addons"):
			continue
		_scan_dir(dir_path.path_join(d))


## Shakes every SwCameraShake in range (and emits shake_requested for your own
## cameras). `shake` layers call this; gameplay code may too.
func request_shake(origin: Vector3, strength: float, duration: float, frequency: float = 18.0, radius: float = 15.0) -> void:
	for n in get_tree().get_nodes_in_group(SwCameraShake.GROUP):
		n.add_shake(origin, strength, duration, frequency, radius)
	shake_requested.emit(origin, strength, duration, frequency, radius)


func _relay_cue(fx: SwEffect, name: StringName, data: Dictionary) -> void:
	effect_cue.emit(fx, name, data)


# ------------------------------------------------------------------ shared instancing

## The host of a shared effect, or null for pooled effects. The host is one instance
## of the compiled scene whose particle layers never play their timeline: spawns push
## particles into them with emit_particle() (ADR 0004, spike d).
func _shared_host(id: StringName) -> SwEffect:
	if _not_shared.has(id):
		return null
	if _shared.has(id):
		return _shared[id]
	var fx := _instantiate(id)
	if fx == null:
		return null
	if fx.instancing != "shared":
		_not_shared[id] = true
		fx.visible = false
		_pool_root.add_child(fx)
		var list: Array = _pools.get(id, [])
		list.append(fx)
		_pools[id] = list
		return null
	fx.name = "shared_%s" % id
	_live_root.add_child(fx)
	fx.global_transform = Transform3D.IDENTITY
	fx.visible = true
	fx.quality = quality
	for spec in fx.shared_emit:
		var p := fx.get_node_or_null(NodePath(spec.path)) as GPUParticles3D
		if p == null:
			continue
		p.transform = Transform3D.IDENTITY
		p.local_coords = false
		p.one_shot = false
		p.explosiveness = 0.0
		p.amount = clampi(int(spec.count) * SHARED_SLOTS, 1, 16384)
		p.visibility_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		p.emitting = false
	_shared[id] = fx
	return fx


func _emit_shared(fx: SwEffect, xform: Transform3D) -> void:
	var ratio: float = QUALITY_RATIO[quality]
	for spec in fx.shared_emit:
		var p := fx.get_node_or_null(NodePath(spec.path)) as GPUParticles3D
		if p == null or int(fx.layer_quality.get(String(spec.path), 0)) > quality:
			continue
		var basis: Basis = xform.basis * Basis(spec.basis)
		var origin: Vector3 = xform * Vector3(spec.origin)
		var to_dir := SwShared.basis_along(Vector3(spec.direction))
		var n := maxi(1, roundi(int(spec.count) * ratio))
		for i in n:
			var d := basis * (to_dir * SwShared.cone(_rng, float(spec.spread)))
			var speed := _rng.randf_range(float(spec.speed[0]), float(spec.speed[1]))
			var pos := origin + basis * SwShared.shape_point(_rng, spec.shape)
			p.emit_particle(Transform3D(Basis(), pos), d.normalized() * speed, Color.WHITE, Color(),
				GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)
