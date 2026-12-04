extends SceneTree
## Builds the five M0 reference effects as plain Godot scenes (no Sparkwright
## compiler involved) and saves them next to this script as .tscn files.
##   godot --headless --path examples -s res://reference/build_reference.gd
## The saved .tscn files are the reference; this script documents how they were made.

const LIB := "res://addons/sparkwright/library/textures/"
const DIR := "res://reference/"

var streak_shader: Shader = load(DIR + "shaders/velocity_streak.gdshader")
var slash_shader: Shader = load(DIR + "shaders/slash_arc.gdshader")


func _init() -> void:
	_save(hit_spark())
	_save(muzzle_flash())
	_save(explosion())
	_save(melee_slash())
	_save(projectile_trail())
	quit()


# --- effects ---------------------------------------------------------------

func hit_spark() -> Node3D:
	var root := _root("hit_spark")
	var flash := _billboard("flash", "star_flare", 0.5, Color("ffb040"), 6.0)
	root.add_child(flash)
	var sparks := _particles("sparks", 24, 0.5, 0.5)
	var pm := sparks.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, -12, 0)
	pm.damping_min = 2.0
	pm.damping_max = 2.0
	pm.particle_flag_align_y = true
	pm.scale_min = 0.05
	pm.scale_max = 0.09
	pm.scale_curve = _curve([[0, 1], [1, 0]])
	pm.color_ramp = _gradient([[0, "ffffff", 1], [0.3, "ffb040", 1], [1, "ff3000", 0]])
	sparks.draw_pass_1 = _streak_quad("spark_streak", 3.0, 5.0)
	root.add_child(sparks)
	var light := _light("light", Color("ffb040"), 3.0)
	root.add_child(light)

	var anim := _anim(0.6)
	_track(anim, "flash:scale", [[0, Vector3.ONE * 0.2], [0.03, Vector3.ONE * 1.2], [0.08, Vector3.ONE * 0.6]], 0.4)
	_track(anim, "flash:transparency", [[0, 0.0], [0.08, 1.0]])
	_track(anim, "flash:visible", [[0, true], [0.08, false]], 1.0, true)
	_track(anim, "sparks:emitting", [[0, true]], 1.0, true)
	_track(anim, "light:light_energy", [[0, 3.0], [0.12, 0.0]])
	_player(root, anim)
	return root


