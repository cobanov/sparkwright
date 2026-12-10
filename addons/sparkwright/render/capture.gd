class_name SwCapture
extends Node
## Renders an effect scene in a SubViewport frame by frame and writes PNG frames,
## a labeled contact sheet and per-frame metrics. Requires a real rendering driver
## (not --headless) and the process to run with --fixed-fps for determinism.

const SHEET_COLUMNS := 6
const SHEET_CELLS := 18
const DENSE_FRAMES := 6  # first 100 ms at 60 fps
const METRIC_WIDTH := 128
const COVERAGE_THRESHOLD := 0.03


## job keys: effect (res:// path or PackedScene), out_dir, fps (60), duration (s),
## size ([w, h]), camera, background, radius (m), warmup (frames),
## save_frames (bool), sheet (bool), label (String), prewarm (s; default one loop
## for looping effects, else 0).
func render(job: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var loaded := load_effect(job.effect)
	if loaded.has("error"):
		return loaded
	var scene: PackedScene = loaded.scene
	var fx: Node = scene.instantiate()
	var fps: int = job.get("fps", 60)
	# Defaults come from the compiled effect: capture until it is finished, frame
	# its bounds.
	var duration: float = job.get("duration", _effect_duration(fx))
	var radius: float = job.get("radius", float(fx.get("bounds_radius")) if fx.get("bounds_radius") != null else 1.5)
	var size: Vector2i = _vec2i(job.get("size", [512, 512]))
	var camera: String = job.get("camera", "three_quarter")
	var background: String = job.get("background", "dark")
	var pass_mode: String = job.get("pass", "rgb")
	var out_dir: String = job.get("out_dir", "user://out")
	var save_frames: bool = job.get("save_frames", true)
	DirAccess.make_dir_recursive_absolute(out_dir)

	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var stage := SwStage.build(camera, "dark" if pass_mode == "overdraw" else background, radius, float(size.x) / size.y)
	vp.add_child(stage)
	var cam: Camera3D = stage.get_node("Camera")
	cam.current = true
	if pass_mode == "overdraw":
		# Pure black backdrop so additive overdraw increments count cleanly from 0.
		for c in stage.get_children():
			if c is MeshInstance3D or c is DirectionalLight3D:
				c.visible = false
			elif c is WorldEnvironment and c.environment:
				c.environment.background_mode = Environment.BG_COLOR
				c.environment.background_color = Color.BLACK
				c.environment.ambient_light_energy = 0.0
				c.environment.glow_enabled = false

	for i in int(job.get("warmup", 4)):
		await _next_frame()
	var baseline_full := vp.get_texture().get_image()
	var baseline := _metric_image(baseline_full)

	_make_deterministic(fx, fps)
	_solo_mute(fx, job)
	if pass_mode == "overdraw":
		_apply_overdraw_override(fx)
	if "autoplay" in fx:
		fx.autoplay = false  # played once below, with the job's params
	if "vary_seed" in fx:
		fx.vary_seed = false
	if fx is Node3D:
		var pos = job.get("position", [0, 0, 0])
		fx.position = Vector3(pos[0], pos[1], pos[2])
		fx.rotation_degrees.y = float(job.get("yaw", 0.0))
	vp.add_child(fx)
	# Looping effects are shown in their steady state: emitters run `prewarm`
	# seconds (default: one loop) before the first captured frame.
	var looping: bool = fx.get("loop") == true
	var prewarm: float = float(job.get("prewarm", fx.get("duration") if looping and fx.get("duration") != null else 0.0))
	if prewarm > 0.0:
		for p in fx.find_children("*", "GPUParticles3D", true, false):
			p.preprocess = prewarm
	if fx.has_method("play"):
		if job.has("params"):
			fx.play(job.params)
		else:
			fx.play()

	var n_frames := int(ceil(duration * fps))
	var images: Array[Image] = []
	var metrics: Array[Dictionary] = []
	var mpp := SwStage.meters_per_pixel(cam, size.y)
	var frames: Array[String] = []
	var start_pos: Vector3 = fx.position if fx is Node3D else Vector3.ZERO
	var move_to = job.get("move_to", null)
	for k in range(1, n_frames + 1):
		if move_to != null and fx is Node3D:
			# Preview choreography: carry the effect along a straight line, e.g. a projectile.
			fx.position = start_pos.lerp(Vector3(move_to[0], move_to[1], move_to[2]), float(k) / n_frames)
		await _next_frame()
		var raw_img := vp.get_texture().get_image()
		var m := _metrics(_metric_image(raw_img), baseline, mpp * float(size.x) / METRIC_WIDTH)
		m["t"] = float(k) / fps
		if loaded.has("series"):
			# Analytic estimates (SwStats) sampled at 60 Hz.
			var si := clampi(int(round(m.t * 60.0)), 0, loaded.series.size() - 1)
			m["particles_est"] = loaded.series[si].particles
			m["overdraw_est"] = loaded.series[si].overdraw
		metrics.append(m)
		var out_img := _transform_pass(raw_img, baseline_full, pass_mode)
		images.append(out_img)
		if save_frames:
			var p := out_dir.path_join("frame_%04d.png" % k)
			out_img.save_png(p)
			frames.append(p)
	var t_capture := Time.get_ticks_msec() - t0

	var result := {
		"frames": frames,
		"metrics": metrics,
		"fps": fps,
		"size": [size.x, size.y],
		"camera": camera,
		"background": background,
		"pass": pass_mode,
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"duration": duration,
		"radius": radius,
	}
	if loaded.has("stats"):
		result["stats"] = loaded.stats
	if loaded.has("warnings"):
		result["warnings"] = loaded.warnings
	if job.get("sheet", true):
		var times := sheet_times(n_frames, fps)
		var label: String = job.get("label", str(job.effect))
		var pass_tag := "" if pass_mode == "rgb" else ", %s" % pass_mode
		var sheet := await _contact_sheet(images, times, fps, "%s  |  %s, %s%s" % [label, camera, background, pass_tag])
		var sp := out_dir.path_join("sheet.png")
		sheet.save_png(sp)
		result["sheet"] = sp
	vp.queue_free()
	result["ms_capture"] = t_capture
	result["ms_total"] = Time.get_ticks_msec() - t0
	return result


## Frame indices (1-based) for the contact sheet: dense in the first 100 ms,
## then evenly spread to the end.
static func sheet_times(n_frames: int, fps: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var dense := mini(DENSE_FRAMES * fps / 60, n_frames)
	var step := maxi(1, fps / 60)
	for k in range(step, dense + 1, step):
		out.append(k)
	var rest := SHEET_CELLS - out.size()
	var start := dense
	for i in range(1, rest + 1):
		var k := start + int(round(float(n_frames - start) * i / rest))
		if k > out[out.size() - 1] and k <= n_frames:
			out.append(k)
	return out


func _next_frame() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


static func _make_deterministic(node: Node, fps: int) -> void:
	if node is GPUParticles3D:
		var p := node as GPUParticles3D
		p.use_fixed_seed = true
		p.interpolate = false
		p.fixed_fps = fps
	for c in node.get_children():
		_make_deterministic(c, fps)


## Replaces drawn layer materials with an additive flat counter shader so each
## overlapping transparent pixel adds +0.14 luminance (colorized in _transform_pass).
static func _apply_overdraw_override(node: Node) -> void:
	if node is MeshInstance3D or node is GPUParticles3D:
		var ov := ShaderMaterial.new()
		var sh := Shader.new()
		var is_particles := node is GPUParticles3D
		if is_particles:
			sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;\nvoid vertex() {\n\tmat4 bb = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);\n\tMODELVIEW_MATRIX = VIEW_MATRIX * bb * mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0), vec4(0,length(MODEL_MATRIX[1].xyz),0,0), vec4(0,0,length(MODEL_MATRIX[2].xyz),0), vec4(0,0,0,1));\n}\nvoid fragment() { ALBEDO = vec3(0.14); ALPHA = step(0.01, COLOR.a); }\n"
		else:
			sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;\nvoid fragment() { ALBEDO = vec3(0.14); ALPHA = 1.0; }\n"
		ov.shader = sh
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = ov
		elif node is GPUParticles3D:
			var gp := node as GPUParticles3D
			if gp.draw_pass_1 != null:
				gp.material_override = ov
	for c in node.get_children():
		_apply_overdraw_override(c)


