@tool
class_name SwEffect
extends Node3D
## Root script of every compiled effect. Plays the generated `play` animation,
## applies parameters through the binding table, and reports `finished`.
## Values below are written by the compiler; do not edit them by hand.

signal finished
## A `cue` layer fired. `name` and `data` come from the layer.
signal cue(name: StringName, data: Dictionary)

enum StopMode { SOFT, HARD }

const SOFT_FADE := 0.15
const MAX_VARIANT_CACHE := 256

@export var effect_id: StringName
@export var duration := 1.0
@export var loop := false
## Seconds after play() at which a one-shot effect is completely done.
@export var finish_time := 1.0
## Longest particle lifetime: how long a soft stop waits for particles to die.
@export var drain_time := 0.0
@export var bounds_radius := 1.5
@export var priority := 50
## The file's `importance` tier ("" when unset) and number of layers, kept for tools
## and debug overlays.
@export var importance := ""
@export var layer_count := 0
@export var param_specs: Dictionary = {}
@export var bindings: Array[Dictionary] = []
@export var format_version := 0
@export var compiler_version := 0
## cue layers: id -> {name, data}. shake layers: id -> {strength, radius, frequency, duration}.
@export var cues: Dictionary = {}
@export var shakes: Dictionary = {}
## Layer name -> lowest quality level (0 low, 1 medium, 2 high) that shows it.
@export var layer_quality: Dictionary = {}
## "pooled" or "shared" (see the runtime); shared_emit describes each particles
## layer for emit_particle(): {path, count, direction, spread, speed, shape, basis, origin}.
@export var instancing := "pooled"
@export var shared_emit: Array[Dictionary] = []
## The runtime that spawned this effect (set by Sparkwright); cue and shake layers
## report to it. Effects placed in a scene by hand use the Sparkwright autoload.
var runtime: Node
## Play automatically when added to the tree (off for pooled instances).
@export var autoplay := true
## Draw new particle seeds on every play() so repeated spawns differ. The render
## service turns this off; the compiled seeds then make frames reproducible.
@export var vary_seed := true

## Quality multiplier for particle counts, set by the runtime (0-1).
var amount_ratio := 1.0:
	set(v):
		amount_ratio = clampf(v, 0.0, 1.0)
		for p in _particles:
			p.amount_ratio = 0.0 if _quality_hidden(p) else amount_ratio

## Playback speed multiplier (0.0 pauses, < 1.0 slow-mo / hitstop, > 1.0 fast-forward).
@export var speed_scale := 1.0:
	set(v):
		speed_scale = maxf(v, 0.0)
		if _player:
			_player.speed_scale = speed_scale
		for p in _particles:
			p.speed_scale = speed_scale
		for tr in _trails:
			tr.speed_scale = speed_scale

## Runtime quality level (0 low, 1 medium, 2 high): layers with a higher
## `min_quality` are hidden.
var quality := 2:
	set(v):
		quality = clampi(v, 0, 2)
		if is_inside_tree() or not _particles.is_empty():
			_apply_quality()

var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _playing := false
var _stopping := false
var _suppress_events := false
var _stop_time := 0.0
var _params := {}
var _particles: Array[GPUParticles3D] = []
var _meshes: Array[MeshInstance3D] = []
var _lights: Array[Light3D] = []
var _trails: Array[SwTrail] = []
var _fired := {}
var _decals: Array[Decal] = []
var _initial := {}
var _player: AnimationPlayer
var _fade: Tween
var _original_pm := {}

static var _variant_cache := {}
static var _variant_order: Array[String] = []


## Clears the shared particle-material variant cache (e.g. on level unload).
static func clear_variant_cache() -> void:
	_variant_cache.clear()
	_variant_order.clear()


func _ready() -> void:
	_player = get_node_or_null("AnimationPlayer")
	_collect(self)
	for m in _meshes:
		_initial[m] = m.get_instance_shader_parameter("sw_alpha")
	for l in _lights:
		_initial[l] = l.light_energy
	for d in _decals:
		_initial[d] = d.modulate.a
	_apply_quality()
	set_process(false)
	if autoplay and not Engine.is_editor_hint():
		play()


func is_playing() -> bool:
	return _playing


func is_stopping() -> bool:
	return _stopping


## Seconds since play().
func get_time() -> float:
	return _time


