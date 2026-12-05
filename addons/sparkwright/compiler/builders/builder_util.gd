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
## `particles` multiplies by the particle/vertex COLOR; `particle_age` makes erosion and
## heat follow each particle's age (particles layers only; ADR 0019).
static func material(m: Dictionary, ctx: SwBuildContext, layer_id: String, billboard: String, particles: bool, particle_age: bool = false) -> Dictionary:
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
	var blend: String = m.get("blend", "alpha" if template == "unlit_alpha" else "add")
	var ero: Dictionary = m.get("erosion", {})
	var gm: Dictionary = m.get("gradient_map", {})
	var layers := distort_layers(m)
	var ramp_names := ramp_params(m)
	var rf: Dictionary = m.get("refract", {})
	mat.shader = SwShaderGen.shader({
		"template": template, "blend": blend, "billboard": billboard,
		"flipbook": not flip.is_empty(), "flip_blend": bool(flip.get("blend", true)),
		"particles": particles, "particle_age": particle_age, "soft": float(m.get("soft", 0.0)) > 0.0,
		"erosion": m.has("erosion"), "gradient_map": m.has("gradient_map"),
		"ramp_params": mini(ramp_names.size(), SwShaderGen.MAX_RAMP_PARAMS), "distort": layers.size(),
		"refract_mode": String(rf.get("mode", "noise")), "refract_chroma": float(rf.get("chroma", 0.0)) > 0.0,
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
	if m.has("noise"):
		var nr := SwLibrary.texture(m.noise)
		if nr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, nr.error])
		else:
			mat.set_shader_parameter("noise_tex", nr.resource)
	elif template in ["dissolve", "scroll_distort", "sweep"]:
		mat.set_shader_parameter("noise_tex", SwLibrary.texture("lib:noise_perlin").resource)
	if m.has("edge_color"):
		mat.set_shader_parameter("edge_color", SwValues.color(m.edge_color, ctx.params))
	for k in ["edge_width", "distortion", "fresnel_power", "tail"]:
		if m.has(k):
			mat.set_shader_parameter(k, float(m[k]))
	if m.has("scroll"):
		mat.set_shader_parameter("scroll", Vector2(m.scroll[0], m.scroll[1]))
	if m.has("soft"):
		mat.set_shader_parameter("soft_distance", float(m.soft))
	for i in layers.size():
		var d: Dictionary = layers[i]
		var dr := SwLibrary.texture(d.get("noise", "lib:noise_perlin"))
		if dr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer_id, dr.error])
		else:
			mat.set_shader_parameter("distort%d_tex" % i, dr.resource)
		var sc = d.get("scale", 1.0)
		mat.set_shader_parameter("distort%d_scale" % i, Vector2(sc[0], sc[1]) if sc is Array else Vector2.ONE * float(sc))
		var sr: Array = d.get("scroll", [0.0, 0.0])
		mat.set_shader_parameter("distort%d_scroll" % i, Vector2(sr[0], sr[1]))
		mat.set_shader_parameter("distort%d_strength" % i, float(d.get("strength", 0.05)))
	if m.has("erosion"):
		mat.set_shader_parameter("erosion_softness", float(ero.get("softness", 0.1)))
		mat.set_shader_parameter("erosion_noise", float(ero.get("noise", 0.0)))
	if m.has("gradient_map"):
		var rt := ramp_textures(gm.stops, ramp_names)
		mat.set_shader_parameter("ramp_tex", rt.ramp)
		if rt.weights != null:
			mat.set_shader_parameter("ramp_w_tex", rt.weights)
		mat.set_shader_parameter("ramp_noise", float(gm.get("noise", 0.0)))
	if template == "refract":
		# Draw first among transparent objects: the screen copy holds only opaque geometry.
		mat.render_priority = SwShaderGen.REFRACT_PRIORITY
		mat.set_shader_parameter("refract_strength", float(rf.get("strength", 0.05)))
		if String(rf.get("mode", "noise")) == "noise":
			var rn := SwLibrary.texture(rf.get("noise", "lib:noise_perlin"))
			if rn.resource == null:
				ctx.errors.append("layer %s: %s" % [layer_id, rn.error])
			else:
				mat.set_shader_parameter("refract_noise", rn.resource)
			var rs = rf.get("scale", 0.5)
			mat.set_shader_parameter("refract_scale", Vector2(rs[0], rs[1]) if rs is Array else Vector2.ONE * float(rs))
			var rv: Array = rf.get("scroll", [0.0, 0.5])
			mat.set_shader_parameter("refract_scroll", Vector2(rv[0], rv[1]))
		if float(rf.get("chroma", 0.0)) > 0.0:
			mat.set_shader_parameter("refract_chroma", float(rf.chroma))
	if particle_age and (m.has("erosion") or m.has("gradient_map")):
		mat.set_shader_parameter("life_tex", life_texture(
			ero.get("over_life", [[0, 0], [1, 1]]), gm.get("heat_over_life", [[0, 1], [1, 1]])))
	return {"material": mat, "flipbook": flip}


