extends Node3D
## Tactical VFX Combat Range built strictly on Sparkwright's public runtime API:
## - Armored plasma turret fires bolts (muzzle_flash + attached projectile_trail)
##   with physical barrel recoil; hits spark & recoil targets, every 4th hit triggers
##   a cinematic explosion + camera shake + crater decal.
## - Laser pylon periodically locks onto a target using dynamic SwEffect.set_beam().
## - Training monolith receives melee slashes + ground slams; corner brazier burns
##   with flickering warm campfire light on the reflective arena floor.
## - Interactive: Left-click floor for explosion_large, Right-click for lightning_strike,
##   Space toggles 0.3x slow-mo across all live effects.
##
## Run:  godot --path examples res://demo/demo.tscn
## Capture screenshots and quit:
##       godot --path examples res://demo/demo.tscn -- --capture /abs/dir

const ARCH_DIR := "res://addons/sparkwright/library/archetypes/"
const BOLT_SPEED := 15.0
const FIRE_INTERVAL := 0.38

var _cam: Camera3D
var _turret: Node3D
var _barrel_group: Node3D
var _muzzle: Node3D
var _laser_pylon: Node3D
var _laser_tip: Node3D
var _laser_fx: SwEffect
var _laser_target: Node3D
var _laser_timer := 1.1
var _targets: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _fire_timer := 0.1
var _slash_timer := 0.55
var _recoil := 0.0
var _hits := 0
var _slowmo := false
var _dummy: Node3D
var _hud_left: Label
var _hud_right: Label
var _aov_idx := 0
var _aov_rect: ColorRect
var _aov_mat: ShaderMaterial
var _capture_dir := ""
var _capture_times := [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	var args := OS.get_cmdline_user_args()
	var ci := args.find("--capture")
	if ci >= 0 and ci + 1 < args.size():
		_capture_dir = args[ci + 1]
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		Engine.max_fps = 60
	for id in [&"inferno_nova", &"void_singularity", &"arcane_telegraph", &"explosion_large", &"laser_beam", &"lightning_strike", &"campfire", &"shield_bubble", &"ground_slam"]:
		Sparkwright.register(id, ARCH_DIR + String(id) + ".vfx")
	_build_world()
	_build_aov_overlay()
	_build_hud()
	await Sparkwright.prewarm([&"muzzle_flash", &"hit_spark", &"projectile_trail", &"explosion", &"melee_slash", &"inferno_nova", &"void_singularity", &"arcane_telegraph", &"laser_beam"], 2)
	# Ambient brazier fire + initial arcane telegraph demonstration on the center target pad.
	Sparkwright.spawn(&"campfire", Transform3D(Basis(), Vector3(-5.8, 0.42, -3.4)))
	Sparkwright.spawn(&"arcane_telegraph", Transform3D(Basis(), Vector3(0.4, 0.0, 0.4)))


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0a0a0c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("1f2024")
	e.ambient_light_energy = 0.52
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.glow_enabled = true
	e.glow_intensity = 0.72
	e.glow_strength = 0.96
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 0.96
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.fog_enabled = true
	e.fog_light_color = Color("0a0a0c")
	e.fog_density = 0.014
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_color = Color("bfd6ff")
	sun.light_energy = 0.50
	sun.light_specular = 0.12
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-26, -145, 0)
	rim.light_color = Color("ffd0a8")
	rim.light_energy = 0.24
	rim.light_specular = 0.0
	add_child(rim)

	_cam = Camera3D.new()
	_cam.position = Vector3(-0.4, 5.6, 10.2)
	_cam.look_at_from_position(_cam.position, Vector3(0.2, 0.7, -0.5))
	_cam.fov = 48
	add_child(_cam)
	var shaker := SwCameraShake.new()
	shaker.max_offset = 0.22
	_cam.add_child(shaker)

	# Reflective dark industrial slate floor with tactical range lanes.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	vec2 g = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(0.0005));
	float grid = 1.0 - min(min(g.x, g.y), 1.0);
	float lane = 1.0 - smoothstep(0.0, 0.04, abs(p.y - 0.0));
	float zone = 1.0 - smoothstep(0.0, 0.05, abs(length(p - vec2(4.2, -0.5)) - 3.6));
	float fade = clamp(1.0 - length(p) / 24.0, 0.0, 1.0);
	float slate = 0.5 + 0.5 * sin(p.x * 1.7 + sin(p.y * 1.3)) * cos(p.y * 2.0 - cos(p.x * 1.5));
	vec3 base = vec3(0.024, 0.024, 0.028) + vec3(0.003) * slate * fade;
	vec3 marks = vec3(0.052, 0.052, 0.060) * grid * 0.55 + vec3(0.18, 0.13, 0.07) * zone * 0.7 + vec3(0.09, 0.09, 0.10) * lane * 0.35;
	ALBEDO = base + marks * fade;
	METALLIC = 0.15;
	ROUGHNESS = clamp(0.32 + 0.10 * slate - zone * 0.08, 0.20, 0.48);
	SPECULAR = 0.5;
}
"""
	var gm := ShaderMaterial.new()
	gm.shader = sh
	ground.material_override = gm
	add_child(ground)

	var col := GPUParticlesCollisionBox3D.new()
	col.size = Vector3(60, 1.0, 60)
	col.position = Vector3(0, -0.5, 0)
	add_child(col)

	# Brazier pedestal for campfire
	var brazier := _cyl(0.45, 0.55, 0.42, Color("252932"), 0.7, 0.35)
	brazier.position = Vector3(-5.8, 0.21, -3.4)
	add_child(brazier)

	# Armored plasma turret
	var base := _cyl(0.7, 0.85, 0.28, Color("242934"), 0.7, 0.35)
	base.position = Vector3(-5.8, 0.14, 2.0)
	add_child(base)
	_turret = Node3D.new()
	_turret.position = Vector3(-5.8, 0.52, 2.0)
	add_child(_turret)
	var hull := _box(Vector3(0.95, 0.52, 1.05), Color("3c4556"), 0.55, 0.32)
	_turret.add_child(hull)
	var trim := _emissive_box(Vector3(0.98, 0.06, 0.75), Color("48c8ff"), 2.2)
	trim.position = Vector3(0, 0.12, 0.05)
	_turret.add_child(trim)
	_barrel_group = Node3D.new()
	_turret.add_child(_barrel_group)
	for x_off in [-0.18, 0.18]:
		var barrel := _box(Vector3(0.14, 0.14, 1.15), Color("222730"), 0.8, 0.25)
		barrel.position = Vector3(x_off, 0.16, -0.78)
		_barrel_group.add_child(barrel)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.16, -1.4)
	_barrel_group.add_child(_muzzle)

	# Laser emitter pylon (demonstrates live SwEffect.set_beam())
	_laser_pylon = Node3D.new()
	_laser_pylon.position = Vector3(-4.2, 0.0, -1.2)
	add_child(_laser_pylon)
	var pbody := _cyl(0.22, 0.34, 1.65, Color("29303e"), 0.7, 0.3)
	pbody.position = Vector3(0, 0.825, 0)
	_laser_pylon.add_child(pbody)
	var phead := _emissive_box(Vector3(0.28, 0.28, 0.28), Color("ff4868"), 3.0)
	phead.position = Vector3(0, 1.72, 0)
	_laser_pylon.add_child(phead)
	_laser_tip = Node3D.new()
	_laser_tip.position = Vector3(0, 1.72, 0)
	_laser_pylon.add_child(_laser_tip)

	# Three armored target monoliths with emissive cores
	for i in 3:
		var pivot := Node3D.new()
		pivot.position = Vector3(2.8 + i * 1.55, 0.0, -2.1 + i * 1.6)
		add_child(pivot)
		var stand := _cyl(0.45, 0.52, 0.16, Color("1f232c"), 0.65, 0.35)
		stand.position = Vector3(0, 0.08, 0)
		pivot.add_child(stand)
		var plate := _box(Vector3(0.75, 1.55, 0.28), Color("703438"), 0.45, 0.35)
		plate.position = Vector3(0, 0.94, 0)
		pivot.add_child(plate)
		var core := _emissive_box(Vector3(0.22, 0.95, 0.30), Color("ff6a40"), 1.8)
		core.position = Vector3(0, 0.94, 0)
		pivot.add_child(core)
		_targets.append({"node": pivot, "plate": plate, "tilt": 0.0, "alive": true})

	# Melee training dummy
	_dummy = Node3D.new()
	_dummy.position = Vector3(-0.8, 0.0, -3.2)
	add_child(_dummy)
	var dpost := _cyl(0.26, 0.32, 1.85, Color("5a4e3e"), 0.25, 0.55)
	dpost.position = Vector3(0, 0.925, 0)
	_dummy.add_child(dpost)
	var dcross := _box(Vector3(1.05, 0.18, 0.18), Color("463d32"), 0.25, 0.55)
	dcross.position = Vector3(0, 1.35, 0)
	_dummy.add_child(dcross)


func _build_aov_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_aov_rect = ColorRect.new()
	_aov_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aov_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aov_rect.visible = false
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform int mode = 0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	if (mode == 1) {
		COLOR = vec4(vec3(y), 1.0);
	} else if (mode == 2) {
		float line = 1.0 - step(0.0012, abs(SCREEN_UV.x - 0.5));
		COLOR = vec4(mix(SCREEN_UV.x < 0.5 ? c : vec3(y), vec3(0.92), line * 0.65), 1.0);
	} else {
		COLOR = vec4(c, 1.0);
	}
}
"""
	_aov_mat = ShaderMaterial.new()
	_aov_mat.shader = sh
	_aov_rect.material = _aov_mat
	layer.add_child(_aov_rect)


