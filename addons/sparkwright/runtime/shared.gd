class_name SwShared
extends RefCounted
## CPU-side emission sampling for shared instancing: the same shapes and cone as the
## compiled ParticleProcessMaterial, so a shared spawn looks like a pooled one.


## A basis whose +Y points along `dir`.
static func basis_along(dir: Vector3) -> Basis:
	if dir.length() < 0.000001:
		return Basis()
	var y := dir.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	return Basis(x, y, x.cross(y).normalized())


## A unit vector around +Y, uniform over the cap of half-angle `spread_deg`.
static func cone(rng: RandomNumberGenerator, spread_deg: float) -> Vector3:
	var cos_max := cos(deg_to_rad(clampf(spread_deg, 0.0, 180.0)))
	var c := lerpf(1.0, cos_max, rng.randf())
	var s := sqrt(maxf(0.0, 1.0 - c * c))
	var phi := rng.randf() * TAU
	return Vector3(s * cos(phi), c, s * sin(phi))


static func shape_point(rng: RandomNumberGenerator, shape: Dictionary) -> Vector3:
	match String(shape.get("type", "point")):
		"sphere":
			var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			while v.length_squared() > 1.0:
				v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			return v * float(shape.get("radius", 0.5))
		"sphere_surface":
			return cone(rng, 180.0) * float(shape.get("radius", 0.5))
		"box":
			var e: Vector3 = SwValues.vec3(shape.get("size"), Vector3.ONE) * 0.5
			return Vector3(rng.randf_range(-e.x, e.x), rng.randf_range(-e.y, e.y), rng.randf_range(-e.z, e.z))
		"ring":
			var r := lerpf(float(shape.get("inner_radius", 0.0)), float(shape.get("radius", 0.5)), sqrt(rng.randf()))
			var a := rng.randf() * TAU
			return Vector3(cos(a) * r, 0.0, sin(a) * r)
	return Vector3.ZERO
