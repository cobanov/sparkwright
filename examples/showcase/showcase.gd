extends Node3D
## Showcase: plays every archetype in the library on a dark stage, one at a time,
## using only the public runtime API.
##
##   Left / Right   previous / next effect        Space   replay
##   A              auto-advance on or off         Q       quality low / medium / high
##   S              shared-instancing stress test  H       hide the text
##
## Run:  godot --path examples res://showcase/showcase.tscn
## Tour: append  -- --tour  to play every effect once and quit (for --write-movie).
## Stills: append  -- --capture /abs/dir  to save one frame per effect and quit.

const ARCH_DIR := "res://addons/sparkwright/library/archetypes/"
const MANIFEST := "res://addons/sparkwright/library/manifest.json"
const ORDER := [
	&"impact_spark", &"muzzle_flash", &"sword_slash", &"magic_burst", &"explosion_small",
	&"ground_slam", &"lightning_strike", &"emp_pulse", &"laser_beam", &"comet", &"projectile_orb",
	&"heal_aura", &"shield_bubble", &"portal_swirl", &"pickup_sparkle", &"dissolve_out",
	&"impact_dust", &"campfire", &"smoke_plume",
]
const SLOT := 3.2  # seconds per effect in auto mode
const QUALITY_NAMES := ["low", "medium", "high"]
## Seconds after the start at which --capture takes its still (near the peak).
const CAPTURE_AT := {&"impact_spark": 0.05, &"muzzle_flash": 0.03, &"sword_slash": 0.1, &"magic_burst": 0.42,
	&"explosion_small": 0.12, &"ground_slam": 0.45, &"lightning_strike": 0.1, &"emp_pulse": 0.42, &"laser_beam": 0.08,
	&"dissolve_out": 0.9, &"impact_dust": 0.12}

var _index := 0
var _auto := true
var _clock := 0.0
var _replay_at := 0.0
var _live: Array = []
var _meta := {}
var _quality := 2
var _spam := false
var _spam_acc := 0.0
var _spam_count := 0
var _tour := false
var _capture_dir := ""
var _captured := false
var _cam: Camera3D
var _cam_target := Vector3.ZERO
var _cam_dist := 6.0
var _cam_yaw := 0.0
var _mover: Node3D
var _hud: Control
var _title: Label
var _desc: Label
var _tags: Label
var _status: Label
var _cue: Label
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
	Sparkwright.prewarm(ORDER, 1)
	_show(0)


