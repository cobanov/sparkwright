@tool
extends RefCounted
## Builds `particles` layers: GPUParticles3D + ParticleProcessMaterial + a generated
## draw shader. Mapping rules are documented in spec/semantics.md.


static func emission(layer: Dictionary) -> Dictionary:
	var lt := SwValues.range_of(layer.lifetime)
	var emit: Dictionary = layer.emit
	var out := {"lifetime": lt.y, "randomness": 0.0 if lt.y <= 0.0 else clampf(1.0 - lt.x / lt.y, 0.0, 1.0)}
	if emit.has("burst"):
		var b = emit.burst
		var count := int(b) if not (b is Dictionary) else int(b.count)
		var over := 0.0 if not (b is Dictionary) else float(b.over)
		out.merge({"amount": count, "one_shot": true, "explosiveness": clampf(1.0 - over / maxf(lt.y, 0.0001), 0.0, 1.0), "emit_time": over})
	else:
		var rate := float(emit.get("rate", 10.0))
		out.merge({"amount": int(ceil(rate * lt.y)), "one_shot": false, "explosiveness": 0.0, "rate": rate})
	var cap := int(layer.get("max_particles", 0))
	out["uncapped"] = out.amount
	if cap > 0 and out.amount > cap:
		out.amount = cap
	out.amount = maxi(1, out.amount)
	return out