## Post-processes captured frames for Nuke-style AOV diagnostic passes:
##   rgb       : unchanged
##   grayscale : Rec. 709 perceptual luminance (Riot grayscale test)
##   alpha     : matte derived from max channel delta against empty stage
##   overdraw  : false-color heatmap of stacked transparent draws
##   diff      : 3x amplified false-color difference against empty stage
static func _transform_pass(img: Image, base: Image, mode: String) -> Image:
	if mode == "rgb":
		return img
	var out := img.duplicate() as Image
	out.convert(Image.FORMAT_RGB8)
	var bimg := base.duplicate() as Image
	bimg.convert(Image.FORMAT_RGB8)
	var d := out.get_data()
	var bd := bimg.get_data()
	var n := d.size()
	match mode:
		"grayscale":
			for i in range(0, n, 3):
				var y := clampi(int(round(0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2])), 0, 255)
				d[i] = y
				d[i + 1] = y
				d[i + 2] = y
		"alpha":
			for i in range(0, n, 3):
				var m := maxi(absi(d[i] - bd[i]), maxi(absi(d[i + 1] - bd[i + 1]), absi(d[i + 2] - bd[i + 2])))
				var v := clampi(m * 2, 0, 255)
				d[i] = v
				d[i + 1] = v
				d[i + 2] = v
		"overdraw":
			for i in range(0, n, 3):
				var t := clampf(float(d[i]) / 255.0, 0.0, 1.0)
				var c := _heatmap(t)
				d[i] = c[0]
				d[i + 1] = c[1]
				d[i + 2] = c[2]
		"diff":
			for i in range(0, n, 3):
				var delta := (absi(d[i] - bd[i]) + absi(d[i + 1] - bd[i + 1]) + absi(d[i + 2] - bd[i + 2])) / 3.0
				var c := _heatmap(clampf(delta * 3.0 / 255.0, 0.0, 1.0))
				d[i] = c[0]
				d[i + 1] = c[1]
				d[i + 2] = c[2]
	out.set_data(out.get_width(), out.get_height(), false, Image.FORMAT_RGB8, d)
	return out


