@tool
extends RefCounted
## Builds `shake` layers: a marker node; at the layer's start the effect asks every
## SwCameraShake in range to shake (Sparkwright.shake_requested).


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var n := Node3D.new()
	n.name = layer.id
	SwBuilderUtil.apply_transform(n, layer)
	ctx.shakes[String(layer.id)] = {
		"strength": float(layer.strength), "radius": float(layer.get("radius", 15.0)),
		"frequency": float(layer.get("frequency", 18.0)), "duration": float(layer.get("duration", 0.3)),
	}
	return n


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	ctx.event(float(layer.get("start", 0.0)), String(layer.id))
