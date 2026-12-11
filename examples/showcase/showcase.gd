extends Node3D
## Sparkwright Studio Viewport: look-dev and inspection stage for all 28 library
## archetypes — built strictly on the public runtime API.
##
## Controls:
##   Left / Right   previous / next effect       Space      replay
##   Drag / Wheel   orbit camera / zoom          R          reset camera
##   V              AOV pass (RGB/Y/Split/Exp)   B          stage Dark / Bright
##   L              orbiting inspection light    T          cycle tint override
##   1 / 2 / 3      speed 0.25x / 0.5x / 1.0x    Q          quality low/med/high
##   A              auto-advance on / off        S          shared-instancing spam
##   I              toggle index rail            H          hide chrome
##
## Run:    godot --path examples res://showcase/showcase.tscn
## Tour:   append  -- --tour  to play every effect once and quit (for --write-movie).
## Stills: append  -- --capture /abs/dir  to save one frame per effect and quit.
## Flags:  --aov rgb|grayscale|split|exposure  --stage dark|bright  --effect <id>

const ARCH_DIR := "res://addons/sparkwright/library/archetypes/"
const MANIFEST := "res://addons/sparkwright/library/manifest.json"
const ORDER := [
	&"shield_bubble", &"gauss_rail", &"arcane_telegraph", &"explosion_large",
	&"inferno_nova", &"void_singularity", &"impact_spark",
	&"muzzle_flash", &"sword_slash", &"magic_burst", &"explosion_small", &"ground_slam",
	&"lightning_strike", &"laser_beam", &"comet", &"projectile_orb", &"heal_aura",
	&"buff_loop", &"portal_swirl", &"telegraph_circle", &"telegraph_cone",
	&"pickup_sparkle", &"dissolve_out", &"hit_dirt", &"water_splash", &"impact_dust",
	&"campfire", &"smoke_column", &"smoke_plume",
]
const SLOT := 3.4
const QUALITY_NAMES := ["low", "med", "high"]
const AOV_NAMES := ["RGB", "Grayscale", "Split RGB|Y", "Exposure"]
const TINT_PRESETS := [
	{"name": "default", "color": null},
	{"name": "cyan", "color": Color("48d8ff")},
	{"name": "amber", "color": Color("f0a038")},
	{"name": "crimson", "color": Color("f04858")},
	{"name": "emerald", "color": Color("48e898")},
	{"name": "violet", "color": Color("b060ff")},
]
const CAPTURE_AT := {
	&"inferno_nova": 0.48, &"void_singularity": 0.52, &"arcane_telegraph": 0.68,
	&"explosion_large": 0.24, &"impact_spark": 0.05, &"muzzle_flash": 0.03,
	&"sword_slash": 0.10, &"magic_burst": 0.36, &"explosion_small": 0.16,
	&"ground_slam": 0.30, &"lightning_strike": 0.10, &"laser_beam": 0.12,
	&"telegraph_circle": 0.75, &"telegraph_cone": 0.65, &"dissolve_out": 0.75,
	&"hit_dirt": 0.16, &"water_splash": 0.18, &"impact_dust": 0.14,
}

# Neutral optical-darkroom palette (unslopped: zero blue-tinted glass boxes or glows).
const COL_BAR := Color(0.047, 0.047, 0.055, 0.88)
const COL_HAIRLINE := Color(1.0, 1.0, 1.0, 0.085)
const COL_TEXT_PRI := Color("ededf0")
const COL_TEXT_SEC := Color("94949d")
const COL_TEXT_MUT := Color("5c5c66")
const COL_ACCENT := Color("e29a3b")

var _index := 0
var _auto := true
var _clock := 0.0
var _replay_at := 0.0
var _live: Array = []
var _meta := {}
var _quality := 2
var _speed := 1.0
var _tint_idx := 0
var _aov_idx := 0
var _bright_stage := false
var _orbit_light := false
var _show_rail := true
var _spam := false
var _spam_acc := 0.0
var _spam_count := 0
var _tour := false
var _capture_dir := ""
var _capture_single := false
var _captured := false

