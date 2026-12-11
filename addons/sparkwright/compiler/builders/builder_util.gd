@tool
class_name SwBuilderUtil
extends RefCounted
## Shared pieces for layer builders: transforms, materials, curves, gradients.


static func apply_transform(node: Node3D, layer: Dictionary) -> void:
	var t: Dictionary = layer.get("transform", {})
	node.position = SwValues.vec3(t.get("position"), Vector3.ZERO)
	var r := SwValues.vec3(t.get("rotation"), Vector3.ZERO)
	node.rotation_degrees = r
	var s = t.get("scale", 1.0)
	node.scale = SwValues.vec3(s, Vector3.ONE) if s is Array else Vector3.ONE * float(s)


## Builds a ShaderMaterial for a material object. Returns {"material", "flipbook"}.
static func material(m: Dictionary, ctx: SwBuildContext, layer_id: String, billboard: String, particles: bool) -> Dictionary:
	var template: String = m.get("shader", "unlit_additive")
	var mat := ShaderMaterial.new()
	var flip := {}
	if template == "custom":
		var res := SwLibrary._load_res(m.get("path", ""), "Shader")
		if res.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, res.error])
			return {"material": mat, "flipbook": flip}
		mat.shader = res.resource
		return {"material": mat, "flipbook": flip}
	var tex: Texture2D = null
	if m.has("texture"):
		var r := SwLibrary.texture(m.texture)
		if r.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, r.error])
		tex = r.resource
		if r.meta.has("flipbook"):
			flip = r.meta.flipbook.duplicate()
	if m.has("flipbook"):
		flip = m.flipbook.duplicate()
	if template == "flipbook" and flip.is_empty():
		flip = {"columns": 1, "rows": 1}
	var default_blend := "alpha" if template in ["unlit_alpha", "dissolve", "distortion", "lit_alpha", "sdf"] else "add"
	var blend: String = m.get("blend", default_blend)
	var fb_blend: bool = not flip.is_empty() and bool(flip.get("blend", false))
	var fb_motion: bool = fb_blend and flip.has("motion")
	var has_grad: bool = m.has("gradient") and m.gradient is Array and m.gradient.size() >= 2
	var has_erode: bool = float(m.get("erode", 0.0)) > 0.0
	var has_normal: bool = template == "lit_alpha" and m.has("normal")
	var has_six_way: bool = template == "lit_alpha" and m.has("six_way_back")
	var has_v_fade: bool = float(m.get("v_fade", 0.0)) > 0.0
	mat.shader = SwShaderGen.shader({
		"template": template, "blend": blend, "billboard": billboard,
		"flipbook": not flip.is_empty(), "fb_blend": fb_blend, "fb_motion": fb_motion,
		"particles": particles, "soft": float(m.get("soft", 0.0)) > 0.0,
		"near_fade": float(m.get("near_fade", 0.0)) > 0.0,
		"gradient": has_grad, "erode": has_erode, "has_noise": m.has("noise"),
		"polar_uv": bool(m.get("polar_uv", false)), "packed": bool(m.get("packed", false)),
		"has_normal": has_normal, "has_six_way": has_six_way, "v_fade": has_v_fade,
	})
	mat.resource_name = "%s_material" % layer_id
	if tex:
		mat.set_shader_parameter("tex", tex)
	var c = m.get("color")
	if c != null and not SwValues.is_param(c):
		mat.set_shader_parameter("color", Color.html(c))
	var inten = m.get("intensity")
	if inten != null and not SwValues.is_param(inten):
		mat.set_shader_parameter("intensity", float(inten))
	if not flip.is_empty():
		mat.set_shader_parameter("fb_columns", int(flip.columns))
		mat.set_shader_parameter("fb_rows", int(flip.rows))
		mat.set_shader_parameter("fb_mode", {"random": 0, "over_life": 1, "fixed": 2}.get(flip.get("mode", "random"), 0))
		if fb_motion:
			var mr := SwLibrary.texture(flip.motion)
			if mr.resource == null:
				ctx.errors.append("layer %s: %s" % [layer_id, mr.error])
			else:
				mat.set_shader_parameter("motion_tex", mr.resource)
			if flip.has("motion_strength"):
				mat.set_shader_parameter("motion_strength", float(flip.motion_strength))
	if m.has("noise"):
		var nr := SwLibrary.texture(m.noise)
		if nr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, nr.error])
		else:
			mat.set_shader_parameter("noise_tex", nr.resource)
	elif template in ["dissolve", "scroll_distort", "sweep", "distortion"]:
		mat.set_shader_parameter("noise_tex", SwLibrary.texture("lib:noise_perlin").resource)
	if template == "flow_map":
		var flr := SwLibrary.texture(m.get("flow", "lib:noise_perlin"))
		if flr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, flr.error])
		else:
			mat.set_shader_parameter("flow_tex", flr.resource)
	if has_normal:
		var nmr := SwLibrary.texture(m.normal)
		if nmr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, nmr.error])
		else:
			mat.set_shader_parameter("normal_tex", nmr.resource)
	if has_six_way:
		var swr := SwLibrary.texture(m.six_way_back)
		if swr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, swr.error])
		else:
			mat.set_shader_parameter("six_way_back_tex", swr.resource)
	if has_grad:
		var gt := gradient_texture(m.gradient, ctx.params)
		mat.set_shader_parameter("gradient_tex", gt.texture)
	if m.has("edge_color") and not SwValues.is_param(m.edge_color):
		mat.set_shader_parameter("edge_color", Color.html(m.edge_color))
	for k in ["edge_width", "edge_intensity", "distortion", "fresnel_power", "tail", "flow_speed", "normal_scale", "backlight", "six_way_ambient", "six_way_scatter", "sdf_threshold", "sdf_softness", "near_fade", "v_fade", "hex_scale"]:
		if m.has(k):
			mat.set_shader_parameter(k, float(m[k]))
	if has_erode:
		mat.set_shader_parameter("erode_feather", float(m.erode))
	if m.has("scroll"):
		mat.set_shader_parameter("scroll", Vector2(m.scroll[0], m.scroll[1]))
	if m.has("soft"):
		mat.set_shader_parameter("soft_distance", float(m.soft))
	return {"material": mat, "flipbook": flip}


