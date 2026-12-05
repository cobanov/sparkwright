@tool
class_name SwLint
extends RefCounted
## Semantic checks that the schema cannot express. Every message names the layer and
## says how to fix it (plan section 11). Runs only on schema-valid documents.
## Result items: {severity: "error"|"warning"|"info", layer, pointer, message, fix}.

const SATURATED_INTENSITY := 3.0
## Fire, smoke and magic read as procedural when they fade by alpha alone (ADR 0019).
## A layer counts when its texture, or the effect, carries one of these tags and the
## texture is not a point light (glows, sparks, flares, rings fade correctly).
const EROSION_TAGS := ["fire", "flame", "smoke", "magic"]
const POINT_TAGS := ["glow", "spark", "flash", "dot", "streak", "star", "ring", "shockwave", "orb"]
## Elements smaller than this (meters) are sparks and motes; fading them is fine.
const EROSION_MIN_SIZE := 0.3
## Fades shorter than this (seconds) are flashes; erosion would not be visible.
const EROSION_MIN_FADE := 0.25
## Godot ignores orbit speeds below 0.01 turns per second.
const MIN_ORBIT_DEG := 3.6
const TEMPLATE_ONLY := {
	"flipbook": ["flipbook"],
	"noise": ["dissolve", "scroll_distort", "sweep"],
	"edge_color": ["dissolve", "sweep"],
	"edge_width": ["dissolve"],
	"scroll": ["scroll_distort"],
	"distortion": ["scroll_distort"],
	"fresnel_power": ["fresnel"],
	"tail": ["sweep"],
	"refract": ["refract"],
}


