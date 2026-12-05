@tool
class_name SwReadability
extends RefCounted
## Readability checks: an effect is a gameplay message first and decoration second.
## The rules follow Riot's public VFX guide for League of Legends (2017), restated in
## docs/design-guide/01-principles.md: one primary element carries the message and
## outshines the secondary ones, complementary hues never compete for focus, areas are
## shown at their true size on the ground, loudness matches the effect's importance,
## and every element dissipates instead of popping off or lingering at full opacity.
## Called by SwLint.run; uses the same message format.

const DRAWN := ["particles", "mesh", "beam", "trail", "decal"]
const IMPORTANCE := ["ambient", "basic", "defensive", "damage", "major", "ultimate"]
## Hue distance (HSV degrees) from which two hues count as complementary. The guide's
## pairs red/green, yellow/violet and orange/blue are 126-156 degrees apart.
const COMPLEMENT_DEG := 120.0
## Saturation and value from which a color counts as a strong hue.
const STRONG_SAT := 0.45
const STRONG_VAL := 0.3


static func run(data: Dictionary, out: Array[Dictionary]) -> void:
	var params: Dictionary = data.get("params", {})
	var loop: bool = data.get("loop", false)
	var duration := float(data.duration)
	var looks := []
	var layers: Array = data.layers
	for i in layers.size():
		var L: Dictionary = layers[i]
		if not (String(L.type) in DRAWN) or not L.get("enabled", true):
			continue
		# Refraction draws no light of its own: it has no loudness, hue or role, but it
		# still must not pop off.
		if not is_refract(L):
			var look := _look(L, params)
			look["index"] = i
			look["layer"] = L
			looks.append(look)
			_check_extremes(L, look, i, out)
		if not loop:
			_check_dissipation(L, i, duration, out)
		_check_dynamic(L, i, out)
	_check_roles(looks, out)
	_check_complements(looks, out)
	if data.has("importance"):
		_check_importance(data, looks, out)
	if data.has("area"):
		_check_area(data, out)


## Peak appearance of a drawn layer: the color at its loudest moment, how bright it is
## (max channel times intensity, HDR) and its peak opacity.
static func _look(L: Dictionary, params: Dictionary) -> Dictionary:
	var samples := []  # [color, alpha, intensity]
	var mat: Dictionary = L.get("material", {})
	var mcol := SwValues.color(mat.get("color"), params)
	var gmap := mat.has("gradient_map")
	if gmap:
		# The ramp decides the color; its body (the middle of the ramp) is what most of
		# the element shows.
		mcol = _ramp_color(mat.gradient_map.stops, 0.5, params)
	var minten := SwValues.number(mat.get("intensity", 1.0), params, 1.0)
	match String(L.type):
		"particles":
			var c: Dictionary = L.get("color", {})
			var base := Color.WHITE if gmap else SwValues.color(c.get("base"), params)
			var inten := SwValues.number(c.get("intensity", 1.0), params, 1.0) * minten
			if c.has("over_life"):
				for p in c.over_life:
					var a := float(p[2]) if p.size() > 2 else 1.0
					var pc := Color.WHITE if gmap else SwValues.color(p[1], params)
					samples.append([base * pc * mcol, a, inten])
			else:
				samples.append([base * mcol, 1.0, inten])
		"decal":
			var col := SwValues.color(L.get("color"), params)
			var em := float(L.get("emission", 0.0))
			samples.append([col, _peak(L, "alpha", 1.0), maxf(1.0, em)])
		_:
			var amul := _peak(L, "alpha", 1.0)
			if L.has("alpha_over_length"):
				amul = 0.0
				for q in L.alpha_over_length:
					amul = maxf(amul, float(q[1]))
			var imul := _peak(L, "intensity", 1.0)
			var anim: Dictionary = L.get("animate", {})
			if anim.has("color"):
				for k in anim.color["keys"]:
					samples.append([mcol * SwValues.color(k[1], params), amul, minten * imul])
			else:
				samples.append([mcol, amul, minten * imul])
	var best: Array = samples[0]
	var best_loud := -1.0
	var peak_alpha := 0.0
	var max_sat := 0.0
	for s in samples:
		var col: Color = s[0]
		var loud := maxf(col.r, maxf(col.g, col.b)) * float(s[2]) * float(s[1])
		peak_alpha = maxf(peak_alpha, float(s[1]))
		if float(s[1]) > 0.2:
			max_sat = maxf(max_sat, col.s)
		if loud > best_loud:
			best_loud = loud
			best = s
	var bc: Color = best[0]
	return {"id": String(L.id), "color": bc, "alpha": peak_alpha, "loud": best_loud,
		"sat": bc.s, "max_sat": max_sat, "role": String(L.get("role", "")),
		"bright": maxf(bc.r, maxf(bc.g, bc.b)) * float(best[2]), "extent": _extent(L)}