func muzzle_flash() -> Node3D:
	# Barrel points along -Z (Godot forward).
	var root := _root("muzzle_flash")
	var core := _billboard("core", "star_flare", 0.45, Color("fff0c0"), 8.0)
	root.add_child(core)
	var petals := Node3D.new()
	petals.name = "petals"
	root.add_child(petals)
	for i in 2:
		# Each petal is a quad with its tip along -Z; the two are rolled 90 degrees
		# apart around the barrel axis so the flash reads from any side.
		var roll := Node3D.new()
		roll.name = "roll_%d" % i
		roll.rotation_degrees = Vector3(0, 0, 90 * i)
		petals.add_child(roll)
		var p := MeshInstance3D.new()
		p.name = "petal"
		var q := QuadMesh.new()
		q.size = Vector2(0.24, 0.6)
		p.mesh = q
		p.material_override = _additive("muzzle_petal", Color("ffb050"), 4.0, BaseMaterial3D.BILLBOARD_DISABLED)
		p.rotation_degrees = Vector3(-90, 0, 0)
		p.position = Vector3(0, 0, -0.3)
		roll.add_child(p)
	var sparks := _particles("sparks", 10, 0.2, 0.5)
	var pm := sparks.process_material as ParticleProcessMaterial
	pm.direction = Vector3.FORWARD
	pm.spread = 12.0
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 14.0
	pm.damping_min = 6.0
	pm.damping_max = 8.0
	pm.particle_flag_align_y = true
	pm.scale_min = 0.03
	pm.scale_max = 0.05
	pm.scale_curve = _curve([[0, 1], [1, 0]])
	pm.color_ramp = _gradient([[0, "ffffff", 1], [0.5, "ffc060", 1], [1, "ff5000", 0]])
	sparks.draw_pass_1 = _streak_quad("spark_streak", 3.0, 5.0)
	root.add_child(sparks)
	var smoke := _particles("smoke", 6, 0.6, 0.35)
	smoke.explosiveness = 0.8
	var sm := smoke.process_material as ParticleProcessMaterial
	sm.direction = Vector3.FORWARD
	sm.spread = 20.0
	sm.initial_velocity_min = 0.6
	sm.initial_velocity_max = 1.4
	sm.damping_min = 2.0
	sm.damping_max = 2.5
	sm.gravity = Vector3(0, 0.3, 0)
	sm.scale_min = 0.25
	sm.scale_max = 0.35
	sm.scale_curve = _curve([[0, 1], [1, 2.6]], 3.0)
	sm.angle_min = 0.0
	sm.angle_max = 360.0
	sm.anim_offset_max = 1.0
	sm.color_ramp = _gradient([[0, "a09a94", 0.0], [0.15, "a09a94", 0.4], [1, "8a8580", 0.0]])
	smoke.draw_pass_1 = _quad(_alpha("smoke_puff_2x2", 2, 2), 1.0)
	root.add_child(smoke)
	var light := _light("light", Color("ffcc80"), 4.0)
	root.add_child(light)

	var anim := _anim(0.6)
	_track(anim, "core:scale", [[0, Vector3.ONE * 0.6], [0.02, Vector3.ONE * 1.0], [0.06, Vector3.ONE * 0.3]], 0.5)
	_track(anim, "core:transparency", [[0, 0.0], [0.06, 1.0]])
	_track(anim, "core:visible", [[0, true], [0.06, false]], 1.0, true)
	_track(anim, "petals:scale", [[0, Vector3(1, 1, 0.4)], [0.02, Vector3(1, 1, 1.1)], [0.06, Vector3(0.6, 0.6, 0.7)]], 0.5)
	_track(anim, "petals:visible", [[0, true], [0.06, false]], 1.0, true)
	for i in 2:
		_track(anim, "petals/roll_%d/petal:transparency" % i, [[0, 0.0], [0.03, 0.1], [0.06, 1.0]])
	_track(anim, "sparks:emitting", [[0, true]], 1.0, true)
	_track(anim, "smoke:emitting", [[0.03, true]], 1.0, true)
	_track(anim, "light:light_energy", [[0, 4.0], [0.06, 0.0]])
	_player(root, anim)
	return root


