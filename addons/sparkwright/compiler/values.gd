@tool
class_name SwValues
extends RefCounted
## Helpers to read format values: scalars, colors, parameter references, vectors.


static func is_param(v: Variant) -> bool:
	return v is String and v.begins_with("$")


static func param_name(v: String) -> String:
	return v.substr(1)


## [min, max] of a scalar (number or {min, max}).
static func range_of(v: Variant, fallback: float = 0.0) -> Vector2:
	if v == null:
		return Vector2(fallback, fallback)
	if v is Dictionary:
		return Vector2(float(v.min), float(v.max))
	return Vector2(float(v), float(v))


static func vec3(v: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(v[0], v[1], v[2])
	return fallback


static func hex(v: String) -> Color:
	return Color.html(v)


## Resolves a color value (hex or $param) to a Color using parameter defaults.
static func color(v: Variant, params: Dictionary, fallback: Color = Color.WHITE) -> Color:
	if v == null:
		return fallback
	if is_param(v):
		var p: Dictionary = params.get(param_name(v), {})
		var d = p.get("default", "#ffffff")
		return Color.html(d) if d is String else fallback
	return Color.html(v)


## Resolves a number or $param to a float using parameter defaults.
static func number(v: Variant, params: Dictionary, fallback: float = 0.0) -> float:
	if v == null:
		return fallback
	if is_param(v):
		var p: Dictionary = params.get(param_name(v), {})
		var d = p.get("default", fallback)
		return float(d) if (typeof(d) == TYPE_FLOAT or typeof(d) == TYPE_INT) else fallback
	return float(v)


## Godot per-key transition value for a named ease (see @GlobalScope.ease()).
static func transition(ease_name: String) -> float:
	match ease_name:
		"in_quad": return 2.0
		"out_quad": return 0.5
		"in_out_quad": return -2.0
		"in_cubic": return 3.0
		"out_cubic": return 1.0 / 3.0
		"in_out_cubic": return -3.0
		"in_expo": return 6.0
		"out_expo": return 1.0 / 6.0
		"in_out_expo": return -6.0
	return 1.0


static func stable_seed(text: String) -> int:
	return text.hash() & 0x7fffffff
