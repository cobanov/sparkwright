@tool
class_name SwCapabilities
extends RefCounted
## Renderer capability table (PLAN section 7, ADR 0014).
## Maps Sparkwright features to Godot's three rendering methods so unsupported
## features produce explicit lint diagnostics instead of silent visual differences.

const RENDERERS := ["forward_plus", "mobile", "compatibility"]

## Features unsupported or degraded on each renderer, with the fallback applied.
const LIMITS := {
	"compatibility": {
		"decal": "Decal nodes do not render on the Compatibility renderer; use a flat mesh layer for ground marks",
		"soft_particles": "soft particles need the depth texture (Forward+ and Mobile only); they render hard-edged on Compatibility",
		"distortion": "screen-space distortion needs a full screen texture copy; on Compatibility it may degrade or fall back",
		"collision": "GPU particle collisions require Forward+ or Mobile; particles ignore colliders on Compatibility",
	},
	"mobile": {},
	"forward_plus": {},
}


static func supports(feature: String, renderer: String = "forward_plus") -> bool:
	var table: Dictionary = LIMITS.get(renderer, {})
	return not table.has(feature)


static func check(data: Dictionary, renderer: String, out: Array[Dictionary]) -> void:
	var table: Dictionary = LIMITS.get(renderer, {})
	if table.is_empty():
		return
	var layers: Array = data.get("layers", [])
	for i in layers.size():
		var L: Dictionary = layers[i]
		var lp := "/layers/%d" % i
		var lid := String(L.get("id", ""))
		if String(L.get("type", "")) == "decal" and table.has("decal"):
			out.append(SwLint._m("warning", lid, lp, "layer '%s': %s" % [lid, table["decal"]], "use a flat ground mesh layer or target Forward+/Mobile"))
		var mat: Dictionary = L.get("material", {})
		if float(mat.get("soft", 0.0)) > 0.0 and table.has("soft_particles"):
			out.append(SwLint._m("warning", lid, lp + "/material/soft", "layer '%s': %s" % [lid, table["soft_particles"]], "remove soft or target Forward+/Mobile"))
		if String(mat.get("shader", "")) == "distortion" and table.has("distortion"):
			out.append(SwLint._m("warning", lid, lp + "/material/shader", "layer '%s': %s" % [lid, table["distortion"]], "add min_quality or target Forward+/Mobile"))
		if L.has("collision") and table.has("collision"):
			out.append(SwLint._m("warning", lid, lp + "/collision", "layer '%s': %s" % [lid, table["collision"]], "remove collision or target Forward+/Mobile"))
