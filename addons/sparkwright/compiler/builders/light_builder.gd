@tool
extends RefCounted
## Builds `light` layers: an OmniLight3D with an animated energy track.


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var l := OmniLight3D.new()
	l.name = layer.id
	SwBuilderUtil.apply_transform(l, layer)
	l.light_color = SwValues.color(layer.get("color"), ctx.params)
	l.omni_range = SwValues.number(layer.get("range"), ctx.params, 3.0)
	l.shadow_enabled = layer.get("shadows", false)
	l.light_bake_mode = Light3D.BAKE_DISABLED
	var energy = layer.energy
	if energy is Dictionary:
		l.light_energy = float(energy["keys"][0][1])
	else:
		l.light_energy = SwValues.number(energy, ctx.params, 1.0)
	return l


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var l := node as OmniLight3D
	var start := float(layer.get("start", 0.0))
	var end := start + float(layer.get("duration", ctx.duration - start))
	ctx.visibility_window(l, start, end)
	if layer.energy is Dictionary:
		var keys := []
		for k in layer.energy["keys"]:
			keys.append([start + float(k[0]), float(k[1])])
		ctx.track(l, "light_energy", keys, layer.energy.get("ease", "linear"))
	for field in ["color", "range", "energy"]:
		var v = layer.get(field)
		if SwValues.is_param(v):
			ctx.bind(SwValues.param_name(v), l, "property", {"color": "light_color", "range": "omni_range", "energy": "light_energy"}[field])
