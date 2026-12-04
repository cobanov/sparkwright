@tool
extends RefCounted
## Builds `trail` layers: <id> (layer transform, the trail's head) / ribbon, an
## SwTrail that records where the head has been and draws a ribbon in world space.

const TRAIL_SCRIPT := "res://addons/sparkwright/runtime/sw_trail.gd"


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var pivot := Node3D.new()
	pivot.name = layer.id
	SwBuilderUtil.apply_transform(pivot, layer)
	var ribbon := MeshInstance3D.new()
	ribbon.set_script(load(TRAIL_SCRIPT))
	ribbon.name = "ribbon"
	ribbon.lifetime = float(layer.lifetime)
	ribbon.width = float(layer.width)
	ribbon.width_curve = _curve(layer.get("width_over_length", [[0.0, 1.0], [1.0, 0.0]]))
	ribbon.alpha_curve = _curve(layer.get("alpha_over_length", [[0.0, 1.0], [1.0, 0.0]]))
	ribbon.flat = layer.get("align", "camera") == "flat"
	ribbon.max_points = int(layer.get("max_points", 64))
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.sorting_offset = float(layer.get("sort", 0))
	# Vertex colors carry the alpha over length, read like particle colors.
	var md := SwBuilderUtil.material(layer.material, ctx, layer.id, "none", true)
	ribbon.material_override = md.material
	SwBuilderUtil.bind_material_params(layer.material, ribbon, ctx)
	pivot.add_child(ribbon)
	var start := float(layer.get("start", 0.0))
	var end := start + float(layer.get("duration", ctx.duration - start))
	ctx.finish_time = maxf(ctx.finish_time, minf(end, ctx.duration) + float(layer.lifetime))
	ctx.max_lifetime = maxf(ctx.max_lifetime, float(layer.lifetime))
	return pivot


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var ribbon := node.get_node("ribbon")
	var start := float(layer.get("start", 0.0))
	var keys := [[start, true]]
	if layer.has("duration"):
		keys.append([start + float(layer.duration), false])
	ribbon.emitting = start <= 0.0
	ctx.track(ribbon, "emitting", keys, "linear", true)


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	for p in points:
		c.add_point(Vector2(float(p[0]), float(p[1])))
	return c
