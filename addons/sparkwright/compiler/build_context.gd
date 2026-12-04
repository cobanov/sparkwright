@tool
class_name SwBuildContext
extends RefCounted
## State shared by layer builders while compiling one effect.

var effect: Dictionary
var params: Dictionary
var root: Node3D
var anim: Animation
var bindings: Array[Dictionary] = []
var warnings: Array[String] = []
var errors: Array[String] = []
## Latest time (effect clock, seconds) at which anything is still visible.
var finish_time := 0.0
## Longest particle lifetime, used for soft-stop draining.
var max_lifetime := 0.0
var bounds_radius := 1.5
var duration := 1.0
var loop := false


func _init(data: Dictionary) -> void:
	effect = data
	params = data.get("params", {})
	duration = float(data.duration)
	loop = data.get("loop", false)
	bounds_radius = float(data.get("bounds_radius", 1.5))
	finish_time = duration
	anim = Animation.new()
	anim.length = duration
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE


## Records that `param` drives `target` on the node at `path` (relative to root).
## kind: "instance_uniform" (target = uniform name), "property" (target = property),
## "gradient" (target = stop index in the process material's color ramp),
## "process_color" (ParticleProcessMaterial.color).
func bind(param: String, node: Node, kind: String, target: Variant, extra: Dictionary = {}) -> void:
	# Builders bind before their node is parented, so paths are resolved later.
	var b := {"param": param, "_node": node, "kind": kind, "target": target}
	b.merge(extra)
	bindings.append(b)


## Replaces node references in bindings with paths relative to root.
func resolve_bindings() -> void:
	for b in bindings:
		if not b.has("_node"):
			continue
		var node: Node = b._node
		b.path = "." if node == root else String(root.get_path_to(node))
		b.erase("_node")


## Adds a value track. keys: [[time, value], ...] on the effect clock.
func track(node: Node, property: String, keys: Array, ease_name: String = "linear", discrete: bool = false) -> void:
	var path := NodePath("%s:%s" % [root.get_path_to(node), property])
	var t := anim.find_track(path, Animation.TYPE_VALUE)
	if t == -1:
		t = anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(t, path)
		anim.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE if discrete or ease_name == "hold" else Animation.UPDATE_CONTINUOUS)
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	var tr := SwValues.transition(ease_name)
	for k in keys:
		anim.track_insert_key(t, minf(float(k[0]), anim.length), k[1], tr)


## Shows `node` only during [start, end) on the effect clock.
func visibility_window(node: Node3D, start: float, end: float) -> void:
	var keys := []
	if start > 0.0:
		keys.append([0.0, false])
	keys.append([start, true])
	if end < duration - 0.0001:
		keys.append([end, false])
	node.visible = start <= 0.0
	if keys.size() > 1 or start > 0.0:
		track(node, "visible", keys, "linear", true)
