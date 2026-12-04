@tool
class_name SwProcMeshes
extends RefCounted
## Procedural meshes for `proc:` references and library mesh definitions.
## Conventions: flat meshes lie in the XZ plane facing +Y (ring, disc, arc) or in the
## XY plane facing +Z (quad); 1 m nominal size; UV.x runs along/around, UV.y across.

const NAMES := ["arc", "ring", "disc", "quad", "plane", "cylinder", "cone", "hemisphere", "sphere", "torus"]


static func make(p: Dictionary) -> Mesh:
	match String(p.get("proc", "")):
		"arc":
			return arc(p.get("inner_radius", 0.6), p.get("radius", 1.2), p.get("degrees", 160.0), int(p.get("segments", 48)), p.get("taper", 0.25))
		"ring":
			return ring(p.get("inner_radius", 0.8), p.get("radius", 1.0), int(p.get("segments", 48)))
		"disc":
			return ring(0.0, p.get("radius", 0.5), int(p.get("segments", 48)))
		"quad":
			var q := QuadMesh.new()
			var s: Array = p.get("size", [1.0, 1.0])
			q.size = Vector2(s[0], s[1])
			return q
		"plane":
			var pl := PlaneMesh.new()
			var s2: Array = p.get("size", [1.0, 1.0])
			pl.size = Vector2(s2[0], s2[1])
			return pl
		"cylinder":
			var c := CylinderMesh.new()
			c.top_radius = p.get("radius", 0.5)
			c.bottom_radius = p.get("radius", 0.5)
			c.height = p.get("height", 1.0)
			c.radial_segments = int(p.get("segments", 32))
			c.cap_top = false
			c.cap_bottom = false
			return c
		"cone":
			var co := CylinderMesh.new()
			co.top_radius = 0.0
			co.bottom_radius = p.get("radius", 0.5)
			co.height = p.get("height", 1.0)
			co.radial_segments = int(p.get("segments", 32))
			co.cap_bottom = false
			return co
		"hemisphere", "sphere":
			var sp := SphereMesh.new()
			sp.radius = p.get("radius", 0.5)
			sp.height = sp.radius * (1.0 if p.proc == "hemisphere" else 2.0)
			sp.is_hemisphere = p.proc == "hemisphere"
			sp.radial_segments = int(p.get("segments", 32))
			sp.rings = maxi(4, int(p.get("segments", 32)) / 2)
			return sp
		"torus":
			var t := TorusMesh.new()
			t.inner_radius = p.get("inner_radius", 0.4)
			t.outer_radius = p.get("radius", 0.5)
			t.rings = int(p.get("segments", 48))
			return t
	return null


## Flat arc in the XZ plane, centered on the origin, sweeping `degrees` around -Z.
static func arc(r_in: float, r_out: float, degrees: float, segments: int, taper: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := deg_to_rad(-degrees * 0.5)
	var a1 := deg_to_rad(degrees * 0.5)
	var mid := (r_in + r_out) * 0.5
	var half := (r_out - r_in) * 0.5
	for i in segments:
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		var t0 := lerpf(a0, a1, u0)
		var t1 := lerpf(a0, a1, u1)
		var h0 := half * lerpf(taper, 1.0, sqrt(u0))
		var h1 := half * lerpf(taper, 1.0, sqrt(u1))
		var d0 := Vector3(sin(t0), 0, -cos(t0))
		var d1 := Vector3(sin(t1), 0, -cos(t1))
		_quad(st, d0 * (mid - h0), d0 * (mid + h0), d1 * (mid + h1), d1 * (mid - h1), u0, u1)
	return st.commit()


static func ring(r_in: float, r_out: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		var d0 := Vector3(cos(u0 * TAU), 0, sin(u0 * TAU))
		var d1 := Vector3(cos(u1 * TAU), 0, sin(u1 * TAU))
		_quad(st, d0 * r_in, d0 * r_out, d1 * r_out, d1 * r_in, u0, u1)
	return st.commit()


static func _quad(st: SurfaceTool, inner0: Vector3, outer0: Vector3, outer1: Vector3, inner1: Vector3, u0: float, u1: float) -> void:
	for v in [[inner0, Vector2(u0, 0)], [outer0, Vector2(u0, 1)], [outer1, Vector2(u1, 1)],
			[inner0, Vector2(u0, 0)], [outer1, Vector2(u1, 1)], [inner1, Vector2(u1, 0)]]:
		st.set_normal(Vector3.UP)
		st.set_uv(v[1])
		st.add_vertex(v[0])