## Parameter-bound material values become instance uniforms on `geom`.
static func bind_material_params(m: Dictionary, geom: GeometryInstance3D, ctx: SwBuildContext) -> void:
	var c = m.get("color")
	if SwValues.is_param(c):
		geom.set_instance_shader_parameter("sw_tint", SwValues.color(c, ctx.params))
		ctx.bind(SwValues.param_name(c), geom, "instance_uniform", "sw_tint")
	var ec = m.get("edge_color")
	if SwValues.is_param(ec):
		geom.set_instance_shader_parameter("sw_edge_color", SwValues.color(ec, ctx.params))
		ctx.bind(SwValues.param_name(ec), geom, "instance_uniform", "sw_edge_color")
	var i = m.get("intensity")
	if SwValues.is_param(i):
		geom.set_instance_shader_parameter("sw_intensity", SwValues.number(i, ctx.params, 1.0))
		ctx.bind(SwValues.param_name(i), geom, "instance_uniform", "sw_intensity")


static func curve_texture(points: Array) -> CurveTexture:
	var c := Curve.new()
	var mn := 0.0
	var mx := 1.0
	for p in points:
		mn = minf(mn, float(p[1]))
		mx = maxf(mx, float(p[1]))
	c.min_value = mn
	c.max_value = mx
	for p in points:
		c.add_point(Vector2(p[0], p[1]), 0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	var t := CurveTexture.new()
	t.curve = c
	return t


## Gradient from [[t, color, alpha?], ...]; returns {"texture", "param_stops": [[index, param]]}.
static func gradient_texture(stops: Array, params: Dictionary) -> Dictionary:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	var param_stops := []
	for i in stops.size():
		var s: Array = stops[i]
		var col := SwValues.color(s[1], params)
		if s.size() > 2:
			col.a = float(s[2])
		offs.append(float(s[0]))
		cols.append(col)
		if SwValues.is_param(s[1]):
			param_stops.append([i, SwValues.param_name(s[1])])
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 128
	return {"texture": t, "param_stops": param_stops}