var _env: Environment
var _ground_mat: ShaderMaterial
var _key_light: DirectionalLight3D
var _inspect_light: OmniLight3D
var _inspect_orb: MeshInstance3D
var _cam: Camera3D
var _cam_target := Vector3.ZERO
var _cam_dist := 6.0
var _cam_yaw := 0.35
var _cam_pitch := 0.38
var _dragging := false
var _manual_orbit := false
var _mover: Node3D

var _font_sans: SystemFont
var _font_mono: SystemFont
var _aov_rect: ColorRect
var _aov_mat: ShaderMaterial
var _hud: Control
var _rail_panel: PanelContainer
var _rail_buttons: Array[Button] = []
var _aov_buttons: Array[Button] = []
var _stage_btn: Button
var _light_btn: Button
var _speed_btn: Button
var _qual_btn: Button
var _counter: Label
var _fps_lbl: Label
var _title: Label
var _file_lbl: Label
var _spec_lbl: Label
var _desc: Label
var _time_lbl: Label
var _keys_lbl: Label
var _stats_lbl: Label
var _cue_dot: ColorRect
var _cue_lbl: Label
var _cue_fade := 0.0
var _playhead_fill: ColorRect
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_init_fonts()
	var args := OS.get_cmdline_user_args()
	_tour = args.has("--tour")
	var ci := args.find("--capture")
	if ci >= 0 and ci + 1 < args.size():
		_capture_dir = args[ci + 1]
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		_tour = true
	var ai := args.find("--aov")
	if ai >= 0 and ai + 1 < args.size():
		var m := String(args[ai + 1]).to_lower()
		_aov_idx = {"rgb": 0, "grayscale": 1, "y": 1, "split": 2, "exposure": 3}.get(m, 0)
	var si := args.find("--stage")
	if si >= 0 and si + 1 < args.size():
		_bright_stage = String(args[si + 1]).to_lower() == "bright"
	var start_idx := 0
	var ei := args.find("--effect")
	if ei >= 0 and ei + 1 < args.size():
		var want := StringName(args[ei + 1])
		var found := ORDER.find(want)
		if found >= 0:
			start_idx = found
			if _capture_dir != "":
				_capture_single = true
	if _tour and not _capture_single:
		_show_rail = false
	if args.has("--no-rail"):
		_show_rail = false

	_load_meta()
	for id in ORDER:
		Sparkwright.register(id, ARCH_DIR + String(id) + ".vfx")
	Sparkwright.register(&"spark_spam", "res://fx/spark_spam.vfx")
	Sparkwright.effect_cue.connect(_on_cue)
	_build_stage()
	_build_aov_overlay()
	_build_hud()
	_apply_stage_theme()
	_apply_aov()
	await Sparkwright.prewarm(ORDER, 1)
	_show(start_idx)


func _init_fonts() -> void:
	_font_sans = SystemFont.new()
	_font_sans.font_names = PackedStringArray(["SF Pro Text", "Inter", "Helvetica Neue", "Segoe UI", "DejaVu Sans"])
	_font_sans.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	_font_mono = SystemFont.new()
	_font_mono.font_names = PackedStringArray(["SF Mono", "JetBrains Mono", "Menlo", "Consolas", "DejaVu Sans Mono"])
	_font_mono.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO


func _load_meta() -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var descriptions := {}
	if manifest is Dictionary:
		for a in manifest.get("assets", []):
			if a.get("kind") == "archetype":
				descriptions[a.id] = a.get("description", "")
	for id in ORDER:
		var path := ARCH_DIR + String(id) + ".vfx"
		var raw := FileAccess.get_file_as_string(path)
		var doc = JSON.parse_string(raw)
		var features := _extract_features(doc if doc is Dictionary else {})
		var scene := load(path) as PackedScene
		if scene == null:
			var r := SwCompiler.load_vfx(path)
			scene = r.get("scene")
		var fx: Node = scene.instantiate()
		_meta[id] = {
			"description": descriptions.get(String(id), ""),
			"loop": fx.loop,
			"radius": fx.bounds_radius,
			"importance": fx.importance,
			"layers": fx.layer_count,
			"duration": fx.duration,
			"has_tint": fx.param_specs.has("tint"),
			"features": features,
		}
		fx.free()