## Starts (or restarts) the effect. `params` overrides declared parameter defaults;
## any previously overridden parameter not present in `params` resets to its default.
func play(params: Dictionary = {}) -> void:
	if _fade:
		_fade.kill()
		_fade = null
	# Reset stale overrides from a previous pooled spawn before applying new ones.
	var prev_keys := _params.keys()
	for name in prev_keys:
		if not params.has(name) and not params.has(StringName(name)):
			var spec: Dictionary = param_specs.get(String(name), {})
			if not spec.is_empty():
				var def: Variant = Color.html(spec.default) if spec.type == "color" else float(spec.default)
				_params.erase(String(name))
				for b in bindings:
					if b.param == String(name):
						_apply(b, def)
	for name in params:
		set_param(name, params[name])
	visible = true
	for m in _meshes:
		m.set_instance_shader_parameter("sw_alpha", 1.0 if _initial.get(m) == null else _initial[m])
	for l in _lights:
		l.light_energy = _initial[l]
	for d in _decals:
		d.modulate.a = _initial[d]
	for tr in _trails:
		tr.speed_scale = speed_scale
		tr.reset()
	for p in _particles:
		# restart() draws a new random seed unless keep_seed is true (Godot 4.4+):
		# keep it when the emitter is pinned (render service, golden tests), vary it
		# per spawn otherwise so repeated hits do not look identical.
		p.speed_scale = speed_scale
		if vary_seed:
			p.seed = _rng.randi()
		p.restart(true)
		p.emitting = false
	_time = 0.0
	_playing = true
	_stopping = false
	if _player and _player.has_animation(&"play"):
		_player.speed_scale = speed_scale
		_player.play(&"play")
		_player.seek(0.0, true)
	set_process(true)


## Retargets a `beam` layer at runtime (in the layer's local space, or world space when
## `world_space` is true). Safe to call every frame alongside `animate.width`.
func set_beam(layer_id: StringName, from: Vector3, to: Vector3, world_space: bool = false) -> void:
	var pivot := get_node_or_null(NodePath(String(layer_id))) as Node3D
	if pivot == null:
		return
	var axis := pivot.get_node_or_null("axis") as Node3D
	var mi := pivot.get_node_or_null("axis/mesh") as MeshInstance3D
	if axis == null or mi == null:
		return
	var a := pivot.to_local(from) if world_space and pivot.is_inside_tree() else from
	var b := pivot.to_local(to) if world_space and pivot.is_inside_tree() else to
	var delta := b - a
	axis.position = a
	axis.basis = SwShared.basis_along(delta)
	mi.scale.y = maxf(delta.length(), 0.001)


## SOFT: stop emitting, fade meshes and lights, let living particles finish.
## HARD: hide everything and finish now.
func stop(mode: StopMode = StopMode.SOFT) -> void:
	if not _playing:
		return
	if mode == StopMode.HARD:
		if _player:
			_player.stop()
		for p in _particles:
			p.emitting = false
		for tr in _trails:
			tr.emitting = false
			tr.reset()
		visible = false
		_finish()
		return
	if _stopping:
		return
	_stopping = true
	_stop_time = _time
	if _player:
		_player.pause()
	for p in _particles:
		p.emitting = false
	if not (_meshes.is_empty() and _lights.is_empty() and _decals.is_empty()):
		_fade = create_tween().set_parallel(true)
		for m in _meshes:
			_fade.tween_property(m, "instance_shader_parameters/sw_alpha", 0.0, SOFT_FADE)
		for l in _lights:
			_fade.tween_property(l, "light_energy", 0.0, SOFT_FADE)
		for d in _decals:
			_fade.tween_property(d, "modulate:a", 0.0, SOFT_FADE)
	for tr in _trails:
		tr.emitting = false


## Sets a declared parameter. Colors accept Color or hex strings.
func set_param(name: StringName, value: Variant) -> void:
	var spec: Dictionary = param_specs.get(String(name), {})
	if spec.is_empty():
		push_warning("Sparkwright: effect '%s' has no parameter '%s' (declared: %s)" % [effect_id, name, ", ".join(param_specs.keys())])
		return
	if spec.type == "color":
		value = Color.html(value) if value is String else value
		if not value is Color:
			push_warning("Sparkwright: parameter '%s' of '%s' needs a Color" % [name, effect_id])
			return
	else:
		value = clampf(float(value), float(spec.get("min", -INF)), float(spec.get("max", INF)))
	_params[String(name)] = value
	for b in bindings:
		if b.param == String(name):
			_apply(b, value)


func get_param(name: StringName) -> Variant:
	if _params.has(String(name)):
		return _params[String(name)]
	var spec: Dictionary = param_specs.get(String(name), {})
	if spec.is_empty():
		return null
	return Color.html(spec.default) if spec.type == "color" else float(spec.default)


func _process(delta: float) -> void:
	_time += delta * speed_scale
	if _stopping:
		if _time - _stop_time >= maxf(drain_time, SOFT_FADE):
			_finish()
	elif not loop and _time >= finish_time:
		_finish()