static func _heatmap(t: float) -> PackedByteArray:
	if t <= 0.005:
		return PackedByteArray([0, 0, 0])
	# 5-stop false-color ramp: dark blue -> cyan -> green -> yellow -> red/white.
	var r := 0.0
	var g := 0.0
	var b := 0.0
	if t < 0.25:
		var u := t / 0.25
		r = 0.0; g = u * 0.6; b = 0.4 + u * 0.6
	elif t < 0.5:
		var u := (t - 0.25) / 0.25
		r = 0.0; g = 0.6 + u * 0.4; b = 1.0 - u
	elif t < 0.75:
		var u := (t - 0.5) / 0.25
		r = u; g = 1.0; b = 0.0
	else:
		var u := (t - 0.75) / 0.25
		r = 1.0; g = 1.0 - u * 0.75; b = u * 0.4
	return PackedByteArray([clampi(int(r * 255.0), 0, 255), clampi(int(g * 255.0), 0, 255), clampi(int(b * 255.0), 0, 255)])


static func _vec2i(v) -> Vector2i:
	if v is Vector2i:
		return v
	return Vector2i(int(v[0]), int(v[1]))


static func _metric_image(img: Image) -> Image:
	var m := img.duplicate() as Image
	m.convert(Image.FORMAT_RGB8)
	while m.get_width() >= METRIC_WIDTH * 2:
		m.shrink_x2()
	if m.get_width() != METRIC_WIDTH:
		m.resize(METRIC_WIDTH, int(m.get_height() * float(METRIC_WIDTH) / m.get_width()), Image.INTERPOLATE_BILINEAR)
	return m


## Mean luminance, coverage (share of pixels that differ from the empty stage),
## and the screen-space extent of the changed region in meters at target depth.
static func _metrics(img: Image, base: Image, meters_per_px: float) -> Dictionary:
	var a := img.get_data()
	var b := base.get_data()
	var w := img.get_width()
	var h := img.get_height()
	var lum_sum := 0.0
	var delta_sum := 0.0
	var peak := 0.0
	var covered := 0
	var clipped := 0
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	var i := 0
	for y in h:
		for x in w:
			var l := (0.2126 * a[i] + 0.7152 * a[i + 1] + 0.0722 * a[i + 2]) / 255.0
			var lb := (0.2126 * b[i] + 0.7152 * b[i + 1] + 0.0722 * b[i + 2]) / 255.0
			lum_sum += l
			delta_sum += absf(l - lb)
			if l > peak:
				peak = l
			if l >= 0.98 and lb < 0.98:
				clipped += 1
			if absf(l - lb) > COVERAGE_THRESHOLD:
				covered += 1
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
			i += 3
	var n := float(w * h)
	var ext := [0.0, 0.0]
	if max_x >= 0:
		ext = [snappedf((max_x - min_x + 1) * meters_per_px, 0.01), snappedf((max_y - min_y + 1) * meters_per_px, 0.01)]
	return {
		"mean_luminance": snappedf(lum_sum / n, 0.0001),
		"peak_luminance": snappedf(peak, 0.0001),
		"coverage": snappedf(covered / n, 0.0001),
		# Mean absolute luminance change against the empty stage: how much the effect
		# shows, whether it brightens (additive) or darkens (smoke).
		"energy": snappedf(delta_sum / n, 0.0001),
		# Share of the frame the effect pushed to white (it was not white before).
		"clipped": snappedf(clipped / n, 0.0001),
		"extent_m": ext,
	}


