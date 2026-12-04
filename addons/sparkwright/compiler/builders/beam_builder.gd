@tool
extends RefCounted
## Builds `beam` layers: a strip from `from` to `to` that turns around its own axis
## to face the camera. Node tree: <id> (layer transform) / axis (at `from`, +Y along
## the beam) / mesh (unit quad from y = 0 to 1, scaled to width x length).


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var pivot := Node3D.new()
	pivot.name = layer.id
	SwBuilderUtil.apply_transform(pivot, layer)
	var from := SwValues.vec3(layer.get("from"), Vector3.ZERO)
	var to := SwValues.vec3(layer.to, Vector3.UP)
	var axis := Node3D.new()
	axis.name = "axis"
	axis.position = from
	axis.basis = basis_along(to - from)
	pivot.add_child(axis)
	var mi := MeshInstance3D.new()
	mi.name = "mesh"
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = float(layer.get("sort", 0))
	mi.scale = Vector3(float(layer.get("width", 0.2)), maxf((to - from).length(), 0.001), 1.0)
	var md := SwBuilderUtil.material(layer.material, ctx, layer.id, "y_axis", false)
	mi.material_override = md.material
	SwBuilderUtil.bind_material_params(layer.material, mi, ctx)
	var anim: Dictionary = layer.get("animate", {})
	if anim.has("width"):
		mi.scale.x *= float(anim.width["keys"][0][1])
	for k in ["alpha", "intensity", "progress", "erosion"]:
		if anim.has(k) and (k != "erosion" or layer.material.has("erosion")):
			mi.set_instance_shader_parameter(_uniform(k), float(anim[k]["keys"][0][1]))
	axis.add_child(mi)
	return pivot


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var pivot := node as Node3D
	var mi := pivot.get_node("axis/mesh") as MeshInstance3D
	var start := float(layer.get("start", 0.0))
	var end := start + float(layer.get("duration", ctx.duration - start))
	ctx.visibility_window(pivot, start, end)
	var width := float(layer.get("width", 0.2))
	var anim: Dictionary = layer.get("animate", {})
	for name in anim:
		if name == "erosion" and not layer.material.has("erosion"):
			continue  # no sw_erosion uniform without material.erosion (lint warns)
		var tr: Dictionary = anim[name]
		var keys := []
		for k in tr["keys"]:
			var t := start + float(k[0])
			match name:
				"width":
					keys.append([t, Vector3(width * float(k[1]), mi.scale.y, 1.0)])
				"color":
					keys.append([t, SwValues.color(k[1], ctx.params)])
				_:
					keys.append([t, float(k[1])])
		if name == "width":
			ctx.track(mi, "scale", keys, tr.get("ease", "linear"))
		else:
			ctx.track(mi, "instance_shader_parameters/%s" % _uniform(name), keys, tr.get("ease", "linear"))


## A basis whose +Y points along `dir`.
static func basis_along(dir: Vector3) -> Basis:
	if dir.length() < 0.000001:
		return Basis()
	var y := dir.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


static func _uniform(anim_name: String) -> String:
	return {"alpha": "sw_alpha", "intensity": "sw_gain", "progress": "sw_progress", "color": "sw_color", "erosion": "sw_erosion"}[anim_name]