func _finish() -> void:
	_playing = false
	_stopping = false
	set_process(false)
	finished.emit()


func _apply(b: Dictionary, value: Variant) -> void:
	var node := get_node_or_null(NodePath(b.path))
	if node == null:
		return
	match b.kind:
		"instance_uniform":
			(node as GeometryInstance3D).set_instance_shader_parameter(b.target, value)
		"property":
			node.set(b.target, value)
		"modulate_rgb":
			var old_c: Color = node.get("modulate")
			node.set("modulate", Color(value.r, value.g, value.b, old_c.a))
		"process_color", "gradient":
			# Copy-on-write: instances with equal parameter values share one material.
			var p := node as GPUParticles3D
			if not _original_pm.has(p):
				_original_pm[p] = p.process_material
			var orig: ParticleProcessMaterial = _original_pm[p]
			var node_params := _params_for_node(b.path)
			if node_params.is_empty():
				p.process_material = orig
				return
			var key := "%d|%s|%s" % [orig.get_instance_id(), b.path, var_to_str(node_params)]
			if not _variant_cache.has(key):
				if _variant_order.size() >= MAX_VARIANT_CACHE:
					var oldest: String = _variant_order.pop_front()
					_variant_cache.erase(oldest)
				var pm := orig.duplicate() as ParticleProcessMaterial
				for b2 in bindings:
					if b2.path == b.path and b2.param in _params:
						_apply_pm(pm, b2, _params[b2.param])
				_variant_cache[key] = pm
				_variant_order.append(key)
			p.process_material = _variant_cache[key]


func _apply_pm(pm: ParticleProcessMaterial, b: Dictionary, value: Variant) -> void:
	if b.kind == "process_color":
		pm.color = value
	elif b.kind == "gradient" and pm.color_ramp is GradientTexture1D:
		var gt := (pm.color_ramp as GradientTexture1D).duplicate() as GradientTexture1D
		gt.gradient = gt.gradient.duplicate()
		var old := gt.gradient.get_color(int(b.target))
		gt.gradient.set_color(int(b.target), Color(value.r, value.g, value.b, old.a))
		pm.color_ramp = gt


func _params_for_node(path: String) -> Dictionary:
	var out := {}
	for b in bindings:
		if b.path == path and _params.has(b.param):
			out[b.param] = _params[b.param]
	return out


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is GPUParticles3D:
			_particles.append(c)
		elif c is SwTrail:
			_trails.append(c)
		elif c is Decal:
			_decals.append(c)
		elif c is MeshInstance3D:
			_meshes.append(c)
		elif c is Light3D:
			_lights.append(c)
		_collect(c)


## Called by the timeline for cue and shake layers starting at the same time.
func _sw_event(ids: Array) -> void:
	if Engine.is_editor_hint() or _suppress_events:
		return
	var sw := runtime if is_instance_valid(runtime) else get_node_or_null(^"/root/Sparkwright")
	var frame := Engine.get_process_frames()
	for id in ids:
		if int(layer_quality.get(String(id), 0)) > quality:
			continue
		# play() seeks to 0 right after starting, which calls time-0 keys twice.
		if _fired.get(id, -1) == frame:
			continue
		_fired[id] = frame
		var n := get_node_or_null(NodePath(String(id))) as Node3D
		if cues.has(id):
			var c: Dictionary = cues[id]
			cue.emit(StringName(c.name), c.data)
			if sw and sw.has_method("_relay_cue"):
				sw._relay_cue(self, StringName(c.name), c.data)
			if n is AudioStreamPlayer3D and (n as AudioStreamPlayer3D).stream:
				(n as AudioStreamPlayer3D).play()
		if shakes.has(id) and sw and sw.has_method("request_shake"):
			var s: Dictionary = shakes[id]
			sw.request_shake(n.global_position if n else global_position, s.strength, s.duration, s.frequency, s.radius)


func _quality_hidden(n: Node) -> bool:
	var layer := n
	while layer and layer.get_parent() != self:
		layer = layer.get_parent()
	return layer != null and int(layer_quality.get(String(layer.name), 0)) > quality


func _apply_quality() -> void:
	if layer_quality.is_empty():
		return
	for c in get_children():
		if c is Node3D and layer_quality.has(String(c.name)):
			_show_layer(c, int(layer_quality[String(c.name)]) <= quality)
	amount_ratio = amount_ratio


## Not through `visible`: the timeline owns it. Render layers 0 hide geometry from
## every camera; a light with an empty cull mask lights nothing.
func _show_layer(n: Node, on: bool) -> void:
	if n is Light3D:
		(n as Light3D).light_cull_mask = 0xFFFFF if on else 0
	elif n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 if on else 0
	for c in n.get_children():
		_show_layer(c, on)
