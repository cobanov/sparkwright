@tool
extends RefCounted
## Builds `decal` layers: a Decal projecting down its local -Y axis.


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var d := Decal.new()
	d.name = layer.id
	SwBuilderUtil.apply_transform(d, layer)
	var r := SwLibrary.texture(layer.texture)
	if r.resource == null:
		ctx.errors.append("layer %s: %s" % [layer.id, r.error])
		return d
	d.texture_albedo = r.resource
	if layer.has("normal"):
		var nr := SwLibrary.texture(layer.normal)
		if nr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer.id, nr.error])
		else:
			d.texture_normal = nr.resource
	if layer.has("orm"):
		var ormr := SwLibrary.texture(layer.orm)
		if ormr.resource == null:
			ctx.errors.append("layer %s: %s" % [layer.id, ormr.error])
		else:
			d.texture_orm = ormr.resource
	if layer.has("normal_fade"):
		d.normal_fade = float(layer.normal_fade)
	d.size = size_of(layer)
	var c = layer.get("color", "#ffffff")
	d.modulate = SwValues.color(c, ctx.params)
	if SwValues.is_param(c):
		ctx.bind(SwValues.param_name(c), d, "modulate_rgb", "modulate")
	var emission := float(layer.get("emission", 0.0))
	if emission > 0.0 or layer.get("animate", {}).has("emission"):
		d.texture_emission = _masked(r.resource)
		d.emission_energy = emission
	var anim: Dictionary = layer.get("animate", {})
	if anim.has("alpha"):
		d.modulate.a = float(anim.alpha["keys"][0][1])
	if anim.has("scale"):
		d.scale = Vector3.ONE * float(anim.scale["keys"][0][1])
	if anim.has("emission"):
		d.emission_energy = float(anim.emission["keys"][0][1])
	d.cull_mask = 0xFFFFF
	return d


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var d := node as Decal
	var start := float(layer.get("start", 0.0))
	var end := start + float(layer.get("duration", ctx.duration - start))
	ctx.visibility_window(d, start, end)
	var anim: Dictionary = layer.get("animate", {})
	for name in anim:
		var tr: Dictionary = anim[name]
		var keys := []
		for k in tr["keys"]:
			var v := float(k[1])
			keys.append([start + float(k[0]), Vector3.ONE * v if name == "scale" else v])
		var prop: String = {"alpha": "modulate:a", "scale": "scale", "emission": "emission_energy"}[name]
		ctx.track(d, prop, keys, tr.get("ease", "linear"))


static func size_of(layer: Dictionary) -> Vector3:
	var s = layer.get("size", 2.0)
	return SwValues.vec3(s, Vector3(2, 1, 2)) if s is Array else Vector3(float(s), 1.0, float(s))


## Godot's decal emission uses the texture's color and ignores its alpha, so a
## white-on-transparent mask would glow over the whole box. Premultiply instead.
static func _masked(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	for i in range(0, data.size(), 4):
		var a := data[i + 3]
		data[i] = data[i] * a / 255
		data[i + 1] = data[i + 1] * a / 255
		data[i + 2] = data[i + 2] * a / 255
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(img)