static func run(data: Dictionary, source_path: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var params: Dictionary = data.get("params", {})
	var duration := float(data.duration)
	var loop: bool = data.get("loop", false)
	var radius := float(data.get("bounds_radius", 1.5))

	if source_path and source_path.get_file().get_basename() != data.id:
		out.append(_m("warning", "", "/id", "effect id '%s' differs from the file name '%s'" % [data.id, source_path.get_file()],
			"rename the file to %s.vfx or set id to '%s'; the runtime finds effects by file name" % [data.id, source_path.get_file().get_basename()]))
	for pname in params:
		var p: Dictionary = params[pname]
		var ptr := "/params/%s" % pname
		if p.type == "color" and not (p.default is String):
			out.append(_m("error", "", ptr + "/default", "color parameter '%s' needs a hex default" % pname, "use a value like \"#ffb040\""))
		if p.type == "float" and p.default is String:
			out.append(_m("error", "", ptr + "/default", "float parameter '%s' needs a numeric default" % pname, "use a number"))
		if p.has("min") and p.has("max") and float(p.min) > float(p.max):
			out.append(_m("error", "", ptr, "parameter '%s' has min > max" % pname, "swap min and max"))
		if p.type == "float" and not (p.default is String):
			if (p.has("min") and float(p.default) < float(p.min)) or (p.has("max") and float(p.default) > float(p.max)):
				out.append(_m("error", "", ptr + "/default", "default of '%s' is outside [min, max]" % pname, "move the default inside the range"))

	var used_params := {}
	var seen := {}
	var layers: Array = data.layers
	for i in layers.size():
		var L: Dictionary = layers[i]
		var lp := "/layers/%d" % i
		var lid: String = L.id
		if seen.has(lid):
			out.append(_m("error", lid, lp + "/id", "layer id '%s' is used twice" % lid, "give every layer a unique id"))
		seen[lid] = true
		_check_params(L, lp, lid, params, used_params, out)
		var start := float(L.get("start", 0.0))
		if start >= duration and not loop:
			out.append(_m("warning", lid, lp + "/start", "layer '%s' starts at %ss, at or after the effect ends (%ss)" % [lid, _n(start), _n(duration)], "lower start or raise the effect duration"))
		if L.has("duration") and start + float(L.duration) > duration + 0.0001:
			out.append(_m("warning", lid, lp + "/duration", "layer '%s' ends at %ss, after the effect ends (%ss); it is cut off" % [lid, _n(start + float(L.duration)), _n(duration)], "shorten the layer or raise the effect duration"))
		var type: String = L.type
		if ":" in type:
			if SwRegistry.builder(type) == null:
				out.append(_m("error", lid, lp + "/type", "layer type '%s' is not registered" % type, "enable the addon that provides it, or remove the layer"))
			continue
		if L.has("material"):
			_check_material(L.material, lp + "/material", lid, out, type)
			_check_erosion_wanted(data, L, lp, lid, out)
		if L.has("mesh") and not (L.mesh is Dictionary):
			var mr := SwLibrary.mesh(L.mesh)
			if mr.resource == null:
				out.append(_m("error", lid, lp + "/mesh", "layer '%s': %s" % [lid, mr.error], "pick an id from the catalog"))
		match type:
			"particles":
				_check_particles(L, lp, lid, duration, loop, radius, out)
			"mesh":
				_check_mesh(L, lp, lid, out)
			"beam":
				var from := SwValues.vec3(L.get("from"), Vector3.ZERO)
				if from.distance_to(SwValues.vec3(L.to, Vector3.ZERO)) < 0.001:
					out.append(_m("error", lid, lp + "/to", "beam '%s' has the same from and to; it has no length" % lid, "move to away from from"))
				for name in L.get("animate", {}):
					_check_keys(L.animate[name]["keys"], "%s/animate/%s/keys" % [lp, name], lid, float(L.get("duration", 1e9)), out)
			"trail":
				out.append(_m("info", lid, lp, "trail '%s' only draws while the effect moves" % lid,
					"spawn it with spawn_attached on a moving node; preview with render --position x,y,z --move-to x,y,z"))
				if not loop and float(L.lifetime) > duration:
					out.append(_m("warning", lid, lp + "/lifetime", "trail '%s' lives %ss, longer than the effect (%ss); the tail is cut off when the effect ends" % [lid, _n(float(L.lifetime)), _n(duration)],
						"shorten lifetime or raise duration"))
			"decal":
				var tr := SwLibrary.texture(L.texture)
				if tr.resource == null:
					out.append(_m("error", lid, lp + "/texture", "layer '%s': %s" % [lid, tr.error], "pick an id from the catalog"))
				out.append(_m("info", lid, lp, "decal '%s' needs the Forward+ or Mobile renderer" % lid, "it does not draw on Compatibility"))
			"cue":
				if L.has("sound") and not ResourceLoader.exists(L.sound):
					out.append(_m("error", lid, lp + "/sound", "cue '%s': %s does not exist" % [lid, L.sound], "add the sound to the project first; effect files never create assets"))
			"light":
				if L.energy is Dictionary:
					_check_keys(L.energy["keys"], lp + "/energy/keys", lid, float(L.get("duration", duration - start)), out)
	var by_id := {}
	for L in layers:
		by_id[String(L.get("id", ""))] = L
	for i in layers.size():
		var L: Dictionary = layers[i]
		if L.get("type") != "particles" or not L.has("sub_emitter"):
			continue
		var target := String(L.sub_emitter.layer)
		var sp := "/layers/%d/sub_emitter/layer" % i
		if target == String(L.id):
			out.append(_m("error", L.id, sp, "layer '%s' cannot be its own sub-emitter" % L.id, "point it at another particles layer"))
		elif not by_id.has(target):
			out.append(_m("error", L.id, sp, "sub-emitter layer '%s' does not exist; layers: %s" % [target, ", ".join(by_id.keys())], "use the id of a particles layer"))
		elif by_id[target].get("type") != "particles":
			out.append(_m("error", L.id, sp, "sub-emitter layer '%s' is a %s layer" % [target, by_id[target].get("type")], "point it at a particles layer"))
		else:
			if by_id[target].has("sub_emitter"):
				out.append(_m("error", L.id, sp, "sub-emitter '%s' has a sub-emitter of its own; chains are not supported" % target, "remove the inner sub_emitter"))
			if by_id[target].get("space", "local") != "world":
				out.append(_m("warning", target, sp, "sub-emitter '%s' should use space: world, or its particles move with the effect instead of staying where they were born" % target, "set \"space\": \"world\" on layer '%s'" % target))
	if data.get("instancing", "pooled") == "shared":
		for i in layers.size():
			var L: Dictionary = layers[i]
			if L.get("type") != "particles":
				out.append(_m("error", L.id, "/layers/%d/type" % i, "shared instancing covers particles layers only; '%s' is a %s layer" % [L.id, L.type], "remove the layer or use instancing: pooled"))
			elif not L.emit.has("burst"):
				out.append(_m("error", L.id, "/layers/%d/emit" % i, "shared instancing needs burst emission; '%s' uses a rate" % L.id, "use a burst or instancing: pooled"))
			elif L.has("sub_emitter") or SwRegistry.builder("particles").is_sub_target(data, String(L.id)):
				out.append(_m("error", L.id, "/layers/%d" % i, "shared instancing does not support sub-emitters" , "use instancing: pooled"))
			elif String(L.emit.get("shape", {}).get("type", "point")) == "cone" and float(L.emit.shape.get("radius", 0.0)) > 0.0:
				out.append(_m("warning", L.id, "/layers/%d/emit/shape" % i, "shared instancing emits cones from a point; the cone radius is ignored", "set radius 0 or use instancing: pooled"))
		if not params.is_empty():
			out.append(_m("warning", "", "/instancing", "shared spawns all draw from one set of emitters, so per-spawn parameters are ignored", "use instancing: pooled to vary parameters per spawn"))
	var drawn := 0
	var additive := 0
	for L in layers:
		if L.get("type") in ["particles", "mesh", "beam", "trail"] and L.has("material") and not String(L.material.get("shader", "")) in ["custom", "refract"]:
			drawn += 1
			var shader := String(L.material.get("shader", "unlit_additive"))
			var blend := String(L.material.get("blend", "alpha" if shader == "unlit_alpha" else "add"))
			if shader == "unlit_additive" or blend == "add":
				additive += 1
	if drawn > 0 and additive == drawn:
		out.append(_m("info", "", "/layers", "every layer is additive; additive light washes out on bright backgrounds and can vanish there",
			"if the effect must read on bright scenes, add an alpha-blended layer (smoke, dust, a dark core) and check with --background bright"))
	for pname in params:
		if not used_params.has(pname):
			out.append(_m("info", "", "/params/%s" % pname, "parameter '%s' is declared but not used" % pname, "bind it with \"$%s\" or remove it" % pname))
	SwReadability.run(data, out)
	return out


static func _check_particles(L: Dictionary, lp: String, lid: String, duration: float, loop: bool, radius: float, out: Array[Dictionary]) -> void:
	var emit: Dictionary = L.emit
	if emit.has("burst") == emit.has("rate"):
		out.append(_m("error", lid, lp + "/emit", "layer '%s' needs exactly one of emit.burst or emit.rate" % lid, "use burst for one-off spawns, rate for continuous emission"))
		return
	var em: Dictionary = SwRegistry.CORE.particles.emission(L)
	if em.uncapped > em.amount:
		out.append(_m("warning", lid, lp + "/max_particles", "layer '%s' needs %d particles but max_particles is %d; emission is capped" % [lid, em.uncapped, em.amount],
			"raise max_particles to %d or lower the rate or lifetime" % em.uncapped))
	var lt := SwValues.range_of(L.lifetime)
	if lt.x > lt.y:
		out.append(_m("error", lid, lp + "/lifetime", "layer '%s' lifetime min > max" % lid, "swap min and max"))
	var start := float(L.get("start", 0.0)) + float(em.get("emit_time", 0.0))
	if not loop and start + lt.y > duration + 0.0001:
		out.append(_m("warning", lid, lp + "/lifetime", "layer '%s': lifetime exceeds effect duration (particles live until %ss, effect ends at %ss)" % [lid, _n(start + lt.y), _n(duration)],
			"shorten lifetime to %ss or raise duration; the effect only reports finished after the last particle dies" % _n(maxf(duration - start, 0.01))))
	var motion: Dictionary = L.get("motion", {})
	var speed := SwValues.range_of(motion.get("speed"), 0.0)
	if motion.get("align", "none") == "velocity" and speed.y <= 0.0 and not motion.has("gravity"):
		out.append(_m("warning", lid, lp + "/motion/align", "layer '%s' aligns to velocity but particles do not move" % lid, "set motion.speed or gravity, or remove align"))
	if motion.has("stretch") and motion.get("align", "none") != "velocity":
		out.append(_m("warning", lid, lp + "/motion/stretch", "layer '%s': stretch only applies with align: velocity" % lid, "set align to \"velocity\" or remove stretch"))
	var drag := SwValues.range_of(motion.get("drag"), 0.0).x
	# Distance under linear damping (Godot's `damping`): v(t) = v0 - drag * t.
	var travel := speed.y * lt.y
	if drag > 0.0:
		travel = speed.y * speed.y / (2.0 * drag) if speed.y / drag < lt.y else speed.y * lt.y - 0.5 * drag * lt.y * lt.y
	if L.get("space", "local") == "local" and travel > radius * 1.25:
		out.append(_m("warning", lid, "/bounds_radius", "layer '%s' particles may travel %sm, beyond bounds_radius %sm; they can be culled while visible" % [lid, _n(travel), _n(radius)],
			"raise bounds_radius to about %s" % _n(ceilf(travel * 10.0) / 10.0)))
	if L.has("color") and L.color.has("over_life"):
		_check_life(L.color.over_life, lp + "/color/over_life", lid, out)
	if L.has("size") and L.size.has("over_life"):
		_check_life(L.size.over_life, lp + "/size/over_life", lid, out)
	var inten = L.get("color", {}).get("intensity", 1.0)
	if not SwValues.is_param(inten) and float(inten) > SATURATED_INTENSITY:
		out.append(_m("warning", lid, lp + "/color/intensity", "layer '%s' intensity %s washes saturated colors toward white under tone mapping" % [lid, _n(float(inten))],
			"keep intensity at or below %s and let glow carry brightness" % _n(SATURATED_INTENSITY)))
	var refract := String(L.get("material", {}).get("shader", "")) == "refract"
	if L.get("material", {}).has("gradient_map") or refract:
		var col: Dictionary = L.get("color", {})
		var tinted := col.has("base") and not _is_white(col.base)
		for p in col.get("over_life", []):
			tinted = tinted or not _is_white(p[1])
		if tinted and refract:
			out.append(_m("warning", lid, lp + "/color", "layer '%s': refract ignores the colors of color.base and color.over_life; only their alpha fades the distortion" % lid,
				"set the colors to #ffffff; tint the bent image with material color"))
		elif tinted:
			out.append(_m("warning", lid, lp + "/color", "layer '%s': with gradient_map the colors of color.base and color.over_life are ignored; only their alpha applies" % lid,
				"set the colors to #ffffff and put the hues into gradient_map.stops; use heat_over_life to cool particles down"))
	if motion.has("turbulence"):
		var tb: Dictionary = motion.turbulence
		var min_f: float = SwRegistry.CORE.particles.TURB_MIN_FEATURE
		if float(tb.get("scale", 1.0)) < min_f:
			out.append(_m("warning", lid, lp + "/motion/turbulence/scale", "layer '%s': turbulence features smaller than %sm are not possible; %sm is used" % [lid, _n(min_f), _n(min_f)],
				"raise scale to %s or more" % _n(min_f)))
		if speed.y <= 0.0 and not motion.has("gravity") and not motion.has("radial_speed"):
			out.append(_m("warning", lid, lp + "/motion/turbulence", "layer '%s': turbulence only turns moving particles; these do not move" % lid,
				"give them motion.speed or gravity"))
		if tb.has("over_life"):
			_check_life(tb.over_life, lp + "/motion/turbulence/over_life", lid, out)
	if motion.has("orbit"):
		var ob := SwValues.range_of(motion.orbit)
		if maxf(absf(ob.x), absf(ob.y)) < MIN_ORBIT_DEG:
			out.append(_m("warning", lid, lp + "/motion/orbit", "layer '%s': orbit below %s degrees per second has no effect" % [lid, _n(MIN_ORBIT_DEG)], "use at least 30 for a visible swirl, or remove orbit"))
	if L.get("instancing", "instance") == "shared":
		out.append(_m("info", lid, lp + "/instancing", "layer '%s' uses experimental shared instancing" % lid, "only particle layers can be shared; mesh and light layers stay per instance"))


static func _check_mesh(L: Dictionary, lp: String, lid: String, out: Array[Dictionary]) -> void:
	var anim: Dictionary = L.get("animate", {})
	var start := float(L.get("start", 0.0))
	for name in anim:
		_check_keys(anim[name]["keys"], "%s/animate/%s/keys" % [lp, name], lid, float(L.get("duration", 1e9)), out)
	var shader: String = L.material.get("shader", "")
	if anim.has("erosion") and not L.material.has("erosion"):
		out.append(_m("warning", lid, lp + "/animate/erosion", "layer '%s' animates erosion but its material has no erosion" % lid, "add material.erosion (for example {\"softness\": 0.1})"))
	if anim.has("progress") and not shader in ["dissolve", "sweep", "flipbook"]:
		out.append(_m("warning", lid, lp + "/animate/progress", "layer '%s' animates progress but shader '%s' does not use it" % [lid, shader], "use dissolve, sweep or flipbook, or remove the track"))
	var bb: String = L.get("billboard", "none")
	if bb != "none" and String(L.get("mesh", "")) == "lib:plane":
		out.append(_m("warning", lid, lp + "/billboard", "layer '%s': lib:plane lies flat, so billboard '%s' turns it edge-on to the camera" % [lid, bb],
			"use lib:quad for a camera-facing card, or remove billboard for a ground decal"))
	var inten = L.material.get("intensity", 1.0)
	if not SwValues.is_param(inten) and float(inten) > 8.0:
		out.append(_m("warning", lid, lp + "/material/intensity", "layer '%s' intensity %s is very high; expect a white blown-out shape" % [lid, _n(float(inten))], "try 2-6"))


static func _check_material(m: Dictionary, mp: String, lid: String, out: Array[Dictionary], layer_type: String = "particles") -> void:
	var shader: String = m.shader
	if shader == "custom":
		if not m.has("path"):
			out.append(_m("error", lid, mp + "/path", "layer '%s': custom shader needs a res:// path" % lid, "add \"path\": \"res://...gdshader\" or use a template"))
		elif not ResourceLoader.exists(m.path):
			out.append(_m("error", lid, mp + "/path", "layer '%s': custom shader %s does not exist" % [lid, m.path], "create the shader first; effect files never create code"))
		else:
			out.append(_m("warning", lid, mp + "/shader", "layer '%s' uses a custom shader; its inputs are not validated" % lid, "prefer a template unless the look needs code"))
		return
	if m.has("path"):
		out.append(_m("error", lid, mp + "/path", "layer '%s': path is only allowed with shader: custom" % lid, "remove path"))
	if m.has("blend") and shader in ["unlit_additive", "unlit_alpha", "refract"]:
		out.append(_m("warning", lid, mp + "/blend", "layer '%s': %s has a fixed blend mode; blend is ignored" % [lid, shader], "remove blend or use another template"))
	for k in TEMPLATE_ONLY:
		if m.has(k) and not shader in TEMPLATE_ONLY[k] and not (k == "flipbook"):
			out.append(_m("warning", lid, "%s/%s" % [mp, k], "layer '%s': %s is ignored by shader '%s'" % [lid, k, shader], "use one of %s or remove %s" % [", ".join(TEMPLATE_ONLY[k]), k]))
	for k in ["texture", "noise"]:
		if m.has(k):
			var r := SwLibrary.texture(m[k])
			if r.resource == null:
				out.append(_m("error", lid, "%s/%s" % [mp, k], "layer '%s': %s" % [lid, r.error], "pick an id from the catalog"))
	if m.has("soft"):
		out.append(_m("info", lid, mp + "/soft", "layer '%s': soft particles need the depth texture (Forward+ and Mobile only)" % lid, "they render hard-edged on Compatibility"))
	for i in m.get("distort", []).size():
		var d: Dictionary = m.distort[i]
		if d.has("noise") and SwLibrary.texture(d.noise).resource == null:
			out.append(_m("error", lid, "%s/distort/%d/noise" % [mp, i], "layer '%s': %s" % [lid, SwLibrary.texture(d.noise).error], "pick a noise texture from the catalog"))
	var ero: Dictionary = m.get("erosion", {})
	if m.has("erosion"):
		if ero.has("over_life") and layer_type != "particles":
			out.append(_m("error", lid, mp + "/erosion/over_life", "layer '%s': erosion.over_life is for particles; a %s layer has no particle age" % [lid, layer_type],
				"remove over_life and animate the amount with animate.erosion keys"))
		if layer_type in ["trail", "decal"]:
			out.append(_m("warning", lid, mp + "/erosion", "layer '%s': a %s has no erosion clock, so erosion has no effect" % [lid, layer_type], "remove erosion"))
		if ero.has("over_life"):
			_check_life(ero.over_life, mp + "/erosion/over_life", lid, out)
		if float(ero.get("softness", 0.1)) < 0.02 and float(ero.get("noise", 0.0)) <= 0.0:
			out.append(_m("info", lid, mp + "/erosion/softness", "layer '%s': a very hard erosion edge on a smooth texture looks like a shrinking cut-out" % lid,
				"raise softness to 0.05-0.2 or add erosion.noise"))
	if shader == "refract":
		var rf: Dictionary = m.get("refract", {})
		if m.has("gradient_map"):
			out.append(_m("warning", lid, mp + "/gradient_map", "layer '%s': refract draws the scene behind it, so gradient_map is ignored" % lid, "remove gradient_map; tint with color and intensity"))
		if String(rf.get("mode", "noise")) == "radial":
			for k in ["noise", "scale", "scroll"]:
				if rf.has(k):
					out.append(_m("warning", lid, "%s/refract/%s" % [mp, k], "layer '%s': refract.%s only applies to mode noise" % [lid, k], "remove it or use mode noise"))
		if rf.has("noise") and SwLibrary.texture(rf.noise).resource == null:
			out.append(_m("error", lid, mp + "/refract/noise", "layer '%s': %s" % [lid, SwLibrary.texture(rf.noise).error], "pick a noise texture from the catalog"))
		if float(rf.get("strength", 0.05)) <= 0.0:
			out.append(_m("warning", lid, mp + "/refract/strength", "layer '%s': refract strength 0 bends nothing" % lid, "use 0.02-0.08 for haze, 0.05-0.15 for shockwaves"))
	if m.has("gradient_map"):
		var gm: Dictionary = m.gradient_map
		var names := SwBuilderUtil.ramp_params(m)
		if names.size() > SwShaderGen.MAX_RAMP_PARAMS:
			out.append(_m("error", lid, mp + "/gradient_map/stops", "layer '%s': gradient_map stops use %d parameters (%s); at most %d are supported" % [lid, names.size(), ", ".join(names), SwShaderGen.MAX_RAMP_PARAMS],
				"use fixed colors for the other stops"))
		if m.has("color"):
			out.append(_m("warning", lid, mp + "/color", "layer '%s': material color is ignored with gradient_map; the ramp decides the color" % lid, "move the color into gradient_map.stops"))
		if gm.has("heat_over_life") and layer_type != "particles":
			out.append(_m("warning", lid, mp + "/gradient_map/heat_over_life", "layer '%s': heat_over_life is for particles; it is ignored on a %s layer" % [lid, layer_type], "remove heat_over_life"))
		_check_life(gm.stops, mp + "/gradient_map/stops", lid, out)


static func _check_keys(keys: Array, ptr: String, lid: String, layer_duration: float, out: Array[Dictionary]) -> void:
	var prev := -1.0
	for i in keys.size():
		var t := float(keys[i][0])
		if t < prev:
			out.append(_m("error", lid, "%s/%d/0" % [ptr, i], "layer '%s': key times must increase (%s after %s)" % [lid, _n(t), _n(prev)], "sort the keys by time"))
		prev = t
		if t > layer_duration + 0.0001:
			out.append(_m("warning", lid, "%s/%d/0" % [ptr, i], "layer '%s': key at %ss is after the layer ends (%ss)" % [lid, _n(t), _n(layer_duration)], "keys are on the layer's own clock; move it before the layer's duration"))


static func _check_life(points: Array, ptr: String, lid: String, out: Array[Dictionary]) -> void:
	var prev := -1.0
	for i in points.size():
		var t := float(points[i][0])
		if t < prev:
			out.append(_m("error", lid, "%s/%d/0" % [ptr, i], "layer '%s': over_life points must be sorted by t" % lid, "sort the points by t"))
		prev = t


static func _check_params(node: Variant, ptr: String, lid: String, params: Dictionary, used: Dictionary, out: Array[Dictionary], field: String = "") -> void:
	if node is Dictionary:
		for k in node:
			if k == "ext":
				continue
			_check_params(node[k], "%s/%s" % [ptr, k], lid, params, used, out, k)
	elif node is Array:
		for i in node.size():
			_check_params(node[i], "%s/%d" % [ptr, i], lid, params, used, out, field)
	elif SwValues.is_param(node):
		var name := SwValues.param_name(node)
		if not params.has(name):
			out.append(_m("error", lid, ptr, "layer '%s' uses $%s, which is not declared" % [lid, name], "declare it under params or use a literal value"))
			return
		used[name] = true
		var want := "color" if (field in ["color", "base", "edge_color", "over_life", "keys", "stops"]) else "float"
		if field == "keys" or field == "over_life":
			want = "color"
		if params[name].type != want:
			out.append(_m("error", lid, ptr, "layer '%s': $%s is a %s parameter but this field needs a %s" % [lid, name, params[name].type, want], "bind a %s parameter here" % want))


## Warns when a large fire, smoke or magic element fades out by alpha alone.
static func _check_erosion_wanted(data: Dictionary, L: Dictionary, lp: String, lid: String, out: Array[Dictionary]) -> void:
	var m: Dictionary = L.material
	var shader := String(m.get("shader", ""))
	if m.has("erosion") or shader in ["custom", "dissolve", "refract"] or not (String(L.type) in ["particles", "mesh", "beam"]):
		return
	var tex_tags: Array = SwLibrary.texture_tags(m.get("texture", ""))
	for t in POINT_TAGS:
		if t in tex_tags:
			return
	var hit := ""
	for t in EROSION_TAGS:
		if t in tex_tags or t in data.get("tags", []):
			hit = t
			break
	if hit == "" or SwReadability._extent(L) < EROSION_MIN_SIZE:
		return
	var end_alpha := 1.0
	var fade_time := 0.0
	var ptr := lp
	if String(L.type) == "particles":
		var ol: Array = L.get("color", {}).get("over_life", [])
		if not ol.is_empty():
			var last: Array = ol[ol.size() - 1]
			end_alpha = float(last[2]) if last.size() > 2 else 1.0
			var before: Array = ol[maxi(ol.size() - 2, 0)]
			fade_time = (float(last[0]) - float(before[0])) * SwValues.range_of(L.lifetime).y
		ptr = lp + "/color/over_life"
	else:
		var anim: Dictionary = L.get("animate", {})
		if anim.has("alpha"):
			var keys: Array = anim.alpha["keys"]
			end_alpha = float(keys[keys.size() - 1][1])
			fade_time = float(keys[keys.size() - 1][0]) - float(keys[maxi(keys.size() - 2, 0)][0])
		ptr = lp + "/animate/alpha"
	if end_alpha > 0.1 or fade_time < EROSION_MIN_FADE:
		return
	var particles := String(L.type) == "particles"
	var how := "\"over_life\": [[0, 0], [0.5, 0.15], [1, 1]], " if particles else ""
	out.append(_m("warning", lid, ptr, "layer '%s' (%s) fades out by alpha only; it turns transparent as a whole, which reads as procedural" % [lid, hit],
		"add material.erosion ({%s\"softness\": 0.15, \"noise\": 0.5} with a distort layer) so it burns away from its thin parts%s" % [how, "" if particles else ", and animate.erosion to 1 at the end"]))


static func _is_white(c: Variant) -> bool:
	return c is String and not SwValues.is_param(c) and Color.html(c).is_equal_approx(Color.WHITE)


static func _m(severity: String, layer: String, pointer: String, message: String, fix: String) -> Dictionary:
	return {"severity": severity, "layer": layer, "pointer": pointer, "message": message, "fix": fix}


static func _n(v: float) -> String:
	return str(snappedf(v, 0.001))
