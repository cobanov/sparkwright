@tool
class_name SwTrail
extends MeshInstance3D
## Ribbon trail for `trail` layers. Records the parent's global position every frame
## while `emitting`, drops points older than `lifetime`, and rebuilds a triangle strip
## in world space (top_level). UV.x runs from head (0) to tail (1); vertex alpha
## follows `alpha_curve`, width follows `width_curve`, both over the point's age.

@export var lifetime := 0.3
@export var width := 0.2
@export var width_curve: Curve
@export var alpha_curve: Curve
## true: the ribbon lies in the parent's local XZ plane; false: it faces the camera.
@export var flat := false
@export var max_points := 64
@export var emitting := true
@export var speed_scale := 1.0

var _pos := PackedVector3Array()
var _up := PackedVector3Array()
var _age := PackedFloat32Array()
var _im := ImmediateMesh.new()
var _has_surface := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _im


## Forgets the recorded path (the effect restarts).
func reset() -> void:
	_pos.clear()
	_up.clear()
	_age.clear()
	if _has_surface:
		_im.clear_surfaces()
		_has_surface = false


func point_count() -> int:
	return _pos.size()


func _process(delta: float) -> void:
	var head := get_parent() as Node3D
	if head == null:
		return
	var dt := delta * speed_scale
	var lt := maxf(lifetime, 0.001)
	if dt > 0.0:
		for i in _age.size():
			_age[i] += dt
		while _age.size() > 0 and _age[_age.size() - 1] > lt:
			_pos.remove_at(_pos.size() - 1)
			_up.remove_at(_up.size() - 1)
			_age.remove_at(_age.size() - 1)
	if emitting and dt > 0.0 and head.is_visible_in_tree():
		var p := head.global_position
		# Newest point first. Replace the head while it barely moves, so a resting
		# emitter does not pile up points.
		if _pos.size() > 1 and _pos[0].distance_squared_to(p) < 0.0004 and _age[1] < lt * 0.5:
			_pos[0] = p
			_age[0] = 0.0
		else:
			_pos.insert(0, p)
			_up.insert(0, head.global_basis.y.normalized())
			_age.insert(0, 0.0)
		if _pos.size() > max_points:
			_pos.resize(max_points)
			_up.resize(max_points)
			_age.resize(max_points)
	if _pos.size() >= 2 or _has_surface:
		_rebuild()


func _rebuild() -> void:
	if _has_surface:
		_im.clear_surfaces()
		_has_surface = false
	var n := _pos.size()
	if n < 2:
		return
	var lt := maxf(lifetime, 0.001)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_has_surface = true
	for i in n:
		var dir := (_pos[i] - _pos[mini(i + 1, n - 1)]) if i < n - 1 else (_pos[i - 1] - _pos[i])
		if dir.length_squared() < 0.0000001:
			dir = Vector3.FORWARD
		var side: Vector3
		if flat:
			side = dir.cross(_up[i])
		else:
			var to_cam := (cam.global_position - _pos[i]) if cam else Vector3.BACK
			side = dir.cross(to_cam)
		if side.length_squared() < 0.0000001:
			side = Vector3.RIGHT
		side = side.normalized()
		var u := clampf(_age[i] / lt, 0.0, 1.0)
		var w := width * (width_curve.sample(u) if width_curve else 1.0 - u) * 0.5
		var a := alpha_curve.sample(u) if alpha_curve else 1.0 - u
		_im.surface_set_color(Color(1, 1, 1, a))
		_im.surface_set_uv(Vector2(u, 0.0))
		_im.surface_add_vertex(_pos[i] + side * w)
		_im.surface_set_color(Color(1, 1, 1, a))
		_im.surface_set_uv(Vector2(u, 1.0))
		_im.surface_add_vertex(_pos[i] - side * w)
	_im.surface_end()