static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var p := GPUParticles3D.new()
	p.name = layer.id
	SwBuilderUtil.apply_transform(p, layer)
	var em := emission(layer)
	p.amount = em.amount
	p.lifetime = em.lifetime
	p.one_shot = em.one_shot
	p.explosiveness = em.explosiveness
	p.emitting = false
	# The seed must be pinned in the saved scene: a GPUParticles3D loaded with
	# use_fixed_seed = false draws a new seed that setting the flag later does not undo
	# (checked on 4.7.2). The runtime varies seeds per spawn instead (SwEffect.vary_seed).
	p.use_fixed_seed = true
	p.seed = int(layer.get("seed", SwValues.stable_seed("%s/%s" % [ctx.effect.id, layer.id])))
	p.fixed_fps = 0
	p.interpolate = false
	p.local_coords = layer.get("space", "local") == "local"
	p.sorting_offset = float(layer.get("sort", 0))
	var r := ctx.bounds_radius
	p.visibility_aabb = AABB(Vector3(-r, -r, -r), Vector3(2 * r, 2 * r, 2 * r))
	ctx.max_lifetime = maxf(ctx.max_lifetime, em.lifetime)

	var pm := ParticleProcessMaterial.new()
	pm.resource_name = "%s_process" % layer.id
	pm.lifetime_randomness = em.randomness
	pm.gravity = Vector3.ZERO
	_shape(pm, layer.emit)
	var motion: Dictionary = layer.get("motion", {})
	var speed := SwValues.range_of(motion.get("speed"), 0.0)
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = SwValues.vec3(motion.get("gravity"), Vector3.ZERO)
	var drag := SwValues.range_of(motion.get("drag"), 0.0)
	pm.damping_min = drag.x
	pm.damping_max = drag.y
	var align_velocity: bool = motion.get("align", "none") == "velocity"
	pm.particle_flag_align_y = align_velocity
	if motion.has("spin"):
		var spin := SwValues.range_of(motion.spin)
		pm.angular_velocity_min = spin.x
		pm.angular_velocity_max = spin.y
	if motion.has("radial_speed"):
		var rs := SwValues.range_of(motion.radial_speed)
		pm.radial_velocity_min = rs.x
		pm.radial_velocity_max = rs.y
	if motion.has("inherit_velocity"):
		pm.inherit_velocity_ratio = float(motion.inherit_velocity)
	if motion.has("turbulence"):
		_turbulence(pm, motion.turbulence)
	if motion.has("orbit"):
		# Godot counts orbit in turns per second and, in 3D, rotates around each axis by
		# the matching channel of an XYZ curve; only Y is used (around the layer's up).
		var ob := SwValues.range_of(motion.orbit)
		pm.orbit_velocity_min = ob.x / 360.0
		pm.orbit_velocity_max = ob.y / 360.0
		var axes := CurveXYZTexture.new()
		axes.width = 32
		axes.curve_x = SwBuilderUtil._curve([[0, 0], [1, 0]])
		axes.curve_y = SwBuilderUtil._curve([[0, 1], [1, 1]])
		axes.curve_z = SwBuilderUtil._curve([[0, 0], [1, 0]])
		pm.orbit_velocity_curve = axes
	if layer.has("rotation"):
		var rot := SwValues.range_of(layer.rotation)
		pm.angle_min = rot.x
		pm.angle_max = rot.y
	var size: Dictionary = layer.get("size", {})
	var base := SwValues.range_of(size.get("base", 0.1))
	pm.scale_min = base.x
	pm.scale_max = base.y
	if size.has("over_life"):
		pm.scale_curve = SwBuilderUtil.curve_texture(size.over_life)
	var color: Dictionary = layer.get("color", {})
	if color.has("base"):
		pm.color = SwValues.color(color.base, ctx.params)
		if SwValues.is_param(color.base):
			ctx.bind(SwValues.param_name(color.base), p, "process_color", "color")
	var param_stops := []
	if color.has("over_life"):
		var g := SwBuilderUtil.gradient_texture(color.over_life, ctx.params)
		pm.color_ramp = g.texture
		param_stops = g.param_stops
	p.process_material = pm

	# Draw pass.
	var mat_data: Dictionary = layer.get("material", {"shader": "unlit_additive"})
	var mesh_ref = layer.get("mesh", "lib:quad")
	var mr := SwLibrary.mesh(mesh_ref)
	if mr.resource == null:
		ctx.errors.append("layer %s: %s" % [layer.id, mr.error])
		return p
	var mesh: Mesh = (mr.resource as Mesh).duplicate()
	var is_quad := mesh is QuadMesh
	var billboard := "velocity" if align_velocity else ("particles" if is_quad else "none")
	var md := SwBuilderUtil.material(mat_data, ctx, layer.id, billboard, true, true)
	var mat: ShaderMaterial = md.material
	var inten = color.get("intensity", 1.0)
	var mat_inten = mat_data.get("intensity", 1.0)
	mat.set_shader_parameter("intensity", (1.0 if SwValues.is_param(inten) else float(inten)) * (1.0 if SwValues.is_param(mat_inten) else float(mat_inten)))
	if align_velocity:
		mat.set_shader_parameter("stretch", float(motion.get("stretch", 4.0)))
	if not md.flipbook.is_empty():
		match md.flipbook.get("mode", "random"):
			"random":
				pm.anim_offset_min = 0.0
				pm.anim_offset_max = 1.0
			"over_life":
				pm.anim_speed_min = 1.0
				pm.anim_speed_max = 1.0
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = mat
	else:
		p.material_override = mat
	p.draw_pass_1 = mesh
	SwBuilderUtil.bind_material_params(mat_data, p, ctx)
	if SwValues.is_param(inten):
		p.set_instance_shader_parameter("sw_intensity", SwValues.number(inten, ctx.params, 1.0))
		ctx.bind(SwValues.param_name(inten), p, "instance_uniform", "sw_intensity")
	for ps in param_stops:
		ctx.bind(ps[1], p, "gradient", ps[0])

	if layer.has("sub_emitter"):
		var se: Dictionary = layer.sub_emitter
		p.sub_emitter = NodePath("../%s" % se.layer)
		if se.on == "end":
			pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_END
			pm.sub_emitter_amount_at_end = int(se.get("amount", 4))
		else:
			pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_CONSTANT
			pm.sub_emitter_frequency = float(se.get("frequency", 10.0))
		pm.sub_emitter_keep_velocity = se.get("keep_velocity", false)
		# Sub-particles start when a parent particle dies or while it lives.
		var target := _layer(ctx, String(se.layer))
		if not target.is_empty():
			var tl := SwValues.range_of(target.lifetime)
			ctx.max_lifetime = maxf(ctx.max_lifetime, em.lifetime + tl.y)
			ctx.finish_time = maxf(ctx.finish_time, float(layer.get("start", 0.0)) + float(em.get("emit_time", 0.0)) + em.lifetime + tl.y)
	if String(ctx.effect.get("instancing", "pooled")) == "shared" and em.one_shot:
		var emit_d: Dictionary = layer.emit
		var sp := SwValues.range_of(motion.get("speed"), 0.0)
		ctx.shared_emit.append({
			"path": String(layer.id), "count": int(em.amount),
			"direction": SwValues.vec3(emit_d.get("direction"), Vector3.UP),
			"spread": float(emit_d.get("shape", {}).get("angle", emit_d.get("spread", 0.0))) if String(emit_d.get("shape", {}).get("type", "")) == "cone" else float(emit_d.get("spread", 0.0)),
			"speed": [sp.x, sp.y], "shape": emit_d.get("shape", {"type": "point"}).duplicate(true),
			"basis": p.transform.basis, "origin": p.transform.origin,
		})

	# Finish time: last emission plus the longest lifetime.
	var start := float(layer.get("start", 0.0))
	var emit_end := start + float(em.get("emit_time", 0.0))
	if not em.one_shot:
		emit_end = start + float(layer.get("duration", ctx.duration - start))
	ctx.finish_time = maxf(ctx.finish_time, emit_end + em.lifetime)
	return p


