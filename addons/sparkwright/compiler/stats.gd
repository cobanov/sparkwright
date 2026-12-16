@tool
class_name SwStats
extends RefCounted
## Analytic statistics for an effect document (format 0, already validated):
## emitters, draw calls, lights, expected live particles over time and an overdraw
## estimate. No rendering; used by `sparkwright stats`, by render metrics and by
## performance budgets in CI.
##
## Overdraw estimate: the summed area of every live sprite and mesh (m², facing the
## camera) divided by the effect's footprint, pi * bounds_radius^2. 1.0 means the
## footprint is covered once on average; additive effects above ~6 get expensive on
## mobile GPUs.

const SAMPLES := 24  # per axis for birth time x lifetime integration


static func analyze(doc: Dictionary, step: float = 1.0 / 30.0) -> Dictionary:
	if doc.has("phases"):
		var phases := preload("res://addons/sparkwright/compiler/phases.gd")
		var issues: Array[Dictionary] = []
		var spans := phases.resolve(doc, issues)
		if issues.is_empty():
			doc = phases.schedule(doc, spans)
	var duration := float(doc.duration)
	var end_t := duration
	var emitters := 0
	var meshes := 0
	var lights := 0
	var trails := 0
	var decals := 0
	var max_particles := 0
	var layers := []
	for L in doc.layers:
		if not L.get("enabled", true):
			continue
		match String(L.type):
			"particles":
				emitters += 1
				var em := _emission_model(L, duration)
				max_particles += em.amount
				end_t = maxf(end_t, em.birth_end + em.lt_max)
				layers.append(em)
			"form":
				# GPU deformation has no static projected area.
				meshes += 1
			"mesh":
				meshes += 1
				layers.append(_mesh_model(L, duration))
			"light":
				lights += 1
			"beam":
				meshes += 1
				var bl := SwValues.vec3(L.get("from"), Vector3.ZERO).distance_to(SwValues.vec3(L.to, Vector3.ZERO))
				var bs := float(L.get("start", 0.0))
				layers.append({"kind": "mesh", "start": bs, "end": bs + float(L.get("duration", duration - bs)),
					"area": bl * float(L.get("width", 0.2)), "scale": [], "alpha": L.get("animate", {}).get("alpha", {}).get("keys", [])})
			"trail":
				# One draw call; its area depends on how fast the effect moves, so it is
				# not counted in overdraw.
				trails += 1
				var ts := float(L.get("start", 0.0))
				end_t = maxf(end_t, minf(ts + float(L.get("duration", duration - ts)), duration) + float(L.lifetime))
			"decal":
				decals += 1
	var series := []
	var peak_particles := 0.0
	var peak_time := 0.0
	var peak_overdraw := 0.0
	var peak_area := 0.0
	var radius := float(doc.get("bounds_radius", 1.5))
	var footprint := PI * radius * radius
	var t := 0.0
	while t <= end_t + 1e-6:
		var alive := 0.0
		var area := 0.0
		for m in layers:
			if m.kind == "particles":
				var r := _particles_at(m, t)
				alive += r.x
				area += r.y
			else:
				area += _mesh_area_at(m, t)
		var od := area / footprint
		series.append({"t": snappedf(t, 0.0001), "particles": snappedf(alive, 0.1), "area_m2": snappedf(area, 0.01), "overdraw": snappedf(od, 0.01)})
		if alive > peak_particles:
			peak_particles = alive
			peak_time = t
		peak_overdraw = maxf(peak_overdraw, od)
		peak_area = maxf(peak_area, area)
		t += step
	return {
		"emitters": emitters,
		"meshes": meshes,
		"lights": lights,
		"trails": trails,
		"decals": decals,
		"draw_calls": emitters + meshes + trails,
		"max_particles": max_particles,
		"peak_particles": int(ceil(peak_particles)),
		"peak_time": snappedf(peak_time, 0.001),
		"peak_overdraw": snappedf(peak_overdraw, 0.01),
		"peak_sprite_area_m2": snappedf(peak_area, 0.01),
		"end_time": snappedf(end_t, 0.001),
		"series": series,
	}