## Color of gradient-map stops at density t (linear blend between neighbours).
static func _ramp_color(stops: Array, t: float, params: Dictionary) -> Color:
	var prev: Array = stops[0]
	for s in stops:
		if float(s[0]) >= t:
			var span := float(s[0]) - float(prev[0])
			var f := 0.0 if span <= 0.0 else (t - float(prev[0])) / span
			return SwValues.color(prev[1], params).lerp(SwValues.color(s[1], params), f)
		prev = s
	return SwValues.color(prev[1], params)


## Rough size in meters of one element of the layer at its largest: a particle, the
## mesh, the beam or trail width, the decal footprint.
static func _extent(L: Dictionary) -> float:
	match String(L.type):
		"particles":
			var size: Dictionary = L.get("size", {})
			var base := SwValues.range_of(size.get("base", 0.1), 0.1).y
			var mul := 1.0
			if size.has("over_life"):
				mul = 0.0
				for p in size.over_life:
					mul = maxf(mul, float(p[1]))
			return base * mul
		"beam", "trail":
			return float(L.get("width", 0.2)) * _peak(L, "width", 1.0)
		"decal":
			var s = L.get("size", 1.0)
			return maxf(float(s[0]), float(s[2])) if s is Array else float(s)
		_:
			var s = L.get("size", 1.0)
			var base := maxf(float(s[0]), maxf(float(s[1]), float(s[2]))) if s is Array else float(s)
			return base * _peak(L, "scale", 1.0)


## Largest key value of an animate track, or the fallback when there is none.
static func _peak(L: Dictionary, track: String, fallback: float) -> float:
	var anim: Dictionary = L.get("animate", {})
	if not anim.has(track):
		return fallback
	var m := 0.0
	for k in anim[track]["keys"]:
		var v = k[1]
		if v is Array:
			m = maxf(m, maxf(float(v[0]), maxf(float(v[1]), float(v[2]))))
		elif not (v is String):
			m = maxf(m, float(v))
	return m


static func _check_roles(looks: Array, out: Array[Dictionary]) -> void:
	var primaries := looks.filter(func(l): return l.role == "primary")
	var secondaries := looks.filter(func(l): return l.role == "secondary")
	if primaries.is_empty():
		if not secondaries.is_empty():
			out.append(SwLint._m("warning", "", "/layers", "layers are marked secondary but none is primary",
				"mark the layer that carries the gameplay message (where, how big, when) with role: primary"))
		return
	var top: Dictionary = primaries[0]
	for p in primaries:
		if p.loud > top.loud:
			top = p
	var big := 0.0
	for p in primaries:
		big = maxf(big, p.extent)
	for s in secondaries:
		var ptr := "/layers/%d/role" % s.index
		# Small, bright flecks are a normal secondary; only elements of comparable
		# size compete with the primary.
		if s.extent < 0.5 * big:
			continue
		if s.loud > top.loud * 1.05:
			out.append(SwLint._m("warning", s.id, ptr,
				"secondary layer '%s' is louder (value x opacity %s) than the primary '%s' (%s); it steals the focus" % [s.id, SwLint._n(s.loud), top.id, SwLint._n(top.loud)],
				"lower its intensity, alpha or brightness, or make it the primary"))
		elif s.alpha >= 0.95 and s.loud > top.loud * 0.5:
			out.append(SwLint._m("info", s.id, ptr,
				"secondary layer '%s' reaches full opacity; secondary elements read best transparent and soft" % s.id,
				"keep its peak alpha below about 0.7"))