func _build_hud() -> void:
	var font_mono := SystemFont.new()
	font_mono.font_names = PackedStringArray(["SF Mono", "JetBrains Mono", "Menlo", "Consolas", "DejaVu Sans Mono"])
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 34
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.047, 0.047, 0.055, 0.88)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.085)
	sb.border_width_bottom = 1
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	bar.add_theme_stylebox_override("panel", sb)
	layer.add_child(bar)
	var h := HBoxContainer.new()
	bar.add_child(h)
	_hud_left = Label.new()
	_hud_left.add_theme_font_override("font", font_mono)
	_hud_left.add_theme_font_size_override("font_size", 11)
	_hud_left.add_theme_color_override("font_color", Color("94949d"))
	_hud_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_hud_left)
	_hud_right = Label.new()
	_hud_right.add_theme_font_override("font", font_mono)
	_hud_right.add_theme_font_size_override("font_size", 11)
	_hud_right.add_theme_color_override("font_color", Color("5c5c66"))
	_hud_right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_hud_right)


func _box(size: Vector3, color: Color, metallic: float = 0.2, roughness: float = 0.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	mi.material_override = m
	return mi


func _cyl(r_top: float, r_bot: float, h: float, color: Color, metallic: float = 0.4, roughness: float = 0.4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	mi.material_override = m
	return mi


func _emissive_box(size: Vector3, color: Color, energy: float) -> MeshInstance3D:
	var mi := _box(size, color, 0.1, 0.2)
	var m := mi.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return mi


func _process(delta: float) -> void:
	var sim_dt := delta * (0.3 if _slowmo else 1.0)
	_time += sim_dt
	_recoil = lerpf(_recoil, 0.0, minf(1.0, sim_dt * 12.0))
	_barrel_group.position.z = _recoil
	for td in _targets:
		td.tilt = lerpf(td.tilt, 0.0, minf(1.0, sim_dt * 8.0))
		(td.plate as Node3D).rotation.z = td.tilt

	_fire_timer -= sim_dt
	if _fire_timer <= 0.0:
		_fire_timer = FIRE_INTERVAL
		_fire()
	_slash_timer -= sim_dt
	if _slash_timer <= 0.0:
		_slash_timer = 1.3
		var x := _dummy.global_transform.translated_local(Vector3(0, 0.0, 0.75))
		var fx := Sparkwright.spawn(&"melee_slash", x, {"tint": Color("6ce0ff")})
		if fx and _slowmo:
			fx.speed_scale = 0.3
	_update_laser(sim_dt)
	_move_bolts(sim_dt)
	_cam.position.x = -0.4 + sin(_time * 0.25) * 0.7
	_cam.look_at(Vector3(0.2, 0.75, -0.5), Vector3.UP)
	var aov_names := ["RGB", "Y", "Split"]
	_hud_left.text = "Sparkwright Range   |   LClick inferno_nova   RClick void_singularity   E arcane_telegraph   V aov:%s   Space slow:%s" % [
		aov_names[_aov_idx], "0.3x" if _slowmo else "1.0x"]
	_hud_right.text = "%d fps  ·  %d live  ·  %d pooled  ·  %d hits" % [
		Engine.get_frames_per_second(), Sparkwright.live_count(), Sparkwright.pooled_count(), _hits]
	_capture()


func _update_laser(dt: float) -> void:
	_laser_timer -= dt
	if _laser_fx and is_instance_valid(_laser_fx) and _laser_fx.is_playing() and _laser_target:
		var from := _laser_tip.global_position
		var to := _laser_target.global_position + Vector3(0, 1.0, 0)
		_laser_fx.set_beam(&"core", from, to, true)
		_laser_fx.set_beam(&"sheath", from, to, true)
	if _laser_timer <= 0.0:
		_laser_timer = 2.1
		var alive := _targets.filter(func(t): return t.alive)
		if alive.is_empty():
			return
		var pick: Dictionary = alive[_rng.randi() % alive.size()]
		_laser_target = pick.node
		_laser_fx = Sparkwright.spawn(&"laser_beam", Transform3D.IDENTITY, {"tint": Color("ff4068")})
		if _laser_fx:
			var from := _laser_tip.global_position
			var to := _laser_target.global_position + Vector3(0, 1.0, 0)
			_laser_fx.set_beam(&"core", from, to, true)
			_laser_fx.set_beam(&"sheath", from, to, true)
			if _slowmo:
				_laser_fx.speed_scale = 0.3
			Sparkwright.spawn(&"hit_spark", Transform3D(Basis(), to), {"tint": Color("ff5078")})


func _fire() -> void:
	var alive := _targets.filter(func(t): return t.alive)
	if alive.is_empty():
		return
	var td: Dictionary = alive[_rng.randi() % alive.size()]
	var target: Node3D = td.node
	_turret.look_at(Vector3(target.global_position.x, _turret.global_position.y, target.global_position.z))
	_recoil = 0.24
	var mf := Sparkwright.spawn_attached(&"muzzle_flash", _muzzle)
	if mf and _slowmo:
		mf.speed_scale = 0.3
	var bolt := Node3D.new()
	add_child(bolt)
	bolt.global_position = _muzzle.global_position
	var trail := Sparkwright.spawn_attached(&"projectile_trail", bolt, {"tint": Color("58d8ff")})
	if trail and _slowmo:
		trail.speed_scale = 0.3
	_bolts.append({"node": bolt, "trail": trail, "td": td})


func _move_bolts(delta: float) -> void:
	for b in _bolts.duplicate():
		var bolt: Node3D = b.node
		var td: Dictionary = b.td
		var target: Node3D = td.node
		var aim := target.global_position + Vector3(0, 0.95, 0)
		var to := aim - bolt.global_position
		var step := BOLT_SPEED * delta
		if to.length() <= step:
			_bolts.erase(b)
			_hit(td, bolt.global_position, -to.normalized())
			var trail = b.trail
			if trail and is_instance_valid(trail):
				var xf: Transform3D = trail.global_transform
				trail.reparent(self)
				trail.global_transform = xf
				trail.stop(Sparkwright.STOP_SOFT)
			bolt.queue_free()
		else:
			bolt.global_position += to.normalized() * step


func _hit(td: Dictionary, point: Vector3, normal: Vector3) -> void:
	_hits += 1
	td.tilt = -0.22
	var side := normal.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	var xf := Transform3D(Basis(side.normalized(), normal, side.cross(normal).normalized()), point)
	var sp := Sparkwright.spawn(&"hit_spark", xf, {"tint": Color("ffb848")})
	if sp and _slowmo:
		sp.speed_scale = 0.3
	if _hits % 4 == 0:
		var target: Node3D = td.node
		var ex := Sparkwright.spawn(&"inferno_nova" if _hits % 8 == 0 else &"ground_slam",
			Transform3D(Basis(), Vector3(target.global_position.x, 0, target.global_position.z)))
		if ex and _slowmo:
			ex.speed_scale = 0.3
		td.alive = false
		target.visible = false
		get_tree().create_timer(1.8).timeout.connect(func():
			td.alive = true
			target.visible = true
		)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				_slowmo = not _slowmo
				for n in Sparkwright.get_node("Live").get_children():
					if n is SwEffect:
						n.speed_scale = 0.3 if _slowmo else 1.0
			KEY_V:
				_aov_idx = (_aov_idx + 1) % 3
				_aov_mat.set_shader_parameter("mode", _aov_idx)
				_aov_rect.visible = _aov_idx > 0
			KEY_E:
				var fx := Sparkwright.spawn(&"arcane_telegraph", Transform3D(Basis(), Vector3(0.4, 0.0, 0.4)))
				if fx and _slowmo:
					fx.speed_scale = 0.3
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var orig := _cam.project_ray_origin(mb.position)
			var dir := _cam.project_ray_normal(mb.position)
			if absf(dir.y) > 0.001:
				var t := -orig.y / dir.y
				if t > 0.0 and t < 60.0:
					var hit := orig + dir * t
					var id: StringName = &"inferno_nova" if mb.button_index == MOUSE_BUTTON_LEFT else &"void_singularity"
					var fx := Sparkwright.spawn(id, Transform3D(Basis(), hit))
					if fx and _slowmo:
						fx.speed_scale = 0.3


func _capture() -> void:
	if _capture_dir == "" or _capture_times.is_empty():
		return
	if _time >= _capture_times[0]:
		var t: float = _capture_times.pop_front()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_capture_dir.path_join("demo_%04d.png" % int(t * 1000)))
		if _capture_times.is_empty():
			var f := FileAccess.open(_capture_dir.path_join("stats.json"), FileAccess.WRITE)
			f.store_string(JSON.stringify({"hits": _hits, "live": Sparkwright.live_count(), "pooled": Sparkwright.pooled_count()}))
			f.close()
			get_tree().quit()