static func _extract_features(doc: Dictionary) -> String:
	var tags: Array[String] = []
	var add := func(t: String):
		if not (t in tags):
			tags.append(t)
	for L in doc.get("layers", []):
		var t := String(L.get("type", ""))
		if t == "decal":
			if L.has("normal") or L.has("orm"):
				add.call("pbr decal")
			else:
				add.call("decal")
		elif t in ["beam", "trail", "shake"]:
			add.call(t)
		var mat: Dictionary = L.get("material", {})
		var sh := String(mat.get("shader", ""))
		if sh in ["sdf", "flow_map", "lit_alpha", "distortion", "fresnel", "sweep", "dissolve"]:
			add.call(sh)
		if mat.has("gradient"):
			add.call("1d lut")
		if float(mat.get("erode", 0.0)) > 0.0:
			add.call("erode")
		if bool(mat.get("polar_uv", false)):
			add.call("polar uv")
		if String(mat.get("blend", "")) in ["mul", "sub"]:
			add.call("blend " + String(mat.blend))
		if L.has("collision"):
			add.call("collision")
	return " · ".join(tags.slice(0, 5))


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("0a0a0c")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("1f2024")
	_env.ambient_light_energy = 0.52
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.72
	_env.glow_strength = 0.96
	_env.glow_bloom = 0.06
	_env.glow_hdr_threshold = 0.96
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env.fog_enabled = true
	_env.fog_light_color = Color("0a0a0c")
	_env.fog_density = 0.014
	env.environment = _env
	add_child(env)

	# Calibrated neutral studio lighting: clean key + subtle warm back fill.
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-50, 34, 0)
	_key_light.light_color = Color("eef2f8")
	_key_light.light_energy = 0.55
	_key_light.light_specular = 0.14
	_key_light.shadow_enabled = true
	_key_light.shadow_blur = 1.5
	add_child(_key_light)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-26, -142, 0)
	rim.light_color = Color("ffe6cc")
	rim.light_energy = 0.22
	rim.light_specular = 0.0
	add_child(rim)

	# Optional orbiting point light (L key) to inspect PBR decals & lit_alpha smoke relief.
	_inspect_light = OmniLight3D.new()
	_inspect_light.light_color = Color("fff0da")
	_inspect_light.light_energy = 4.5
	_inspect_light.omni_range = 10.0
	_inspect_light.visible = false
	add_child(_inspect_light)

	_inspect_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	_inspect_orb.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color("fff2dc")
	_inspect_orb.material_override = smat
	_inspect_orb.visible = false
	add_child(_inspect_orb)

	# Neutral calibrated obsidian/concrete studio floor with etched hairline grid.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 96)
	ground.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform float bright_mode = 0.0;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	float dist = length(p);
	vec2 g1 = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(0.0005));
	float minor_grid = 1.0 - min(min(g1.x, g1.y), 1.0);
	vec2 g5 = abs(fract(p * 0.2 - 0.5) - 0.5) / max(fwidth(p * 0.2), vec2(0.0005));
	float major_grid = 1.0 - min(min(g5.x, g5.y), 1.0);
	float ring_1 = 1.0 - smoothstep(0.0, 0.018, abs(dist - 1.0));
	float ring_2 = 1.0 - smoothstep(0.0, 0.020, abs(dist - 2.0));
	float ring_3 = 1.0 - smoothstep(0.0, 0.022, abs(dist - 3.0));
	float rings = max(ring_1 * 0.35, max(ring_2 * 0.55, ring_3 * 0.30));
	float fade = clamp(1.0 - dist / 26.0, 0.0, 1.0);
	float micro = 0.5 + 0.5 * sin(p.x * 2.1 + sin(p.y * 1.5)) * cos(p.y * 2.3 - cos(p.x * 1.8));
	vec3 dark_base = vec3(0.024, 0.024, 0.028) + vec3(0.003) * micro * fade;
	vec3 dark_lines = vec3(0.052, 0.052, 0.060) * minor_grid * 0.45 + vec3(0.095, 0.095, 0.105) * major_grid * 0.8 + vec3(0.13, 0.13, 0.145) * rings;
	vec3 bright_base = vec3(0.42, 0.43, 0.45) - vec3(0.010) * micro * fade;
	vec3 bright_lines = -vec3(0.06) * minor_grid * 0.45 - vec3(0.11) * major_grid * 0.75 - vec3(0.14) * rings;
	vec3 dark_col = dark_base + dark_lines * fade;
	vec3 bright_col = bright_base + bright_lines * fade;
	ALBEDO = mix(dark_col, bright_col, bright_mode);
	METALLIC = mix(0.10, 0.02, bright_mode);
	ROUGHNESS = mix(clamp(0.40 + 0.08 * micro - rings * 0.06, 0.28, 0.54), 0.72, bright_mode);
	SPECULAR = mix(0.42, 0.25, bright_mode);
}
"""
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = sh
	ground.material_override = _ground_mat
	add_child(ground)

	var col := GPUParticlesCollisionBox3D.new()
	col.size = Vector3(80, 1.0, 80)
	col.position = Vector3(0, -0.5, 0)
	add_child(col)

	# Quiet matte-graphite 1.8m scale figure (zero neon glow).
	_build_scale_figure(Vector3(-2.6, 0.0, -0.9))

	_cam = Camera3D.new()
	_cam.fov = 45
	add_child(_cam)
	var shaker := SwCameraShake.new()
	shaker.max_offset = 0.18
	_cam.add_child(shaker)

	_mover = Node3D.new()
	add_child(_mover)


func _build_scale_figure(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.20
	cap.height = 1.8
	body.mesh = cap
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("36373c")
	bmat.metallic = 0.15
	bmat.roughness = 0.58
	body.material_override = bmat
	body.position = Vector3(0, 0.9, 0)
	root.add_child(body)
	var base_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.34
	cyl.height = 0.05
	base_mesh.mesh = cyl
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("222328")
	base_mat.metallic = 0.35
	base_mat.roughness = 0.48
	base_mesh.material_override = base_mat
	base_mesh.position = Vector3(0, 0.025, 0)
	root.add_child(base_mesh)
	# Subtle matte-silver 1.0m elevation band (no emission).
	var tick := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.198
	ring.outer_radius = 0.208
	ring.rings = 32
	tick.mesh = ring
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("76777e")
	tmat.metallic = 0.5
	tmat.roughness = 0.35
	tick.material_override = tmat
	tick.position = Vector3(0, 1.0, 0)
	tick.scale = Vector3(1.0, 0.35, 1.0)
	root.add_child(tick)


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
uniform int mode = 0; // 0 RGB, 1 Grayscale Y, 2 Split RGB|Y, 3 Exposure false-color

vec3 exposure_ramp(float y) {
	if (y < 0.08) return mix(vec3(0.03, 0.03, 0.06), vec3(0.08, 0.14, 0.28), y / 0.08);
	if (y < 0.30) return mix(vec3(0.08, 0.14, 0.28), vec3(0.18, 0.42, 0.44), (y - 0.08) / 0.22);
	if (y < 0.60) return mix(vec3(0.18, 0.42, 0.44), vec3(0.45, 0.78, 0.36), (y - 0.30) / 0.30);
	if (y < 0.88) return mix(vec3(0.45, 0.78, 0.36), vec3(0.95, 0.76, 0.20), (y - 0.60) / 0.28);
	return mix(vec3(0.95, 0.76, 0.20), vec3(0.95, 0.22, 0.16), clamp((y - 0.88) / 0.12, 0.0, 1.0));
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	if (mode == 1) {
		COLOR = vec4(vec3(y), 1.0);
	} else if (mode == 2) {
		float line = 1.0 - step(0.0012, abs(SCREEN_UV.x - 0.5));
		vec3 split_col = SCREEN_UV.x < 0.5 ? c : vec3(y);
		COLOR = vec4(mix(split_col, vec3(0.92, 0.92, 0.94), line * 0.65), 1.0);
	} else if (mode == 3) {
		COLOR = vec4(exposure_ramp(y), 1.0);
	} else {
		COLOR = vec4(c, 1.0);
	}
}
"""
	_aov_mat = ShaderMaterial.new()
	_aov_mat.shader = sh
	_aov_rect.material = _aov_mat
	layer.add_child(_aov_rect)