static func _check_complements(looks: Array, out: Array[Dictionary]) -> void:
	var strong := looks.filter(func(l): return l.sat >= STRONG_SAT and l.color.v >= STRONG_VAL and l.alpha > 0.2)
	var reported := {}
	for i in strong.size():
		for j in range(i + 1, strong.size()):
			var a: Dictionary = strong[i]
			var b: Dictionary = strong[j]
			var d := absf(a.color.h - b.color.h) * 360.0
			d = minf(d, 360.0 - d)
			if d < COMPLEMENT_DEG:
				continue
			# One of them may be a quiet secondary: desaturated or transparent.
			var quiet := func(l: Dictionary) -> bool:
				return l.role == "secondary" and (l.sat < 0.6 or l.alpha < 0.6)
			if quiet.call(a) or quiet.call(b):
				continue
			var key := "%s|%s" % [a.id, b.id]
			if reported.has(key):
				continue
			reported[key] = true
			out.append(SwLint._m("warning", b.id, "/layers/%d" % b.index,
				"'%s' and '%s' use complementary hues (%d degrees apart) at full strength; opposite hues compete for focus" % [a.id, b.id, roundi(d)],
				"keep one dominant hue: move one toward an analogous hue, or make it role: secondary with lower saturation and alpha"))


static func _check_extremes(L: Dictionary, look: Dictionary, i: int, out: Array[Dictionary]) -> void:
	var c: Color = look.color
	var lp := "/layers/%d" % i
	if c.s >= 0.98 and c.v >= 0.98 and look.alpha > 0.2:
		out.append(SwLint._m("info", look.id, lp,
			"layer '%s' peaks at a fully saturated color (%s); 100%% saturation reads as UI or team colors rather than magic" % [look.id, c.to_html(false)],
			"pull saturation to about 85-90% and let value carry the intensity"))
	var mat: Dictionary = L.get("material", {})
	var alpha_blend := String(mat.get("shader", "")) == "unlit_alpha" or String(mat.get("blend", "")) == "alpha"
	if alpha_blend and c.v <= 0.02 and look.alpha > 0.3:
		out.append(SwLint._m("info", look.id, lp,
			"layer '%s' is pure black; 0%% value reads as a hole in the scene, not as smoke or shadow" % look.id,
			"use a dark tinted color with some value (for example #2a2420)"))


