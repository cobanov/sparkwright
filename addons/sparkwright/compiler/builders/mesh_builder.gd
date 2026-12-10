@tool
extends RefCounted
## Builds `mesh` layers: a Node3D (layer transform) holding a MeshInstance3D with a
## template material; `animate` tracks drive scale, rotation and instance uniforms.


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var pivot := Node3D.new()
	pivot.name = layer.id
	SwBuilderUtil.apply_transform(pivot, layer)
	var mi := MeshInstance3D.new()
	mi.name = "mesh"
	pivot.add_child(mi)
	var mr := SwLibrary.mesh(layer.mesh)
	if mr.resource == null:
		ctx.errors.append("layer %s: %s" % [layer.id, mr.error])
		return pivot
	mi.mesh = mr.resource
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = float(layer.get("sort", 0))
	var base := _base_scale(layer)
	mi.scale = base
	var billboard: String = layer.get("billboard", "none")
	var md := SwBuilderUtil.material(layer.material, ctx, layer.id, billboard, false)
	mi.material_override = md.material
	SwBuilderUtil.bind_material_params(layer.material, mi, ctx)
	# Static values equal the first key, so an unplayed scene looks like t = start.
	var anim: Dictionary = layer.get("animate", {})
	if anim.has("scale"):
		mi.scale = _scale_value(anim.scale["keys"][0][1], base)
	if anim.has("position"):
		mi.position = SwValues.vec3(anim.position["keys"][0][1], Vector3.ZERO)
	if anim.has("color"):
		mi.set_instance_shader_parameter("sw_color", SwValues.color(anim.color["keys"][0][1], ctx.params))
	if anim.has("rotation"):
		if billboard == "camera":
			mi.set_instance_shader_parameter("sw_roll", deg_to_rad(float(anim.rotation["keys"][0][1])))
		else:
			mi.rotation = Vector3(0, deg_to_rad(float(anim.rotation["keys"][0][1])), 0)
	for k in ["alpha", "intensity", "progress"]:
		if anim.has(k):
			mi.set_instance_shader_parameter(_uniform(k), float(anim[k]["keys"][0][1]))
	return pivot


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var pivot := node as Node3D
	var mi := pivot.get_node_or_null("mesh") as MeshInstance3D
	var start := float(layer.get("start", 0.0))
	var end := start + float(layer.get("duration", ctx.duration - start))
	ctx.visibility_window(pivot, start, end)
	if mi == null:
		return
	var base := _base_scale(layer)
	var anim: Dictionary = layer.get("animate", {})
	for name in anim:
		var tr: Dictionary = anim[name]
		var ease: String = tr.get("ease", "linear")
		var keys := []
		for k in tr["keys"]:
			var t := start + float(k[0])
			match name:
				"scale":
					keys.append([t, _scale_value(k[1], base)])
				"position":
					keys.append([t, SwValues.vec3(k[1], Vector3.ZERO)])
				"color":
					keys.append([t, SwValues.color(k[1], ctx.params)])
				"rotation":
					if layer.get("billboard", "none") == "camera":
						keys.append([t, deg_to_rad(float(k[1]))])
					else:
						keys.append([t, Vector3(0, deg_to_rad(float(k[1])), 0)])
				_:
					keys.append([t, float(k[1])])
		match name:
			"scale":
				ctx.track(mi, "scale", keys, ease)
			"position":
				ctx.track(mi, "position", keys, ease)
			"rotation":
				if layer.get("billboard", "none") == "camera":
					ctx.track(mi, "instance_shader_parameters/sw_roll", keys, ease)
				else:
					ctx.track(mi, "rotation", keys, ease)
			_:
				ctx.track(mi, "instance_shader_parameters/%s" % _uniform(name), keys, ease)


static func _uniform(anim_name: String) -> String:
	return {"alpha": "sw_alpha", "intensity": "sw_gain", "progress": "sw_progress", "color": "sw_color"}[anim_name]


static func _base_scale(layer: Dictionary) -> Vector3:
	var s = layer.get("size", 1.0)
	return SwValues.vec3(s, Vector3.ONE) if s is Array else Vector3.ONE * float(s)


static func _scale_value(v: Variant, base: Vector3) -> Vector3:
	if v is Array:
		return Vector3(v[0], v[1], v[2]) * base
	return base * float(v)