func explosion() -> Node3D:
	var root := _root("explosion")
	var flash := _billboard("flash", "glow_soft", 1.8, Color("fff0c8"), 4.0)
	flash.position = Vector3(0, 0.6, 0)
	root.add_child(flash)

	var fire := _particles("fireball", 28, 0.8, 0.4)
	fire.position = Vector3(0, 0.5, 0)
	var fm := fire.process_material as ParticleProcessMaterial
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fm.emission_sphere_radius = 0.4
	fm.direction = Vector3.UP
	fm.spread = 180.0
	fm.initial_velocity_min = 1.5
	fm.initial_velocity_max = 4.0
	fm.damping_min = 4.0
	fm.damping_max = 6.0
	fm.gravity = Vector3(0, 1.5, 0)
	fm.angle_min = 0.0
	fm.angle_max = 360.0
	fm.anim_offset_max = 1.0
	fm.scale_min = 1.0
	fm.scale_max = 1.5
	fm.scale_curve = _curve([[0, 0.4], [0.3, 1.0], [1, 1.3]], 2.0)
	fm.color_ramp = _gradient([[0, "fff4d0", 1], [0.25, "ffa030", 1], [0.55, "c23a10", 0.8], [1, "301008", 0]])
	var fire_mat := _additive("smoke_puff_2x2", Color.WHITE, 2.2, BaseMaterial3D.BILLBOARD_PARTICLES)
	fire_mat.particles_anim_h_frames = 2
	fire_mat.particles_anim_v_frames = 2
	fire.draw_pass_1 = _quad(fire_mat, 1.0)
	fire.sorting_offset = 1.0
	root.add_child(fire)

	var smoke := _particles("smoke", 14, 1.7, 0.3)
	smoke.position = Vector3(0, 0.5, 0)
	var sm := smoke.process_material as ParticleProcessMaterial
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 0.4
	sm.direction = Vector3.UP
	sm.spread = 70.0
	sm.initial_velocity_min = 0.8
	sm.initial_velocity_max = 2.0
	sm.damping_min = 1.5
	sm.damping_max = 1.5
	sm.gravity = Vector3(0, 0.8, 0)
	sm.angle_min = 0.0
	sm.angle_max = 360.0
	sm.anim_offset_max = 1.0
	sm.scale_min = 0.8
	sm.scale_max = 1.1
	sm.scale_curve = _curve([[0, 1], [1, 2.2]], 3.0)
	sm.color_ramp = _gradient([[0, "3a3633", 0], [0.12, "3a3633", 0.75], [0.6, "4a4643", 0.5], [1, "5a5653", 0]])
	smoke.draw_pass_1 = _quad(_alpha("smoke_puff_2x2", 2, 2), 1.0)
	root.add_child(smoke)

	var debris := _particles("debris", 30, 1.0, 0.5)
	debris.position = Vector3(0, 0.4, 0)
	var dm := debris.process_material as ParticleProcessMaterial
	dm.direction = Vector3.UP
	dm.spread = 80.0
	dm.initial_velocity_min = 6.0
	dm.initial_velocity_max = 13.0
	dm.gravity = Vector3(0, -14, 0)
	dm.damping_min = 1.0
	dm.damping_max = 2.0
	dm.particle_flag_align_y = true
	dm.scale_min = 0.05
	dm.scale_max = 0.08
	dm.scale_curve = _curve([[0, 1], [1, 0.3]])
	dm.color_ramp = _gradient([[0, "fff0c0", 1], [0.4, "ffa040", 1], [1, "ff3000", 0]])
	debris.draw_pass_1 = _streak_quad("spark_streak", 3.0, 4.0)
	root.add_child(debris)

	var ring := MeshInstance3D.new()
	ring.name = "shockwave"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	ring.mesh = plane
	ring.material_override = _additive("ring_soft", Color("ffb070"), 3.0, BaseMaterial3D.BILLBOARD_DISABLED)
	ring.position = Vector3(0, 0.04, 0)
	root.add_child(ring)

	var light := _light("light", Color("ff9a40"), 8.0)
	light.position = Vector3(0, 0.8, 0)
	root.add_child(light)

	var anim := _anim(1.8)
	_track(anim, "flash:scale", [[0, Vector3.ONE * 0.4], [0.04, Vector3.ONE * 1.0], [0.1, Vector3.ONE * 1.1]], 0.5)
	_track(anim, "flash:transparency", [[0, 0.0], [0.1, 1.0]])
	_track(anim, "flash:visible", [[0, true], [0.1, false]], 1.0, true)
	_track(anim, "fireball:emitting", [[0, true]], 1.0, true)
	_track(anim, "smoke:emitting", [[0.08, true]], 1.0, true)
	_track(anim, "debris:emitting", [[0, true]], 1.0, true)
	_track(anim, "shockwave:scale", [[0, Vector3.ONE * 0.5], [0.4, Vector3.ONE * 5.0]], 0.35)
	_track(anim, "shockwave:transparency", [[0, 0.0], [0.4, 1.0]])
	_track(anim, "shockwave:visible", [[0, true], [0.4, false]], 1.0, true)
	_track(anim, "light:light_energy", [[0, 8.0], [0.1, 6.0], [0.6, 0.0]])
	_player(root, anim)
	return root