static func timeline(layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	var p := node as GPUParticles3D
	if is_sub_target(ctx.effect, String(layer.id)):
		# Driven by its parent's particles; never emits on its own.
		p.emitting = false
		p.one_shot = false
		return
	var start := float(layer.get("start", 0.0))
	var keys := [[start, true]]
	if layer.emit.has("rate") and layer.has("duration"):
		keys.append([start + float(layer.duration), false])
	ctx.track(p, "emitting", keys, "linear", true)


## Godot's turbulence slider (0-10) maps to the noise frequency the particle shader
## uses as pow(slider, 0.25) * 4 / pow(10, 0.25) - 4 (checked on 4.7.2 through
## RenderingServer.material_get_param). The format gives the feature size in meters,
## about one noise period, so slider = ((4 - 1 / size) * pow(10, 0.25) / 4) ^ 4.
const TURB_MIN_FEATURE := 0.25


static func turbulence_slider(feature_m: float) -> float:
	var f := maxf(feature_m, TURB_MIN_FEATURE)
	return clampf(pow((4.0 - 1.0 / f) * pow(10.0, 0.25) / 4.0, 4.0), 0.0, 10.0)


static func turbulence_frequency(slider: float) -> float:
	return absf(pow(slider, 0.25) * 4.0 / pow(10.0, 0.25) - 4.0)


static func _turbulence(pm: ParticleProcessMaterial, tb: Dictionary) -> void:
	pm.turbulence_enabled = true
	var st := SwValues.range_of(tb.strength)
	pm.turbulence_influence_min = st.x
	pm.turbulence_influence_max = st.y
	pm.turbulence_noise_scale = turbulence_slider(float(tb.get("scale", 1.0)))
	# The noise field moves by speed / frequency in world space.
	pm.turbulence_noise_speed = SwValues.vec3(tb.get("speed"), Vector3.ZERO) * turbulence_frequency(pm.turbulence_noise_scale)
	if tb.has("over_life"):
		pm.turbulence_influence_over_life = SwBuilderUtil.curve_texture(tb.over_life)


static func _shape(pm: ParticleProcessMaterial, emit: Dictionary) -> void:
	var shape: Dictionary = emit.get("shape", {"type": "point"})
	var dir := SwValues.vec3(emit.get("direction"), Vector3.UP)
	pm.direction = dir.normalized() if dir.length() > 0.0 else Vector3.UP
	pm.spread = float(emit.get("spread", 0.0))
	match String(shape.type):
		"point":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		"sphere":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = float(shape.get("radius", 0.5))
		"sphere_surface":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
			pm.emission_sphere_radius = float(shape.get("radius", 0.5))
		"box":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = SwValues.vec3(shape.get("size"), Vector3.ONE) * 0.5
		"ring", "cone":
			var radius := float(shape.get("radius", 0.0 if shape.type == "cone" else 0.5))
			if shape.type == "cone":
				pm.spread = float(shape.get("angle", emit.get("spread", 0.0)))
			if radius <= 0.0:
				pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
			else:
				pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
				pm.emission_ring_radius = radius
				pm.emission_ring_inner_radius = float(shape.get("inner_radius", 0.0))
				pm.emission_ring_height = 0.0
				pm.emission_ring_axis = pm.direction if shape.type == "cone" else Vector3.UP


static func is_sub_target(effect: Dictionary, id: String) -> bool:
	for L in effect.get("layers", []):
		if L.get("type") == "particles" and L.has("sub_emitter") and String(L.sub_emitter.layer) == id:
			return true
	return false


static func _layer(ctx: SwBuildContext, id: String) -> Dictionary:
	for L in ctx.effect.get("layers", []):
		if String(L.get("id", "")) == id:
			return L
	return {}
