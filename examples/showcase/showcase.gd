extends Node3D
## Showcase: tours all 28 archetypes in the library on a studio stage with reflective
## slate lighting, floor particle collisions, interactive orbit camera, slow-mo and
## live parameter tinting — built strictly on the public runtime API.
##
##   Left / Right   previous / next effect        Space      replay
##   Drag / Wheel   orbit camera / zoom           T          cycle tint override
##   1 / 2 / 3      speed 0.25x / 0.5x / 1.0x     A          auto-advance on/off
##   Q              quality low / medium / high   S          shared-instancing spam
##   H              hide HUD
##
## Run:  godot --path examples res://showcase/showcase.tscn
## Tour: append  -- --tour  to play every effect once and quit (for --write-movie).
## Stills: append  -- --capture /abs/dir  to save one frame per effect and quit.

const ARCH_DIR := "res://addons/sparkwright/library/archetypes/"
const MANIFEST := "res://addons/sparkwright/library/manifest.json"
const ORDER := [
	&"inferno_nova", &"void_singularity", &"arcane_telegraph", &"explosion_large", &"impact_spark",
	&"muzzle_flash", &"sword_slash", &"magic_burst", &"explosion_small", &"ground_slam",
	&"lightning_strike", &"laser_beam", &"comet", &"projectile_orb", &"heal_aura",
	&"buff_loop", &"shield_bubble", &"portal_swirl", &"telegraph_circle", &"telegraph_cone",
	&"pickup_sparkle", &"dissolve_out", &"hit_dirt", &"water_splash", &"impact_dust",
	&"campfire", &"smoke_column", &"smoke_plume",
]
const SLOT := 3.4
const QUALITY_NAMES := ["low", "medium", "high"]
const TINT_PRESETS := [
	{"name": "default", "color": null},
	{"name": "cyan", "color": Color("48d8ff")},
	{"name": "gold", "color": Color("ffc040")},
	{"name": "crimson", "color": Color("ff4455")},
	{"name": "emerald", "color": Color("48ff98")},
	{"name": "violet", "color": Color("b868ff")},
]
const CAPTURE_AT := {
	&"inferno_nova": 0.45, &"void_singularity": 0.45, &"arcane_telegraph": 0.65,
	&"explosion_large": 0.24, &"impact_spark": 0.05, &"muzzle_flash": 0.03,
	&"sword_slash": 0.10, &"magic_burst": 0.36, &"explosion_small": 0.16,
	&"ground_slam": 0.30, &"lightning_strike": 0.10, &"laser_beam": 0.12,
	&"telegraph_circle": 0.75, &"telegraph_cone": 0.65, &"dissolve_out": 0.75,
	&"hit_dirt": 0.16, &"water_splash": 0.18, &"impact_dust": 0.14,
}

var _index := 0
var _auto := true
var _clock := 0.0
var _replay_at := 0.0
var _live: Array = []
var _meta := {}
var _quality := 2
var _speed := 1.0
var _tint_idx := 0
var _spam := false
var _spam_acc := 0.0
var _spam_count := 0
var _tour := false
var _capture_dir := ""
var _captured := false
var _cam: Camera3D
var _cam_target := Vector3.ZERO
var _cam_dist := 6.0
var _cam_yaw := 0.35
var _cam_pitch := 0.38
var _dragging := false
var _manual_orbit := false
var _mover: Node3D
var _hud: Control
var _counter: Label
var _title: Label
var _tags: Label
var _desc: Label
var _status: Label
var _cue: Label
var _cue_panel: PanelContainer
var _cue_fade := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	var args := OS.get_cmdline_user_args()
	_tour = args.has("--tour")
	var ci := args.find("--capture")
	if ci >= 0 and ci + 1 < args.size():
		_capture_dir = args[ci + 1]
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		_tour = true
	_load_meta()
	for id in ORDER:
		Sparkwright.register(id, ARCH_DIR + String(id) + ".vfx")
	Sparkwright.register(&"spark_spam", "res://fx/spark_spam.vfx")
	Sparkwright.effect_cue.connect(_on_cue)
	_build_stage()
	_build_hud()
	await Sparkwright.prewarm(ORDER, 1)
	_show(0)