## The distortion layers a material compiles to. Erosion or gradient-map noise without
## distort layers gets one still layer of lib:noise_perlin that only feeds the noise.
static func distort_layers(m: Dictionary) -> Array:
	var layers: Array = m.get("distort", []).slice(0, SwShaderGen.MAX_DISTORT)
	var wants_noise := float(m.get("erosion", {}).get("noise", 0.0)) > 0.0 or float(m.get("gradient_map", {}).get("noise", 0.0)) > 0.0
	if layers.is_empty() and wants_noise:
		layers = [{"noise": "lib:noise_perlin", "scale": 1.0, "scroll": [0.0, 0.0], "strength": 0.0}]
	return layers


## Distinct parameter names referenced by gradient-map stops, in order of appearance.
static func ramp_params(m: Dictionary) -> Array:
	var names := []
	for s in m.get("gradient_map", {}).get("stops", []):
		if SwValues.is_param(s[1]):
			var n := SwValues.param_name(s[1])
			if not names.has(n):
				names.append(n)
	return names


## Gradient map as two textures that keep the material shared between spawns with
## different parameter values: `ramp` holds the fixed stops (parameter stops are black
## there, with their alpha), `weights` holds how much of parameter 0 (red) and 1
## (green) each luminance takes. The shader adds weights x the sw_rampN instance
## uniforms. The ramp interpolates in linear space so the sum equals a linear blend.
static func ramp_textures(stops: Array, names: Array) -> Dictionary:
	var ga := Gradient.new()
	ga.interpolation_color_space = Gradient.GRADIENT_COLOR_SPACE_LINEAR_SRGB
	var gw := Gradient.new()
	var offs := PackedFloat32Array()
	var ca := PackedColorArray()
	var cw := PackedColorArray()
	for s in stops:
		var alpha := float(s[2]) if s.size() > 2 else 1.0
		offs.append(float(s[0]))
		if SwValues.is_param(s[1]):
			var k := names.find(SwValues.param_name(s[1]))
			ca.append(Color(0, 0, 0, alpha))
			cw.append(Color(1.0 if k == 0 else 0.0, 1.0 if k == 1 else 0.0, 0, 1))
		else:
			var c := Color.html(s[1])
			c.a = alpha
			ca.append(c)
			cw.append(Color(0, 0, 0, 1))
	ga.offsets = offs
	ga.colors = ca
	gw.offsets = offs
	gw.colors = cw
	var ta := GradientTexture1D.new()
	ta.gradient = ga
	ta.width = 256
	var tw: GradientTexture1D = null
	if not names.is_empty():
		tw = GradientTexture1D.new()
		tw.gradient = gw
		tw.width = 256
	return {"ramp": ta, "weights": tw}


## Erosion (x) and gradient-map heat (y) over a particle's life in one texture.
static func life_texture(erosion: Array, heat: Array) -> CurveXYZTexture:
	var t := CurveXYZTexture.new()
	t.width = 256
	t.curve_x = _curve(erosion)
	t.curve_y = _curve(heat)
	t.curve_z = _curve([[0, 0], [1, 0]])
	return t


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	var mx := 1.0
	for p in points:
		mx = maxf(mx, float(p[1]))
	c.max_value = mx
	for p in points:
		c.add_point(Vector2(p[0], p[1]), 0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


## Parameter-bound material values become instance uniforms on `geom`.
static func bind_material_params(m: Dictionary, geom: GeometryInstance3D, ctx: SwBuildContext) -> void:
	var c = m.get("color")
	if SwValues.is_param(c):
		geom.set_instance_shader_parameter("sw_tint", SwValues.color(c, ctx.params))
		ctx.bind(SwValues.param_name(c), geom, "instance_uniform", "sw_tint")
	var i = m.get("intensity")
	if SwValues.is_param(i):
		geom.set_instance_shader_parameter("sw_intensity", SwValues.number(i, ctx.params, 1.0))
		ctx.bind(SwValues.param_name(i), geom, "instance_uniform", "sw_intensity")
	var names := ramp_params(m)
	for k in mini(names.size(), SwShaderGen.MAX_RAMP_PARAMS):
		geom.set_instance_shader_parameter("sw_ramp%d" % k, SwValues.color("$" + names[k], ctx.params))
		ctx.bind(names[k], geom, "instance_uniform", "sw_ramp%d" % k)


static func curve_texture(points: Array) -> CurveTexture:
	var t := CurveTexture.new()
	t.curve = _curve(points)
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