func _flat_box(bg: Color, border_top: int = 0, border_bottom: int = 0, border_left: int = 0, border_right: int = 0, border_col: Color = COL_HAIRLINE, pad_h: int = 16, pad_v: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.border_width_top = border_top
	sb.border_width_bottom = border_bottom
	sb.border_width_left = border_left
	sb.border_width_right = border_right
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)

	# --- TOP 36px INSTRUMENT BAR (flush edge-to-edge, 1px bottom hairline) ---
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 36
	top_bar.add_theme_stylebox_override("panel", _flat_box(COL_BAR, 0, 1, 0, 0, COL_HAIRLINE, 20, 0))
	_hud.add_child(top_bar)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 16)
	top_bar.add_child(top_h)

	var brand := _lbl(13, COL_TEXT_PRI, false)
	brand.text = "Sparkwright"
	top_h.add_child(brand)

	var sep1 := _lbl(12, COL_TEXT_MUT, true)
	sep1.text = "/"
	top_h.add_child(sep1)

	_counter = _lbl(12, COL_TEXT_SEC, true)
	top_h.add_child(_counter)

	var spacer_l := Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(spacer_l)

	# Center Nuke-style AOV pass selector
	var aov_box := HBoxContainer.new()
	aov_box.add_theme_constant_override("separation", 4)
	top_h.add_child(aov_box)
	for i in AOV_NAMES.size():
		var b := _chrome_btn(AOV_NAMES[i], true)
		b.pressed.connect(func(): _set_aov(i))
		aov_box.add_child(b)
		_aov_buttons.append(b)

	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(spacer_r)

	# Right compact viewport controls
	_stage_btn = _chrome_btn("Dark", true)
	_stage_btn.pressed.connect(func(): _bright_stage = not _bright_stage; _apply_stage_theme())
	top_h.add_child(_stage_btn)

	_light_btn = _chrome_btn("Light: Static", true)
	_light_btn.pressed.connect(func(): _set_orbit_light(not _orbit_light))
	top_h.add_child(_light_btn)

	_speed_btn = _chrome_btn("1.00x", true)
	_speed_btn.pressed.connect(func(): _cycle_speed())
	top_h.add_child(_speed_btn)

	_qual_btn = _chrome_btn("High", true)
	_qual_btn.pressed.connect(func(): _cycle_quality())
	top_h.add_child(_qual_btn)

	_fps_lbl = _lbl(11, COL_TEXT_MUT, true)
	_fps_lbl.custom_minimum_size = Vector2(52, 0)
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_h.add_child(_fps_lbl)

	# --- RIGHT FLUSH EFFECT INDEX RAIL (quiet 172px, 1px left hairline, toggleable via I) ---
	_rail_panel = PanelContainer.new()
	_rail_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_rail_panel.offset_left = -176
	_rail_panel.offset_top = 36
	_rail_panel.offset_bottom = -40
	_rail_panel.add_theme_stylebox_override("panel", _flat_box(Color(0.043, 0.043, 0.050, 0.78), 0, 0, 1, 0, COL_HAIRLINE, 0, 8))
	_hud.add_child(_rail_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_rail_panel.add_child(scroll)

	var rlist := VBoxContainer.new()
	rlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rlist.add_theme_constant_override("separation", 1)
	scroll.add_child(rlist)

	for i in ORDER.size():
		var id_str := String(ORDER[i])
		var rb := Button.new()
		rb.text = " %02d  %s" % [i + 1, _pretty_name(id_str)]
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.flat = false
		rb.focus_mode = Control.FOCUS_NONE
		rb.custom_minimum_size = Vector2(174, 21)
		rb.add_theme_font_override("font", _font_mono)
		rb.add_theme_font_size_override("font_size", 11)
		rb.pressed.connect(func(): _auto = false; _show(i))
		rlist.add_child(rb)
		_rail_buttons.append(rb)
	_rail_panel.visible = _show_rail

	# --- BOTTOM-LEFT QUIET EFFECT CAPTION (no box, directly over calm viewport corner) ---
	var caption := VBoxContainer.new()
	caption.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	caption.offset_left = 24
	caption.offset_right = 520
	caption.offset_top = -132
	caption.offset_bottom = -56
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_constant_override("separation", 4)
	_hud.add_child(caption)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_child(title_row)

	_title = _lbl(26, COL_TEXT_PRI, false)
	title_row.add_child(_title)

	_file_lbl = _lbl(12, COL_TEXT_MUT, true)
	_file_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	title_row.add_child(_file_lbl)

	_spec_lbl = _lbl(11, COL_TEXT_SEC, true)
	caption.add_child(_spec_lbl)

	_desc = _lbl(13, Color("80808a"), false)
	_desc.custom_minimum_size = Vector2(460, 0)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(_desc)

	# --- BOTTOM 40px TIMELINE & STATUS BAR (flush edge-to-edge, 2px amber playhead) ---
	var bot_wrap := Control.new()
	bot_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_wrap.offset_top = -40
	bot_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bot_wrap)

	var bot_bar := PanelContainer.new()
	bot_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bot_bar.add_theme_stylebox_override("panel", _flat_box(COL_BAR, 1, 0, 0, 0, COL_HAIRLINE, 20, 0))
	bot_wrap.add_child(bot_bar)

	# 2px live playhead hairline sitting directly on top edge of bottom bar
	_playhead_fill = ColorRect.new()
	_playhead_fill.color = COL_ACCENT
	_playhead_fill.position = Vector2(0, 0)
	_playhead_fill.size = Vector2(0, 2)
	_playhead_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_wrap.add_child(_playhead_fill)

	var bot_h := HBoxContainer.new()
	bot_h.add_theme_constant_override("separation", 16)
	bot_bar.add_child(bot_h)

	_time_lbl = _lbl(11, COL_TEXT_PRI, true)
	_time_lbl.custom_minimum_size = Vector2(96, 0)
	bot_h.add_child(_time_lbl)

	_keys_lbl = _lbl(11, COL_TEXT_MUT, true)
	_keys_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_h.add_child(_keys_lbl)

	# Quiet inline cue indicator (6px amber square dot + mono text, zero pill!)
	var cue_box := HBoxContainer.new()
	cue_box.add_theme_constant_override("separation", 6)
	cue_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_h.add_child(cue_box)

	var dot_wrap := CenterContainer.new()
	cue_box.add_child(dot_wrap)
	_cue_dot = ColorRect.new()
	_cue_dot.color = COL_ACCENT
	_cue_dot.custom_minimum_size = Vector2(6, 6)
	_cue_dot.modulate.a = 0.0
	dot_wrap.add_child(_cue_dot)

	_cue_lbl = _lbl(11, COL_ACCENT, true)
	_cue_lbl.modulate.a = 0.0
	cue_box.add_child(_cue_lbl)

	_stats_lbl = _lbl(11, COL_TEXT_SEC, true)
	bot_h.add_child(_stats_lbl)