func _load_meta() -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var descriptions := {}
	if manifest is Dictionary:
		for a in manifest.get("assets", []):
			if a.get("kind") == "archetype":
				descriptions[a.id] = a.get("description", "")
	for id in ORDER:
		var path := ARCH_DIR + String(id) + ".vfx"
		var scene := load(path) as PackedScene
		if scene == null:
			var r := SwCompiler.load_vfx(path)
			scene = r.get("scene")
		var fx: Node = scene.instantiate()
		var m := {
			"description": descriptions.get(String(id), ""),
			"loop": fx.loop,
			"radius": fx.bounds_radius,
			"importance": fx.importance,
			"layers": fx.layer_count,
			"duration": fx.duration,
			"has_tint": fx.param_specs.has("tint"),
		}
		fx.free()
		_meta[id] = m


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("090b10")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("1e2636")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.glow_enabled = true
	e.glow_intensity = 0.85
	e.glow_strength = 1.05
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.92
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.fog_enabled = true
	e.fog_light_color = Color("090b10")
	e.fog_density = 0.018
	env.environment = e
	add_child(env)

	# Three-point studio lighting: cool key with soft shadows + warm rim fill.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 32, 0)
	key.light_color = Color("c8dcff")
	key.light_energy = 0.45
	key.light_specular = 0.12
	key.shadow_enabled = true
	key.shadow_blur = 1.6
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28, -142, 0)
	rim.light_color = Color("ffcca0")
	rim.light_energy = 0.24
	rim.light_specular = 0.0
	add_child(rim)

	# Reflective dark studio slate floor with precision 1m/5m grid and range rings.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 90)
	ground.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	float dist = length(p);
	vec2 g1 = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(0.0005));
	float minor_grid = 1.0 - min(min(g1.x, g1.y), 1.0);
	vec2 g5 = abs(fract(p * 0.2 - 0.5) - 0.5) / max(fwidth(p * 0.2), vec2(0.0005));
	float major_grid = 1.0 - min(min(g5.x, g5.y), 1.0);
	float ring_1 = 1.0 - smoothstep(0.0, 0.025, abs(dist - 1.0));
	float ring_2 = 1.0 - smoothstep(0.0, 0.028, abs(dist - 2.0));
	float ring_3 = 1.0 - smoothstep(0.0, 0.030, abs(dist - 3.0));
	float rings = max(ring_1 * 0.45, max(ring_2 * 0.65, ring_3 * 0.4));
	float fade = clamp(1.0 - dist / 28.0, 0.0, 1.0);
	float slate = 0.5 + 0.5 * sin(p.x * 1.9 + sin(p.y * 1.4)) * cos(p.y * 2.1 - cos(p.x * 1.7));
	vec3 base = vec3(0.020, 0.024, 0.034) + vec3(0.005) * slate * fade;
	vec3 grid_col = vec3(0.055, 0.070, 0.10) * minor_grid * 0.55 + vec3(0.095, 0.125, 0.175) * major_grid;
	vec3 ring_col = vec3(0.18, 0.26, 0.36) * rings;
	ALBEDO = base + (grid_col + ring_col) * fade;
	METALLIC = 0.15;
	ROUGHNESS = clamp(0.32 + 0.10 * slate - rings * 0.10, 0.20, 0.48);
	SPECULAR = 0.5;
}
"""
	var gm := ShaderMaterial.new()
	gm.shader = sh
	ground.material_override = gm
	add_child(ground)

	# GPU particle collider under the studio floor so bouncing sparks & debris react to it.
	var col := GPUParticlesCollisionBox3D.new()
	col.size = Vector3(80, 1.0, 80)
	col.position = Vector3(0, -0.5, 0)
	add_child(col)

	# Architectural scale reference monolith (1.8 m human height with 0.5 m / 1.0 m / 1.8 m ticks).
	_build_scale_monolith(Vector3(-2.6, 0.0, -0.9))

	# Outer studio ring border for framing depth.
	var plinth := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 6.2
	torus.outer_radius = 6.45
	torus.rings = 72
	plinth.mesh = torus
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("171b24")
	pmat.metallic = 0.65
	pmat.roughness = 0.35
	plinth.material_override = pmat
	plinth.position = Vector3(0, 0.02, 0)
	plinth.scale = Vector3(1.0, 0.18, 1.0)
	add_child(plinth)

	_cam = Camera3D.new()
	_cam.fov = 46
	add_child(_cam)
	var shaker := SwCameraShake.new()
	shaker.max_offset = 0.18
	_cam.add_child(shaker)

	_mover = Node3D.new()
	add_child(_mover)


func _build_scale_monolith(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = 1.8
	body.mesh = cap
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("3c4352")
	bmat.metallic = 0.35
	bmat.roughness = 0.38
	body.material_override = bmat
	body.position = Vector3(0, 0.9, 0)
	root.add_child(body)
	var base_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.36
	cyl.bottom_radius = 0.42
	cyl.height = 0.08
	base_mesh.mesh = cyl
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("1f2430")
	base_mat.metallic = 0.7
	base_mat.roughness = 0.3
	base_mesh.material_override = base_mat
	base_mesh.position = Vector3(0, 0.04, 0)
	root.add_child(base_mesh)
	# Subtle emissive ring at 1.0 m mark for instant visual scale reading.
	var tick := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.215
	ring.outer_radius = 0.232
	ring.rings = 32
	tick.mesh = ring
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("64b4e8")
	tmat.emission_enabled = true
	tmat.emission = Color("64b4e8")
	tmat.emission_energy_multiplier = 1.2
	tick.material_override = tmat
	tick.position = Vector3(0, 1.0, 0)
	tick.scale = Vector3(1.0, 0.4, 1.0)
	root.add_child(tick)


func _panel_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)

	# Top-left studio title card
	var card := PanelContainer.new()
	card.position = Vector2(28, 24)
	card.custom_minimum_size = Vector2(460, 0)
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.09, 0.72), Color(0.28, 0.34, 0.48, 0.45), 12))
	_hud.add_child(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)
	var brand := _label(13, Color("7f94b8"))
	brand.text = "SPARKWRIGHT  ·  GODOT 4 VFX"
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(brand)
	_counter = _label(13, Color("90a0bc"))
	top_row.add_child(_counter)

	_title = _label(34, Color("f4f6fa"))
	vbox.add_child(_title)
	_tags = _label(15, Color("ffb85c"))
	vbox.add_child(_tags)
	_desc = _label(15, Color("b8c2d4"))
	_desc.custom_minimum_size = Vector2(440, 0)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_desc)

	# Top-center cue badge
	_cue_panel = PanelContainer.new()
	_cue_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cue_panel.position = Vector2(-120, 24)
	_cue_panel.custom_minimum_size = Vector2(240, 0)
	_cue_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.14, 0.20, 0.85), Color(0.35, 0.78, 0.98, 0.7), 20))
	_cue_panel.modulate.a = 0.0
	_hud.add_child(_cue_panel)
	_cue = _label(16, Color("8ee6ff"))
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue_panel.add_child(_cue)

	# Bottom telemetry bar
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 28
	bar.offset_right = -28
	bar.offset_top = -54
	bar.offset_bottom = -16
	bar.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.09, 0.72), Color(0.24, 0.30, 0.42, 0.35), 8))
	_hud.add_child(bar)
	_status = _label(14, Color("92a0b8"))
	bar.add_child(_status)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _show(i: int) -> void:
	_index = wrapi(i, 0, ORDER.size())
	_clock = 0.0
	_captured = false
	for fx in _live:
		if is_instance_valid(fx):
			fx.stop(Sparkwright.STOP_HARD if _capture_dir != "" else Sparkwright.STOP_SOFT)
	_live.clear()
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	_counter.text = "%02d / %02d" % [_index + 1, ORDER.size()]
	_title.text = String(id)
	var tags := []
	if m.importance != "":
		tags.append(String(m.importance).to_upper())
	tags.append("LOOP" if m.loop else "ONE-SHOT")
	tags.append("%d LAYERS" % m.layers)
	tags.append("R %.1f m" % m.radius)
	_tags.text = "  ·  ".join(tags)
	_desc.text = m.description
	if not _manual_orbit:
		_cam_dist = clampf(m.radius * 1.9 + 1.8, 3.6, 13.5)
	_cam_target = Vector3(0, clampf(m.radius * 0.32, 0.45, 1.5), 0)
	_play()


func _current_params() -> Dictionary:
	var id: StringName = ORDER[_index]
	var preset: Dictionary = TINT_PRESETS[_tint_idx]
	if preset.color != null and _meta[id].has_tint:
		return {"tint": preset.color}
	return {}


func _play() -> void:
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	_replay_at = _clock + maxf(m.duration + 0.65, 1.7)
	var fx: SwEffect
	if id == &"comet":
		fx = Sparkwright.spawn_attached(id, _mover, _current_params())
	else:
		fx = Sparkwright.spawn(id, Transform3D.IDENTITY, _current_params())
	if fx:
		fx.speed_scale = _speed
		_live.append(fx)


func _process(delta: float) -> void:
	_clock += delta
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	var a := _clock * 1.65
	_mover.position = Vector3(cos(a) * 2.4, 1.05 + sin(a * 2.0) * 0.3, sin(a) * 2.4)
	# Demonstrate live set_beam() retargeting on laser_beam!
	if id == &"laser_beam":
		var tip := Vector3(sin(_clock * 2.8) * 1.8, 0.25 + absf(cos(_clock * 1.9)) * 1.2, -4.5)
		for fx in _live:
			if is_instance_valid(fx) and fx.is_playing():
				fx.set_beam(&"core", Vector3(0, 0.9, 0.5), tip)
				fx.set_beam(&"sheath", Vector3(0, 0.9, 0.5), tip)
	if not m.loop and _clock >= _replay_at:
		_play()
	if _auto and _clock >= SLOT:
		if _tour and _index == ORDER.size() - 1:
			get_tree().quit()
			return
		_show(_index + 1)
	_update_camera(delta)
	_update_spam(delta)
	_update_hud(delta)
	_capture(m)


func _update_camera(delta: float) -> void:
	if not _dragging and not _manual_orbit:
		_cam_yaw += delta * 0.14
	var cp := cos(_cam_pitch)
	var want := _cam_target + Vector3(sin(_cam_yaw) * cp, sin(_cam_pitch), cos(_cam_yaw) * cp) * _cam_dist
	_cam.position = _cam.position.lerp(want, minf(1.0, delta * 6.0)) if _cam.position != Vector3.ZERO else want
	_cam.look_at(_cam_target, Vector3.UP)


func _update_spam(delta: float) -> void:
	if not _spam:
		return
	_spam_acc += delta * 160.0
	while _spam_acc >= 1.0:
		_spam_acc -= 1.0
		_spam_count += 1
		var p := Vector3(_rng.randf_range(-4.5, 4.5), 0.02, _rng.randf_range(-3.5, 3.5))
		Sparkwright.spawn(&"spark_spam", Transform3D(Basis(), p))


func _update_hud(delta: float) -> void:
	_cue_fade = maxf(0.0, _cue_fade - delta)
	_cue_panel.modulate.a = clampf(_cue_fade * 2.0, 0.0, 1.0)
	var spam := "  ·  shared spam: 160/s (%d)" % _spam_count if _spam else ""
	var tint_name: String = TINT_PRESETS[_tint_idx].name
	_status.text = "←/→ effect   Drag/Wheel orbit   Space replay   T tint:%s   1/2/3 %.2fx   Q %s   A auto:%s   S spam   H hide     |     %d fps · %d live · %d pooled%s" % [
		tint_name, _speed, QUALITY_NAMES[_quality], "on" if _auto else "off",
		Engine.get_frames_per_second(), Sparkwright.live_count(), Sparkwright.pooled_count(), spam]


func _on_cue(_fx: Node, cue_name: StringName, _data: Dictionary) -> void:
	_cue.text = "cue · %s" % cue_name
	_cue_fade = 1.2


func _set_speed(s: float) -> void:
	_speed = s
	for fx in _live:
		if is_instance_valid(fx):
			fx.speed_scale = s


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				_manual_orbit = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = maxf(1.8, _cam_dist * 0.88)
			_manual_orbit = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = minf(26.0, _cam_dist * 1.12)
			_manual_orbit = true
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.008
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.006, 0.08, 1.35)
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_RIGHT:
			_show(_index + 1)
		KEY_LEFT:
			_show(_index - 1)
		KEY_SPACE:
			_play()
		KEY_A:
			_auto = not _auto
		KEY_T:
			_tint_idx = (_tint_idx + 1) % TINT_PRESETS.size()
			var p := _current_params()
			if p.has("tint"):
				for fx in _live:
					if is_instance_valid(fx):
						fx.set_param(&"tint", p.tint)
			else:
				_play()
		KEY_1:
			_set_speed(0.25)
		KEY_2:
			_set_speed(0.5)
		KEY_3:
			_set_speed(1.0)
		KEY_Q:
			_quality = (_quality + 1) % 3
			Sparkwright.set_budget(256, _quality)
		KEY_S:
			_spam = not _spam
		KEY_R:
			_manual_orbit = false
		KEY_H:
			_hud.visible = not _hud.visible


func _capture(m: Dictionary) -> void:
	if _capture_dir == "" or _captured:
		return
	var at: float = CAPTURE_AT.get(ORDER[_index], 1.4 if m.loop else 0.25)
	if _clock < at:
		return
	_captured = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_capture_dir.path_join("%02d_%s.png" % [_index, ORDER[_index]]))