func _contact_sheet(images: Array[Image], frames: PackedInt32Array, fps: int, title: String) -> Image:
	var thumb := 200
	var rows := int(ceil(frames.size() / float(SHEET_COLUMNS)))
	var pad := 8
	var label_h := 20
	var header_h := 30
	var w := SHEET_COLUMNS * (thumb + pad) + pad
	var h := header_h + rows * (thumb + label_h + pad) + pad
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("0c0d10")
	bg.size = Vector2(w, h)
	vp.add_child(bg)
	var head := Label.new()
	head.text = title
	head.position = Vector2(pad, 6)
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Color("e8eaef"))
	vp.add_child(head)
	for i in frames.size():
		var k := frames[i]
		var col := i % SHEET_COLUMNS
		var row := i / SHEET_COLUMNS
		var x := pad + col * (thumb + pad)
		var y := header_h + row * (thumb + label_h + pad)
		var img := images[k - 1].duplicate() as Image
		img.resize(thumb, int(thumb * float(img.get_height()) / img.get_width()), Image.INTERPOLATE_LANCZOS)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.position = Vector2(x, y)
		vp.add_child(tr)
		var lb := Label.new()
		lb.text = "%d ms  (f%d)" % [int(round(1000.0 * k / fps)), k]
		lb.position = Vector2(x + 2, y + thumb)
		lb.add_theme_font_size_override("font_size", 13)
		lb.add_theme_color_override("font_color", Color("aab0bc") if k > DENSE_FRAMES else Color("ffd27a"))
		vp.add_child(lb)
	await _next_frame()
	await _next_frame()
	var out := vp.get_texture().get_image()
	vp.queue_free()
	return out


## Loads an effect for rendering. A `.vfx` path (res:// or absolute) is compiled
## directly, so unimported or out-of-project files render too.
static func _effect_duration(fx: Node) -> float:
	if fx.get("finish_time") == null:
		return 1.0
	if fx.get("loop"):
		return float(fx.duration)
	return float(fx.finish_time) + 0.05


## Hides layers for solo/mute. Layer nodes are the effect root's direct children.
static func _solo_mute(fx: Node, job: Dictionary) -> void:
	var solo := String(job.get("solo", ""))
	var mute: Array = job.get("mute", [])
	if solo == "" and mute.is_empty():
		return
	var hidden: Array[String] = []
	for c in fx.get_children():
		if not c is Node3D:
			continue
		var n := String(c.name)
		if (solo != "" and n != solo) or n in mute:
			c.visible = false
			if c is GPUParticles3D:
				c.amount_ratio = 0.0
			hidden.append(n)
	# Drop the hidden layers' tracks so the timeline cannot show them again.
	var ap := fx.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or not ap.has_animation(&"play"):
		return
	var anim := ap.get_animation(&"play").duplicate() as Animation
	for i in range(anim.get_track_count() - 1, -1, -1):
		var path := String(anim.track_get_path(i))
		if hidden.any(func(h): return path == h or path.begins_with(h + "/") or path.begins_with(h + ":")):
			anim.remove_track(i)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"play", anim)
	ap.remove_animation_library(&"")
	ap.add_animation_library(&"", lib)


static func load_effect(effect: Variant) -> Dictionary:
	if effect is PackedScene:
		return {"scene": effect}
	var path := String(effect)
	if path.get_extension() == "vfx":
		var r := SwCompiler.load_vfx(path)
		if r.has("scene"):
			var c := SwCompiler.check_text(FileAccess.get_file_as_string(path), path)
			if c.data != null:
				var st := SwStats.analyze(c.data, 1.0 / 60.0)
				r["series"] = st.series
				st.erase("series")
				r["stats"] = st
		return r
	var scene = load(path)
	if scene == null:
		return {"error": "cannot load effect %s" % path}
	return {"scene": scene}