## One-shot elements should fade out (by alpha or size), not vanish at full strength.
static func _check_dissipation(L: Dictionary, i: int, duration: float, out: Array[Dictionary]) -> void:
	var lp := "/layers/%d" % i
	var lid := String(L.id)
	match String(L.type):
		"particles":
			var col: Dictionary = L.get("color", {})
			var a_end := 1.0
			if col.has("over_life"):
				var last: Array = col.over_life[col.over_life.size() - 1]
				a_end = float(last[2]) if last.size() > 2 else 1.0
			var ero: Dictionary = L.get("material", {}).get("erosion", {})
			if L.get("material", {}).has("erosion"):
				var eol: Array = ero.get("over_life", [[0, 0], [1, 1]])
				if float(eol[eol.size() - 1][1]) >= 0.95:
					a_end = 0.0  # eroded away completely
			var s_end := 1.0
			var size: Dictionary = L.get("size", {})
			if size.has("over_life"):
				s_end = float(size.over_life[size.over_life.size() - 1][1])
			if a_end > 0.1 and s_end > 0.2:
				out.append(SwLint._m("warning", lid, lp + "/color/over_life",
					"particles of '%s' end their life at alpha %s and full size, so they pop off instead of dissipating" % [lid, SwLint._n(a_end)],
					"end color.over_life at alpha 0, or end size.over_life at 0"))
		"mesh", "beam", "decal":
			var anim: Dictionary = L.get("animate", {})
			var end_alpha := 1.0
			if anim.has("alpha"):
				var keys: Array = anim.alpha["keys"]
				end_alpha = float(keys[keys.size() - 1][1])
			var mat: Dictionary = L.get("material", {})
			if String(mat.get("shader", "")) == "dissolve" and anim.has("progress"):
				var pk: Array = anim.progress["keys"]
				end_alpha = minf(end_alpha, 1.0 - float(pk[pk.size() - 1][1]))
			if mat.has("erosion") and anim.has("erosion"):
				var ek: Array = anim.erosion["keys"]
				end_alpha = minf(end_alpha, 1.0 - float(ek[ek.size() - 1][1]))
			var end_scale := 1.0
			var strack := "width" if L.type == "beam" else "scale"
			if anim.has(strack):
				var sk: Array = anim[strack]["keys"]
				var v = sk[sk.size() - 1][1]
				end_scale = float(v) if not (v is Array) else maxf(float(v[0]), maxf(float(v[1]), float(v[2])))
			if end_alpha > 0.1 and end_scale > 0.2:
				out.append(SwLint._m("warning", lid, lp + "/animate",
					"'%s' is cut off at alpha %s when its time is up; it pops instead of dissipating" % [lid, SwLint._n(end_alpha)],
					"animate alpha to 0 at the end (fade the outro, lower in value than the main beat)"))
			elif anim.has("alpha"):
				_check_linger(L, i, out)


## A layer that holds near full opacity for long dominates the screen.
static func _check_linger(L: Dictionary, i: int, out: Array[Dictionary]) -> void:
	var keys: Array = L.animate.alpha["keys"]
	var held := 0.0
	for k in range(1, keys.size()):
		if float(keys[k - 1][1]) >= 0.9 and float(keys[k][1]) >= 0.9:
			held += float(keys[k][0]) - float(keys[k - 1][0])
	var span := float(keys[keys.size() - 1][0]) - float(keys[0][0])
	if held > 0.5 and held > 0.4 * span:
		out.append(SwLint._m("info", String(L.id), "/layers/%d/animate/alpha" % i,
			"'%s' holds near full opacity for %ss; opaque, lingering elements hide everything around them" % [L.id, SwLint._n(held)],
			"fade sooner and keep some transparency even at the peak"))


## Bursting scale and width tracks read harder with an ease-out than linearly.
static func _check_dynamic(L: Dictionary, i: int, out: Array[Dictionary]) -> void:
	if not (String(L.type) in ["mesh", "beam"]):
		return
	var anim: Dictionary = L.get("animate", {})
	for name in ["scale", "width"]:
		if not anim.has(name):
			continue
		var tr: Dictionary = anim[name]
		var keys: Array = tr["keys"]
		if keys.size() < 2 or String(tr.get("ease", "linear")) != "linear":
			continue
		var a = keys[0][1]
		var b = keys[1][1]
		if a is Array or b is Array or float(b) <= float(a) * 1.5:
			continue
		out.append(SwLint._m("info", String(L.id), "/layers/%d/animate/%s/ease" % [i, name],
			"'%s' grows linearly; a linear burst feels soft and lingers" % L.id,
			"use ease out_quad, out_cubic or out_expo: fast start, long settle"))


