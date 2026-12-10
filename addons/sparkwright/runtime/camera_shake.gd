class_name SwCameraShake
extends Node
## Add as a child of a Camera3D to make `shake` layers move it. Shakes add trauma
## that fades with distance (the layer's radius) and over the shake's duration; the
## camera moves through h_offset / v_offset, so your own camera code is untouched.

## Sparkwright.request_shake calls add_shake on every node in this group.
const GROUP := &"sw_camera_shake"

## Largest offset in meters at full trauma.
@export var max_offset := 0.25
## Multiplier for every shake this camera receives.
@export var sensitivity := 1.0

var _shakes: Array[Dictionary] = []
var _noise := FastNoiseLite.new()
var _t := 0.0
var _applied := Vector2.ZERO


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	add_to_group(GROUP)
	set_process(false)


## Starts a shake. Called for you by `shake` layers; call it yourself for gameplay
## shakes too.
func add_shake(origin: Vector3, strength: float, duration: float, frequency: float = 18.0, radius: float = 15.0) -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	var falloff := clampf(1.0 - cam.global_position.distance_to(origin) / maxf(radius, 0.001), 0.0, 1.0)
	var s := strength * falloff * sensitivity
	if s <= 0.0:
		return
	_shakes.append({"strength": s, "duration": maxf(duration, 0.01), "frequency": frequency, "age": 0.0})
	set_process(true)


## Current trauma, 0-1 (sum of active shakes, capped).
func trauma() -> float:
	var t := 0.0
	for s in _shakes:
		t += s.strength * pow(1.0 - s.age / s.duration, 2.0)
	return minf(t, 1.0)


func _process(delta: float) -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	# Remove only our previous shake delta so game camera offsets are preserved.
	cam.h_offset -= _applied.x
	cam.v_offset -= _applied.y
	_applied = Vector2.ZERO
	_t += delta
	var off := Vector2.ZERO
	for s in _shakes:
		s.age += delta
		var k: float = s.strength * pow(clampf(1.0 - s.age / s.duration, 0.0, 1.0), 2.0)
		off += Vector2(_noise.get_noise_2d(_t * s.frequency, 0.0), _noise.get_noise_2d(0.0, _t * s.frequency + 100.0)) * k
	_shakes = _shakes.filter(func(s): return s.age < s.duration)
	off = off.limit_length(1.0) * max_offset
	cam.h_offset += off.x
	cam.v_offset += off.y
	_applied = off
	if _shakes.is_empty():
		# One more frame cleanly zeros _applied, or clear right now if already negligible.
		if off.length_squared() < 1e-8:
			cam.h_offset -= _applied.x
			cam.v_offset -= _applied.y
			_applied = Vector2.ZERO
			set_process(false)
