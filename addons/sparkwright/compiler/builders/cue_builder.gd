@tool
extends RefCounted
## Builds `cue` layers: at the layer's start the effect emits SwEffect.cue (and
## Sparkwright.effect_cue) and plays the optional sound positionally.


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var n: Node3D
	if layer.has("sound"):
		var player := AudioStreamPlayer3D.new()
		var res := SwLibrary._load_res(layer.sound, "AudioStream")
		if res.resource == null:
			ctx.errors.append("layer %s: %s" % [layer.id, res.error])
		else:
			player.stream = res.resource
		player.volume_db = float(layer.get("volume_db", 0.0))
		n = player
	else:
		n = Node3D.new()
	n.name = layer.id
	SwBuilderUtil.apply_transform(n, layer)
	ctx.cues[String(layer.id)] = {"name": String(layer.name), "data": layer.get("data", {}).duplicate(true)}
	return n


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	ctx.event(float(layer.get("start", 0.0)), String(layer.id))