static func _check_importance(data: Dictionary, looks: Array, out: Array[Dictionary]) -> void:
	var tier := String(data.importance)
	var radius := float(data.get("bounds_radius", 1.5))
	var main := looks.filter(func(l): return l.role == "primary")
	if main.is_empty():
		main = looks
	if main.is_empty():
		return
	var alpha := 0.0
	var sat := 0.0
	var bright := 0.0
	for l in main:
		alpha = maxf(alpha, l.alpha)
		sat = maxf(sat, l.max_sat)
		bright = maxf(bright, l.bright)
	var p := "/importance"
	match tier:
		"ambient":
			if alpha > 0.75:
				out.append(SwLint._m("warning", "", p, "ambient effects stay faint (peak alpha %s); they must never compete with gameplay effects" % SwLint._n(alpha),
					"keep peak alpha below about 0.6, shapes soft and motion subtle"))
			if bright > 2.5:
				out.append(SwLint._m("info", "", p, "ambient effect is bright (%s); idle elements should not draw the eye" % SwLint._n(bright), "lower intensity"))
		"basic":
			if radius > 1.5:
				out.append(SwLint._m("warning", "", p, "basic effects are small; bounds_radius %sm is the size of a spell" % SwLint._n(radius),
					"keep it at or below about 1.5 m so bigger abilities stay louder"))
		"defensive":
			if sat > 0.75 and alpha > 0.8:
				out.append(SwLint._m("warning", "", p, "defensive effects are quieter than damage: this one is saturated (%s) and opaque (%s)" % [SwLint._n(sat), SwLint._n(alpha)],
					"lower saturation or opacity, soften the shapes"))
		"damage", "major", "ultimate":
			if alpha < 0.6:
				out.append(SwLint._m("warning", "", p, "%s effects need an opaque, clear primary; peak alpha is %s" % [tier, SwLint._n(alpha)],
					"raise the primary's alpha toward 1"))
			if sat < 0.3:
				out.append(SwLint._m("info", "", p, "%s effects usually carry a saturated hue; the primary's saturation peaks at %s" % [tier, SwLint._n(sat)],
					"give the primary a clear hue around a white-hot core"))
			if tier == "ultimate" and radius < 2.0:
				out.append(SwLint._m("info", "", p, "ultimates are the largest effects; bounds_radius is %sm" % SwLint._n(radius), "scale it up"))


static func _check_area(data: Dictionary, out: Array[Dictionary]) -> void:
	var area: Dictionary = data.area
	var shape := String(area.get("shape", "circle"))
	var reach := 0.0
	if shape == "circle":
		if not area.has("radius"):
			out.append(SwLint._m("error", "", "/area", "a circle area needs radius", "set area.radius in meters"))
			return
		reach = float(area.radius)
	else:
		if not area.has("size"):
			out.append(SwLint._m("error", "", "/area", "a rect area needs size [width, length]", "set area.size in meters"))
			return
		reach = Vector2(float(area.size[0]) * 0.5, float(area.size[1])).length()
	if reach > float(data.get("bounds_radius", 1.5)) + 0.001:
		out.append(SwLint._m("warning", "", "/bounds_radius", "bounds_radius is smaller than the gameplay area (%sm); the edge of the area can be culled" % SwLint._n(reach),
			"raise bounds_radius to at least %s" % SwLint._n(reach)))
	var ground := false
	for L in data.layers:
		if _on_ground(L):
			ground = true
			break
	if not ground:
		out.append(SwLint._m("warning", "", "/area",
			"nothing marks the gameplay area at ground level; tall or camera-facing shapes misreport where an area ends",
			"add a decal or a flat ring or plane sized to the area, as role: primary"))


static func is_refract(L: Dictionary) -> bool:
	return String(L.get("material", {}).get("shader", "")) == "refract"


static func _on_ground(L: Dictionary) -> bool:
	if is_refract(L):
		return false
	match String(L.get("type")):
		"decal":
			return true
		"trail":
			return L.get("align", "camera") == "flat"
		"mesh":
			if String(L.get("billboard", "none")) != "none":
				return false
			var m = L.get("mesh")
			if m is Dictionary:
				return String(m.get("proc")) in ["ring", "disc", "plane"]
			return String(m) == "lib:plane"
	return false
