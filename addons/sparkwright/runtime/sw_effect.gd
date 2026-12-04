@tool
class_name SwEffect
extends Node3D
## Root script of every compiled effect. Plays the generated `play` animation,
## applies parameters through the binding table, and reports `finished`.
## Values below are written by the compiler; do not edit them by hand.

signal finished

enum StopMode { SOFT, HARD }

const SOFT_FADE := 0.15

@export var effect_id: StringName
@export var duration := 1.0
@export var loop := false
## Seconds after play() at which a one-shot effect is completely done.
@export var finish_time := 1.0
## Longest particle lifetime: how long a soft stop waits for particles to die.
@export var drain_time := 0.0
@export var bounds_radius := 1.5
@export var priority := 50
@export var param_specs: Dictionary = {}
@export var bindings: Array[Dictionary] = []
@export var format_version := 0
@export var compiler_version := 0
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
			p.amount_ratio = amount_ratio

var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _playing := false
var _stopping := false
var _stop_time := 0.0
var _params := {}
var _particles: Array[GPUParticles3D] = []
var _meshes: Array[MeshInstance3D] = []
var _lights: Array[Light3D] = []
var _initial := {}
var _player: AnimationPlayer
var _fade: Tween
var _original_pm := {}

static var _variant_cache := {}


func _ready() -> void:
	_player = get_node_or_null("AnimationPlayer")
	_collect(self)
	for m in _meshes:
		_initial[m] = m.get_instance_shader_parameter("sw_alpha")
	for l in _lights:
		_initial[l] = l.light_energy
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


## Starts (or restarts) the effect. `params` overrides declared parameter defaults.
func play(params: Dictionary = {}) -> void:
	if _fade:
		_fade.kill()
		_fade = null
	for name in params:
		set_param(name, params[name])
	visible = true
	for m in _meshes:
		m.set_instance_shader_parameter("sw_alpha", 1.0 if _initial.get(m) == null else _initial[m])
	for l in _lights:
		l.light_energy = _initial[l]
	for p in _particles:
		# restart() draws a new random seed unless keep_seed is true (Godot 4.4+):
		# keep it when the emitter is pinned (render service, golden tests), vary it
		# per spawn otherwise so repeated hits do not look identical.
		if vary_seed:
			p.seed = _rng.randi()
		p.restart(true)
		p.emitting = false
	_time = 0.0
	_playing = true
	_stopping = false
	if _player and _player.has_animation(&"play"):
		_player.play(&"play")
		_player.seek(0.0, true)
	set_process(true)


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
	_fade = create_tween().set_parallel(true)
	for m in _meshes:
		_fade.tween_property(m, "instance_shader_parameters/sw_alpha", 0.0, SOFT_FADE)
	for l in _lights:
		_fade.tween_property(l, "light_energy", 0.0, SOFT_FADE)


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
	_time += delta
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
		"process_color", "gradient":
			# Copy-on-write: instances with equal parameter values share one material.
			var p := node as GPUParticles3D
			if not _original_pm.has(p):
				_original_pm[p] = p.process_material
			var key := "%s|%s|%s|%s" % [effect_id, b.path, b.kind, var_to_str(_params_for_node(b.path))]
			if not _variant_cache.has(key):
				var pm := (_original_pm[p] as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
				for b2 in bindings:
					if b2.path == b.path and b2.param in _params:
						_apply_pm(pm, b2, _params[b2.param])
				_variant_cache[key] = pm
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
		elif c is MeshInstance3D:
			_meshes.append(c)
		elif c is Light3D:
			_lights.append(c)
		_collect(c)