func _chrome_btn(label: String, mono: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_override("font", _font_mono if mono else _font_sans)
	b.add_theme_font_size_override("font_size", 11)
	var normal := _flat_box(Color(0, 0, 0, 0), 0, 0, 0, 0, Color.TRANSPARENT, 8, 0)
	var hover := _flat_box(Color(1, 1, 1, 0.05), 0, 0, 0, 0, Color.TRANSPARENT, 8, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", COL_TEXT_SEC)
	b.add_theme_color_override("font_hover_color", COL_TEXT_PRI)
	return b


func _lbl(size: int, color: Color, mono: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _font_mono if mono else _font_sans)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func _pretty_name(id: String) -> String:
	var parts := id.split("_")
	if parts.is_empty():
		return id
	parts[0] = parts[0].capitalize()
	return " ".join(parts)


func _set_aov(idx: int) -> void:
	_aov_idx = wrapi(idx, 0, AOV_NAMES.size())
	_apply_aov()


func _apply_aov() -> void:
	_aov_mat.set_shader_parameter("mode", _aov_idx)
	_aov_rect.visible = _aov_idx > 0
	for i in _aov_buttons.size():
		var active := i == _aov_idx
		var b := _aov_buttons[i]
		b.add_theme_color_override("font_color", COL_TEXT_PRI if active else COL_TEXT_MUT)
		b.add_theme_stylebox_override(
			"normal",
			_flat_box(Color(0, 0, 0, 0), 0, 2 if active else 0, 0, 0, COL_ACCENT if active else Color.TRANSPARENT, 8, 0)
		)


func _apply_stage_theme() -> void:
	if _bright_stage:
		_env.background_color = Color("adb1b8")
		_env.fog_light_color = Color("adb1b8")
		_env.ambient_light_color = Color("c8ccd4")
		_env.ambient_light_energy = 0.45
		_env.glow_hdr_threshold = 1.25
		_key_light.light_energy = 0.55
		_ground_mat.set_shader_parameter("bright_mode", 1.0)
		_title.add_theme_color_override("font_color", Color("141418"))
		_file_lbl.add_theme_color_override("font_color", Color("46464f"))
		_spec_lbl.add_theme_color_override("font_color", Color("34343c"))
		_desc.add_theme_color_override("font_color", Color("3c3c46"))
		_stage_btn.text = "Bright"
		_stage_btn.add_theme_color_override("font_color", COL_ACCENT)
	else:
		_env.background_color = Color("0a0a0c")
		_env.fog_light_color = Color("0a0a0c")
		_env.ambient_light_color = Color("1f2024")
		_env.ambient_light_energy = 0.52
		_env.glow_hdr_threshold = 0.96
		_key_light.light_energy = 0.55
		_ground_mat.set_shader_parameter("bright_mode", 0.0)
		_title.add_theme_color_override("font_color", COL_TEXT_PRI)
		_file_lbl.add_theme_color_override("font_color", COL_TEXT_MUT)
		_spec_lbl.add_theme_color_override("font_color", COL_TEXT_SEC)
		_desc.add_theme_color_override("font_color", Color("80808a"))
		_stage_btn.text = "Dark"
		_stage_btn.add_theme_color_override("font_color", COL_TEXT_SEC)


func _set_orbit_light(on: bool) -> void:
	_orbit_light = on
	_inspect_light.visible = on
	_inspect_orb.visible = on
	_light_btn.text = "Light: Orbit" if on else "Light: Static"
	_light_btn.add_theme_color_override("font_color", COL_ACCENT if on else COL_TEXT_SEC)


func _cycle_speed() -> void:
	if _speed > 0.75:
		_set_speed(0.25)
	elif _speed < 0.4:
		_set_speed(0.5)
	else:
		_set_speed(1.0)


func _cycle_quality() -> void:
	_quality = (_quality + 1) % 3
	Sparkwright.set_budget(256, _quality)
	_qual_btn.text = QUALITY_NAMES[_quality].capitalize()


func _update_rail_selection() -> void:
	for i in _rail_buttons.size():
		var active := i == _index
		var rb := _rail_buttons[i]
		rb.add_theme_color_override("font_color", COL_TEXT_PRI if active else COL_TEXT_MUT)
		rb.add_theme_color_override("font_hover_color", COL_TEXT_PRI)
		var norm := _flat_box(
			Color(1, 1, 1, 0.06) if active else Color(0, 0, 0, 0),
			0, 0, 2 if active else 0, 0,
			COL_ACCENT if active else Color.TRANSPARENT,
			10, 0
		)
		var hov := _flat_box(Color(1, 1, 1, 0.04), 0, 0, 2 if active else 0, 0, COL_ACCENT if active else Color.TRANSPARENT, 10, 0)
		rb.add_theme_stylebox_override("normal", norm)
		rb.add_theme_stylebox_override("hover", hov)
		rb.add_theme_stylebox_override("pressed", norm)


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
	_title.text = _pretty_name(String(id))
	_file_lbl.text = "%s.vfx" % id
	var parts: Array[String] = []
	if m.importance != "":
		parts.append(String(m.importance))
	parts.append("loop" if m.loop else "%.1fs" % m.duration)
	parts.append("%d layers" % m.layers)
	parts.append("r %.1fm" % m.radius)
	if m.features != "":
		parts.append(m.features)
	_spec_lbl.text = "  ·  ".join(parts)
	_desc.text = m.description
	_update_rail_selection()
	if not _manual_orbit:
		_cam_dist = clampf(m.radius * 2.0 + 2.2, 4.0, 14.0)
	_cam_target = Vector3(0.35 if _show_rail else 0.0, clampf(m.radius * 0.24, 0.35, 1.15), 0)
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
	if _orbit_light:
		var la := _clock * 1.35
		var lp := Vector3(cos(la) * 3.6, 1.65 + sin(la * 2.0) * 0.45, sin(la) * 3.6)
		_inspect_light.position = lp
		_inspect_orb.position = lp
	if id == &"laser_beam":
		var tip := Vector3(sin(_clock * 2.8) * 1.8, 0.25 + absf(cos(_clock * 1.9)) * 1.2, -4.5)
		for fx in _live:
			if is_instance_valid(fx) and fx.is_playing():
				fx.set_beam(&"core", Vector3(0, 0.9, 0.5), tip)
				fx.set_beam(&"sheath", Vector3(0, 0.9, 0.5), tip)
	if not m.loop and _clock >= _replay_at:
		_play()
	if _auto and _clock >= SLOT:
		if _tour and (_capture_single or _index == ORDER.size() - 1):
			get_tree().quit()
			return
		_show(_index + 1)
	_update_camera(delta)
	_update_spam(delta)
	_update_hud(delta, m)
	_capture(m)


func _update_camera(delta: float) -> void:
	if not _dragging and not _manual_orbit:
		_cam_yaw += delta * 0.12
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


func _update_hud(delta: float, m: Dictionary) -> void:
	_cue_fade = maxf(0.0, _cue_fade - delta)
	var ca := clampf(_cue_fade * 2.0, 0.0, 1.0)
	_cue_dot.modulate.a = ca
	_cue_lbl.modulate.a = ca
	var dur: float = maxf(float(m.duration), 0.1)
	var cur_t: float = fmod(_clock, dur) if m.loop else minf(_clock, dur)
	var vp_w := get_viewport().get_visible_rect().size.x
	_playhead_fill.size.x = vp_w * clampf(cur_t / dur, 0.0, 1.0)
	_time_lbl.text = "%.2fs / %.2fs" % [cur_t, dur]
	_fps_lbl.text = "%d fps" % Engine.get_frames_per_second()
	var tint_name: String = TINT_PRESETS[_tint_idx].name
	_keys_lbl.text = "←/→ effect   Space replay   V aov   B stage   L light   T tint:%s   A auto:%s   I rail   H hud" % [
		tint_name, "on" if _auto else "off"]
	var spam := "  ·  spam %d" % _spam_count if _spam else ""
	_stats_lbl.text = "%d live  ·  %d pooled%s" % [Sparkwright.live_count(), Sparkwright.pooled_count(), spam]


func _on_cue(_fx: Node, cue_name: StringName, _data: Dictionary) -> void:
	_cue_lbl.text = "cue %s" % cue_name
	_cue_fade = 1.2


func _set_speed(s: float) -> void:
	_speed = s
	_speed_btn.text = "%.2fx" % s
	_speed_btn.add_theme_color_override("font_color", COL_ACCENT if s < 0.99 else COL_TEXT_SEC)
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
		KEY_V:
			_set_aov(_aov_idx + 1)
		KEY_B:
			_bright_stage = not _bright_stage
			_apply_stage_theme()
		KEY_L:
			_set_orbit_light(not _orbit_light)
		KEY_I:
			_show_rail = not _show_rail
			_rail_panel.visible = _show_rail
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
			_cycle_quality()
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
	if _capture_single:
		get_tree().quit()