func melee_slash() -> Node3D:
	var root := _root("melee_slash")
	var pivot := Node3D.new()
	pivot.name = "arc_pivot"
	pivot.position = Vector3(0, 0.9, 0)
	pivot.rotation_degrees = Vector3(40, 0, -25)
	root.add_child(pivot)
	var mesh := _arc_mesh(0.62, 1.25, 165.0, 48)
	var main := MeshInstance3D.new()
	main.name = "arc"
	main.mesh = mesh
	main.material_override = _slash_mat(Color("ffd9a0"), Color("ffffff"), 5.0, 0.55)
	pivot.add_child(main)
	var inner := MeshInstance3D.new()
	inner.name = "arc_glow"
	inner.mesh = mesh
	inner.scale = Vector3(0.9, 1, 0.9)
	inner.material_override = _slash_mat(Color("ff7a30"), Color("ffb070"), 2.0, 0.8)
	pivot.add_child(inner)
	var light := _light("light", Color("ffc890"), 1.5)
	light.position = Vector3(0, 0.9, -0.6)
	root.add_child(light)

	var anim := _anim(0.4)
	_track(anim, "arc_pivot/arc:material_override:shader_parameter/progress", [[0, 0.0], [0.12, 1.0], [0.3, 1.6]], 0.6)
	_track(anim, "arc_pivot/arc:material_override:shader_parameter/fade", [[0.18, 1.0], [0.35, 0.0]])
	_track(anim, "arc_pivot/arc_glow:material_override:shader_parameter/progress", [[0.02, 0.0], [0.15, 1.0], [0.36, 1.85]], 0.6)
	_track(anim, "arc_pivot/arc_glow:material_override:shader_parameter/fade", [[0.2, 1.0], [0.4, 0.0]])
	_track(anim, "light:light_energy", [[0, 0.0], [0.06, 1.5], [0.25, 0.0]])
	_player(root, anim)
	return root


func projectile_trail() -> Node3D:
	# Looping effect attached to a moving projectile. `mover` is stage choreography
	# for the reference render, not part of the effect.
	var root := _root("projectile_trail")
	var mover := Node3D.new()
	mover.name = "mover"
	mover.position = Vector3(-2.5, 0.6, 0)
	root.add_child(mover)
	var fx := Node3D.new()
	fx.name = "projectile"
	mover.add_child(fx)
	fx.add_child(_billboard("head", "glow_hard", 0.3, Color("60d0ff"), 3.0))
	fx.add_child(_billboard("core", "glow_soft", 0.15, Color("ffffff"), 6.0))
	var trail := _particles("trail", 90, 0.45, 0.2)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.local_coords = false
	trail.emitting = true
	var tm := trail.process_material as ParticleProcessMaterial
	tm.direction = Vector3.UP
	tm.spread = 180.0
	tm.initial_velocity_min = 0.0
	tm.initial_velocity_max = 0.25
	tm.gravity = Vector3.ZERO
	tm.scale_min = 0.3
	tm.scale_max = 0.36
	tm.scale_curve = _curve([[0, 1], [1, 0.3]])
	tm.color_ramp = _gradient([[0, "ffffff", 1], [0.15, "70d0ff", 1], [0.5, "3a80ff", 0.7], [1, "2050ff", 0]])
	trail.draw_pass_1 = _quad(_additive("glow_soft", Color.WHITE, 2.0, BaseMaterial3D.BILLBOARD_PARTICLES), 1.0)
	trail.visibility_aabb = AABB(Vector3(-4, -2, -2), Vector3(8, 4, 4))
	fx.add_child(trail)
	var light := _light("light", Color("60d0ff"), 2.0)
	light.omni_range = 2.0
	light.light_energy = 2.0
	fx.add_child(light)

	var anim := _anim(1.0)
	anim.loop_mode = Animation.LOOP_LINEAR
	_track(anim, "mover:position", [[0, Vector3(-2.5, 0.6, 0)], [1.0, Vector3(2.5, 0.6, 0)]])
	_player(root, anim)
	return root


# --- helpers ---------------------------------------------------------------

func _root(id: String) -> Node3D:
	var r := Node3D.new()
	r.name = id
	return r