static func _emission_model(L: Dictionary, duration: float) -> Dictionary:
	var em := preload("res://addons/sparkwright/compiler/builders/particles_builder.gd").emission(L)
	var lt := SwValues.range_of(L.lifetime)
	var start := float(L.get("start", 0.0))
	var size: Dictionary = L.get("size", {})
	var base := SwValues.range_of(size.get("base", 0.1))
	var stretch := 1.0
	var motion: Dictionary = L.get("motion", {})
	if motion.get("align", "none") == "velocity":
		stretch = float(motion.get("stretch", 4.0))
	var count := float(em.amount)
	var birth_end := start
	if em.one_shot:
		birth_end = start + float(em.get("emit_time", 0.0))
	else:
		birth_end = start + float(L.get("duration", maxf(duration - start, 0.0)))
	return {
		"kind": "particles", "one_shot": em.one_shot, "count": count, "rate": float(em.get("rate", 0.0)),
		"amount": int(em.amount), "start": start, "birth_end": birth_end,
		"lt_min": lt.x, "lt_max": lt.y,
		# Mean of size^2 for a uniform base size, times the stretch factor.
		"area0": (base.x * base.x + base.x * base.y + base.y * base.y) / 3.0 * stretch,
		"curve": size.get("over_life", [[0, 1], [1, 1]]),
	}


## Expected (alive count, summed area) at time t.
static func _particles_at(m: Dictionary, t: float) -> Vector2:
	if t < m.start:
		return Vector2.ZERO
	var alive := 0.0
	var area := 0.0
	var span: float = m.birth_end - m.start
	var n := SAMPLES
	# Births are uniform over [start, birth_end]; lifetimes uniform over [lt_min, lt_max].
	var total: float = m.count if m.one_shot else m.rate * maxf(span, 0.0)
	if not m.one_shot:
		total = minf(total, m.amount * maxf(span, 1e-6) / maxf(m.lt_max, 1e-6))
	for i in n:
		var b: float = m.start + span * (i + 0.5) / n
		if b > t:
			continue
		for j in n:
			var lt: float = lerpf(m.lt_min, m.lt_max, (j + 0.5) / n)
			var age := t - b
			if age < lt:
				var w := total / float(n * n)
				alive += w
				var s := _curve(m.curve, age / maxf(lt, 1e-6))
				area += w * m.area0 * s * s
	# A rate emitter cannot exceed its pool size.
	if alive > m.amount:
		area *= m.amount / alive
		alive = m.amount
	return Vector2(alive, area)


static func _mesh_model(L: Dictionary, duration: float) -> Dictionary:
	var start := float(L.get("start", 0.0))
	var dur := float(L.get("duration", duration - start))
	var area := 1.0
	var mr := SwLibrary.mesh(L.mesh)
	if mr.resource:
		var aabb: AABB = (mr.resource as Mesh).get_aabb()
		var dims := [aabb.size.x, aabb.size.y, aabb.size.z]
		dims.sort()
		area = dims[1] * dims[2]
	var size = L.get("size", 1.0)
	var s := Vector3.ONE * float(size) if not (size is Array) else SwValues.vec3(size, Vector3.ONE)
	var anim: Dictionary = L.get("animate", {})
	return {"kind": "mesh", "start": start, "end": start + dur, "area": area * _two_largest(s),
		"scale": anim.get("scale", {}).get("keys", []), "alpha": anim.get("alpha", {}).get("keys", [])}


static func _mesh_area_at(m: Dictionary, t: float) -> float:
	if t < m.start or t >= m.end:
		return 0.0
	var local_t: float = t - float(m.start)
	var k := 1.0
	if not m.scale.is_empty():
		var v = _track(m.scale, local_t)
		k = _two_largest(Vector3.ONE * float(v)) if not (v is Array) else _two_largest(SwValues.vec3(v, Vector3.ONE))
	if not m.alpha.is_empty() and float(_track(m.alpha, local_t)) <= 0.001:
		return 0.0
	return m.area * k


static func _two_largest(v: Vector3) -> float:
	var d := [absf(v.x), absf(v.y), absf(v.z)]
	d.sort()
	return d[1] * d[2]


## Linear interpolation of [[x, y], ...] (sorted) at x.
static func _curve(points: Array, x: float) -> float:
	if points.is_empty():
		return 1.0
	if x <= float(points[0][0]):
		return float(points[0][1])
	for i in range(1, points.size()):
		var a = points[i - 1]
		var b = points[i]
		if x <= float(b[0]):
			var f := (x - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-6)
			return lerpf(float(a[1]), float(b[1]), f)
	return float(points[-1][1])


## Track value at t (linear, numbers or vec3 arrays), holding at the ends.
static func _track(keys: Array, t: float) -> Variant:
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in range(1, keys.size()):
		var a = keys[i - 1]
		var b = keys[i]
		if t <= float(b[0]):
			var f := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-6)
			if a[1] is Array:
				return [lerpf(a[1][0], b[1][0], f), lerpf(a[1][1], b[1][1], f), lerpf(a[1][2], b[1][2], f)]
			return lerpf(float(a[1]), float(b[1]), f)
	return keys[-1][1]