func _load_meta() -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var descriptions := {}
	if manifest is Dictionary:
		for a in manifest.get("assets", []):
			if a.get("kind") == "archetype":
				descriptions[a.id] = a.get("description", "")
	for id in ORDER:
		# Exported games ship the compiled scene, not the .vfx text: read the effect node.
		var fx: Node = (load(ARCH_DIR + String(id) + ".vfx") as PackedScene).instantiate()
		var m := {"description": descriptions.get(String(id), ""), "loop": fx.loop,
			"radius": fx.bounds_radius, "importance": fx.importance, "layers": fx.layer_count,
			"duration": fx.duration}
		fx.free()
		_meta[id] = m


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0e1014")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("1c2029")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.05
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.35
	add_child(sun)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = abs(fract(wp.xz - 0.5) - 0.5) / fwidth(wp.xz);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float fade = clamp(1.0 - length(wp.xz) / 22.0, 0.0, 1.0);
	ALBEDO = vec3(0.028, 0.031, 0.04) + vec3(0.05, 0.056, 0.075) * line * fade;
	ROUGHNESS = 0.9;
}
"""
	var gm := ShaderMaterial.new()
	gm.shader = sh
	ground.material_override = gm
	add_child(ground)

	# A person-sized pillar for scale, as on the render stage.
	var pillar := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.25
	cap.height = 1.8
	pillar.mesh = cap
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("5a6070")
	pillar.material_override = pmat
	pillar.position = Vector3(-2.2, 0.9, -0.6)
	add_child(pillar)

	_cam = Camera3D.new()
	_cam.fov = 50
	add_child(_cam)
	var shaker := SwCameraShake.new()
	shaker.max_offset = 0.18
	_cam.add_child(shaker)

	_mover = Node3D.new()
	add_child(_mover)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)
	var brand := _label(22, Color("9aa3b5"))
	brand.text = "SPARKWRIGHT"
	brand.position = Vector2(36, 28)
	_title = _label(44, Color("f2f4f8"))
	_title.position = Vector2(34, 56)
	_tags = _label(18, Color("ffb860"))
	_tags.position = Vector2(36, 112)
	_desc = _label(19, Color("c2c8d4"))
	_desc.position = Vector2(36, 142)
	_desc.size = Vector2(560, 120)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cue = _label(24, Color("7fe0ff"))
	_cue.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cue.position = Vector2(-120, 40)
	_cue.size = Vector2(240, 40)
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status = _label(16, Color("7a8294"))
	_status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status.position = Vector2(36, -48)
	for l in [brand, _title, _tags, _desc, _cue, _status]:
		_hud.add_child(l)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _show(i: int) -> void:
	_index = wrapi(i, 0, ORDER.size())
	_clock = 0.0
	_captured = false
	for fx in _live:
		if is_instance_valid(fx):
			fx.stop(Sparkwright.STOP_SOFT)
	_live.clear()
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	_title.text = String(id)
	var tags := []
	if m.importance != "":
		tags.append(m.importance)
	tags.append("loop" if m.loop else "one-shot")
	tags.append("%d layers" % m.layers)
	_tags.text = "  ·  ".join(tags)
	_desc.text = m.description
	_cam_dist = clampf(m.radius * 2.0 + 1.6, 3.6, 12.0)
	_cam_target = Vector3(0, clampf(m.radius * 0.35, 0.4, 1.4), 0)
	_play()


func _play() -> void:
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	_replay_at = _clock + maxf(m.duration + 0.6, 1.6)
	if id == &"comet":
		# Trails only draw while the effect moves: fly the comet around the stage.
		_live.append(Sparkwright.spawn_attached(id, _mover))
	else:
		_live.append(Sparkwright.spawn(id))


func _process(delta: float) -> void:
	_clock += delta
	var id: StringName = ORDER[_index]
	var m: Dictionary = _meta[id]
	var a := _clock * 1.6
	_mover.position = Vector3(cos(a) * 2.4, 1.0 + sin(a * 2.0) * 0.3, sin(a) * 2.4)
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
	_cam_yaw += delta * 0.12
	var want := _cam_target + Vector3(sin(_cam_yaw) * 0.55, 0.42, cos(_cam_yaw) * 0.85).normalized() * _cam_dist
	_cam.position = _cam.position.lerp(want, minf(1.0, delta * 3.0)) if _cam.position != Vector3.ZERO else want
	_cam.look_at(_cam_target)


func _update_spam(delta: float) -> void:
	if not _spam:
		return
	_spam_acc += delta * 160.0
	while _spam_acc >= 1.0:
		_spam_acc -= 1.0
		_spam_count += 1
		var p := Vector3(_rng.randf_range(-4, 4), 0.02, _rng.randf_range(-3, 3))
		Sparkwright.spawn(&"spark_spam", Transform3D(Basis(), p))


func _update_hud(delta: float) -> void:
	_cue_fade = maxf(0.0, _cue_fade - delta)
	_cue.modulate.a = clampf(_cue_fade * 2.0, 0.0, 1.0)
	var spam := "  ·  shared spam: 160 spawns/s, %d total" % _spam_count if _spam else ""
	_status.text = "←/→ effect   Space replay   A auto %s   Q quality %s   S shared spam   H hide        %d fps  ·  %d live%s" % [
		"on" if _auto else "off", QUALITY_NAMES[_quality], Engine.get_frames_per_second(), Sparkwright.live_count(), spam]


func _on_cue(_fx: Node, cue_name: StringName, _data: Dictionary) -> void:
	_cue.text = "cue: %s" % cue_name
	_cue_fade = 1.2


func _unhandled_input(event: InputEvent) -> void:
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
		KEY_Q:
			_quality = (_quality + 1) % 3
			Sparkwright.set_budget(256, _quality)
		KEY_S:
			_spam = not _spam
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