func _additive(tex: String, color: Color, intensity: float, billboard: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load(LIB + tex + ".png")
	m.albedo_color = Color(color.r * intensity, color.g * intensity, color.b * intensity, 1.0)
	m.billboard_mode = billboard
	m.billboard_keep_scale = true
	return m


func _alpha(tex: String, h: int, v: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load(LIB + tex + ".png")
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = h
	m.particles_anim_v_frames = v
	m.particles_anim_loop = false
	return m


func _billboard(name: String, tex: String, size: float, color: Color, intensity: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.material_override = _additive(tex, color, intensity, BaseMaterial3D.BILLBOARD_ENABLED)
	return mi


func _quad(mat: Material, size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	return q


func _streak_quad(tex: String, intensity: float, stretch: float) -> QuadMesh:
	var m := ShaderMaterial.new()
	m.shader = streak_shader
	m.set_shader_parameter("tex", load(LIB + tex + ".png"))
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("stretch", stretch)
	return _quad(m, 1.0)


func _slash_mat(color: Color, edge: Color, intensity: float, tail: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = slash_shader
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("edge_color", edge)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("tail", tail)
	m.set_shader_parameter("progress", 0.0)
	m.set_shader_parameter("noise_tex", load(LIB + "noise_perlin.png"))
	return m


func _particles(name: String, amount: int, lifetime: float, randomness: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.amount = amount
	p.lifetime = lifetime
	p.randomness = 0.0
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.use_fixed_seed = true
	p.seed = hash(name) & 0x7fffffff
	p.fixed_fps = 0
	p.interpolate = false
	var pm := ParticleProcessMaterial.new()
	pm.lifetime_randomness = randomness
	p.process_material = pm
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	return p


func _light(name: String, color: Color, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = name
	l.light_color = color
	l.light_energy = 0.0
	l.omni_range = energy * 1.0 if energy > 3.0 else 3.0
	l.shadow_enabled = false
	return l


func _gradient(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for s in stops:
		var c := Color(s[1])
		c.a = s[2]
		g.add_point(s[0], c)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _curve(points: Array, max_value: float = 1.0) -> CurveTexture:
	var c := Curve.new()
	c.max_value = max_value
	for p in points:
		c.add_point(Vector2(p[0], p[1]))
	var t := CurveTexture.new()
	t.curve = c
	return t


func _anim(length: float) -> Animation:
	var a := Animation.new()
	a.length = length
	return a


## keys: [[time, value], ...]; transition is Godot's per-key ease (1 = linear,
## < 1 = ease out, > 1 = ease in); discrete for bools and toggles.
func _track(anim: Animation, path: String, keys: Array, transition: float = 1.0, discrete: bool = false) -> void:
	var t := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t, NodePath(path))
	anim.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE if discrete else Animation.UPDATE_CONTINUOUS)
	anim.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	for k in keys:
		anim.track_insert_key(t, k[0], k[1], transition)


func _player(root: Node3D, anim: Animation) -> void:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	lib.add_animation(&"play", anim)
	ap.add_animation_library(&"", lib)
	ap.autoplay = "play"
	root.add_child(ap)


func _arc_mesh(r_in: float, r_out: float, degrees: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := deg_to_rad(-degrees * 0.5)
	var a1 := deg_to_rad(degrees * 0.5)
	for i in segments:
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		var t0 := lerpf(a0, a1, u0)
		var t1 := lerpf(a0, a1, u1)
		# Taper: thin at the start of the arc, full width toward the end.
		var w0 := lerpf(0.25, 1.0, sqrt(u0))
		var w1 := lerpf(0.25, 1.0, sqrt(u1))
		var mid := (r_in + r_out) * 0.5
		var h0 := (r_out - r_in) * 0.5 * w0
		var h1 := (r_out - r_in) * 0.5 * w1
		var p00 := Vector3(sin(t0), 0, -cos(t0)) * (mid - h0)
		var p01 := Vector3(sin(t0), 0, -cos(t0)) * (mid + h0)
		var p10 := Vector3(sin(t1), 0, -cos(t1)) * (mid - h1)
		var p11 := Vector3(sin(t1), 0, -cos(t1)) * (mid + h1)
		for v in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)],
				[p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


func _save(root: Node3D) -> void:
	_own(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	assert(err == OK)
	var path := DIR + String(root.name) + ".tscn"
	err = ResourceSaver.save(ps, path)
	print("saved ", path, " err=", err)
	root.free()


func _own(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_own(c, owner_node)
