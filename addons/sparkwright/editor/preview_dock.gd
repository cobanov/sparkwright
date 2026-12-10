@tool
class_name SwPreviewDock
extends VBoxContainer
## Editor dock: plays a .vfx effect on the render service's stage presets, with
## scrub, loop, speed, solo and mute, a parameter panel and the lint/stats panel.
## Works without the editor too (open() it from any scene), which is how it is tested.
##
## The dock writes only what the CLI could write: parameter defaults, as a `set`
## patch on /params/<name>/default.

signal effect_opened(path: String)

const SPEEDS := [0.1, 0.25, 0.5, 1.0, 2.0]
const QUALITIES := ["High", "Medium", "Low"]
const QUALITY_VALUES := [2, 1, 0]
const POLL_INTERVAL := 0.25

var path := ""
var doc: Dictionary = {}
var fx: Node3D
var params := {}            # current preview values
var _mtime := 0
var _poll_acc := 0.0
var _playing := true
var _time := 0.0
var _duration := 1.0
var _speed := 1.0
var _quality := 2
var _seeking := false
var _hidden := {}           # layer id -> true when muted
var _solo := ""
var _orbit_active := false
var _orbit_yaw := 0.0
var _orbit_pitch := 0.0
var _orbit_dist := 0.0
var _orbit_target := Vector3(0, 0.35, 0)
var _orbit_dirty := false

var _vp: SubViewport
var _stage: Node3D
var _title: Label
var _camera: OptionButton
var _background: OptionButton
var _quality_opt: OptionButton
var _play_btn: Button
var _loop: CheckBox
var _slider: HSlider
var _time_label: Label
var _speed_opt: OptionButton
var _layers_box: VBoxContainer
var _params_grid: GridContainer
var _save_btn: Button
var _lint_list: ItemList
var _stats_label: Label
var _message: Label


func _init() -> void:
	name = "Sparkwright"
	custom_minimum_size = Vector2(280, 420)
	_build_ui()


func _build_ui() -> void:
	var head := HBoxContainer.new()
	add_child(head)
	_title = Label.new()
	_title.text = "Select a .vfx file"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	var reload := Button.new()
	reload.text = "Reload"
	reload.tooltip_text = "Recompile the effect from disk"
	reload.pressed.connect(func(): reload_effect())
	head.add_child(reload)

	var presets := HBoxContainer.new()
	add_child(presets)
	_camera = _option(SwStage.CAMERAS, presets)
	_background = _option(SwStage.BACKGROUNDS, presets)
	_quality_opt = _option(QUALITIES, presets)
	_quality_opt.tooltip_text = "Preview runtime quality level (scales particles and min_quality layers)"
	_camera.item_selected.connect(func(_i): _orbit_dirty = false; _rebuild_stage())
	_background.item_selected.connect(func(_i): _rebuild_stage())
	_quality_opt.item_selected.connect(func(i): set_quality(QUALITY_VALUES[i]))

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(256, 220)
	svc.size_flags_vertical = SIZE_EXPAND_FILL
	svc.tooltip_text = "Drag to orbit camera; scroll to zoom"
	svc.gui_input.connect(_on_viewport_input)
	add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(_vp)

	var transport := HBoxContainer.new()
	add_child(transport)
	_play_btn = Button.new()
	_play_btn.text = "Pause"
	_play_btn.pressed.connect(func(): set_playing(not _playing))
	transport.add_child(_play_btn)
	var restart := Button.new()
	restart.text = "Restart"
	restart.pressed.connect(func(): restart_effect())
	transport.add_child(restart)
	_loop = CheckBox.new()
	_loop.text = "Loop"
	_loop.button_pressed = true
	transport.add_child(_loop)
	_speed_opt = OptionButton.new()
	for s in SPEEDS:
		_speed_opt.add_item("%sx" % s)
	_speed_opt.select(SPEEDS.find(1.0))
	_speed_opt.item_selected.connect(func(i): _speed = SPEEDS[i])
	transport.add_child(_speed_opt)

	var scrub := HBoxContainer.new()
	add_child(scrub)
	_slider = HSlider.new()
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.step = 1.0 / 60.0
	_slider.value_changed.connect(_on_scrub)
	scrub.add_child(_slider)
	_time_label = Label.new()
	_time_label.custom_minimum_size.x = 90
	scrub.add_child(_time_label)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = 170
	add_child(tabs)
	var layers_scroll := ScrollContainer.new()
	layers_scroll.name = "Layers"
	tabs.add_child(layers_scroll)
	_layers_box = VBoxContainer.new()
	_layers_box.size_flags_horizontal = SIZE_EXPAND_FILL
	layers_scroll.add_child(_layers_box)

	var params_box := VBoxContainer.new()
	params_box.name = "Params"
	tabs.add_child(params_box)
	_params_grid = GridContainer.new()
	_params_grid.columns = 2
	params_box.add_child(_params_grid)
	_save_btn = Button.new()
	_save_btn.text = "Save as defaults"
	_save_btn.tooltip_text = "Write the current values to the effect's params (a /params/<name>/default patch)"
	_save_btn.pressed.connect(func(): save_param_defaults())
	params_box.add_child(_save_btn)

	var lint_box := VBoxContainer.new()
	lint_box.name = "Lint"
	tabs.add_child(lint_box)
	_lint_list = ItemList.new()
	_lint_list.size_flags_vertical = SIZE_EXPAND_FILL
	_lint_list.custom_minimum_size.y = 90
	lint_box.add_child(_lint_list)
	_stats_label = Label.new()
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lint_box.add_child(_stats_label)

	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.modulate = Color(1, 0.6, 0.5)
	add_child(_message)
	_rebuild_stage()


func _option(items: Array, parent: Control) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(o)
	return o


# ------------------------------------------------------------------ effect lifecycle

## Opens a .vfx file (res:// or absolute path).
func open(p: String) -> void:
	path = p
	_title.text = p.get_file()
	_title.tooltip_text = p
	params = {}
	_solo = ""
	_hidden = {}
	reload_effect()
	effect_opened.emit(p)


func reload_effect() -> void:
	if path == "":
		return
	_mtime = FileAccess.get_modified_time(path)
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	doc = parsed if parsed is Dictionary else {}
	_message.text = ""
	var compiled := SwCompiler.compile_text(text, path)
	var has_errors: bool = not compiled.errors.is_empty()
	_show_lint(compiled.get("diagnostics", []), not has_errors)
	if compiled.root == null:
		_message.text = "\n".join(compiled.errors)
		_clear_fx()
		return
	var ps := PackedScene.new()
	var err := ps.pack(compiled.root)
	compiled.root.free()
	if err != OK:
		_message.text = "%s: could not pack scene (%s)" % [path, error_string(err)]
		_clear_fx()
		return
	_duration = maxf(float(doc.get("duration", 1.0)), 0.05)
	_slider.max_value = _duration
	_build_layers()
	_build_params()
	_spawn(ps)
	_rebuild_stage()
	restart_effect()


func _clear_fx() -> void:
	if fx and is_instance_valid(fx):
		fx.queue_free()
	fx = null


func _spawn(scene: PackedScene) -> void:
	_clear_fx()
	fx = scene.instantiate()
	fx.set("autoplay", false)
	fx.set("vary_seed", false)
	_vp.add_child(fx)
	set_quality(_quality)


func set_quality(q: int) -> void:
	_quality = clampi(q, 0, 2)
	if fx:
		fx.set("quality", _quality)
		fx.set("amount_ratio", [0.35, 0.65, 1.0][_quality])


func _rebuild_stage() -> void:
	if _stage and is_instance_valid(_stage):
		_stage.queue_free()
	var radius := float(doc.get("bounds_radius", 1.5))
	var aspect := 1.0
	if _vp.size.y > 0:
		aspect = float(_vp.size.x) / _vp.size.y
	_stage = SwStage.build(_camera.get_item_text(_camera.selected), _background.get_item_text(_background.selected), radius, aspect)
	_vp.add_child(_stage)
	var cam := _stage.get_node("Camera") as Camera3D
	cam.current = true
	if _orbit_dirty:
		_apply_orbit(cam)
	else:
		_sync_orbit_from_camera(cam)


func _sync_orbit_from_camera(cam: Camera3D) -> void:
	_orbit_target = cam.get_meta("target", Vector3(0, 0.35, 0))
	var off := cam.position - _orbit_target
	_orbit_dist = maxf(off.length(), 0.5)
	_orbit_yaw = atan2(off.x, off.z)
	_orbit_pitch = asin(clampf(off.y / _orbit_dist, -0.99, 0.99))


func _apply_orbit(cam: Camera3D) -> void:
	var cp := cos(_orbit_pitch)
	cam.position = _orbit_target + Vector3(sin(_orbit_yaw) * cp, sin(_orbit_pitch), cos(_orbit_yaw) * cp) * _orbit_dist
	cam.look_at(_orbit_target, Vector3.UP)


func _on_viewport_input(event: InputEvent) -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	var cam := _stage.get_node_or_null("Camera") as Camera3D
	if cam == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_orbit_active = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_dist = maxf(0.5, _orbit_dist * 0.88)
			_orbit_dirty = true
			_apply_orbit(cam)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_dist = minf(60.0, _orbit_dist * 1.12)
			_orbit_dirty = true
			_apply_orbit(cam)
	elif event is InputEventMouseMotion and _orbit_active:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.01
		_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.01, -1.45, 1.45)
		_orbit_dirty = true
		_apply_orbit(cam)


func restart_effect() -> void:
	if fx == null:
		return
	_time = 0.0
	for p in _particles():
		p.preprocess = 0.0
	_apply_visibility()
	fx.call("play", params)
	_set_particle_speed(_speed if _playing else 0.0)
	_sync_slider()


func set_playing(on: bool) -> void:
	_playing = on
	_play_btn.text = "Pause" if on else "Play"
	var ap := _player()
	if ap:
		if on:
			ap.play()
		else:
			ap.pause()
	_set_particle_speed(_speed if on else 0.0)


## Shows the effect at time t (seconds): restarts it, fast-forwards particles with
## `preprocess` and seeks the timeline, then holds the frame while paused.
func seek(t: float) -> void:
	if fx == null:
		return
	t = clampf(t, 0.0, _duration)
	fx.call("play", params)
	var ap := _player()
	if ap and ap.has_animation(&"play"):
		ap.seek(t, true)
	for p in _particles():
		var start := _layer_start(String(p.name))
		var run := t - start
		p.preprocess = maxf(run, 0.0)
		if run > 0.0:
			p.restart(true)
			p.emitting = true
		p.preprocess = 0.0 if run <= 0.0 else p.preprocess
	_time = t
	if not _playing and ap:
		ap.pause()
	_set_particle_speed(_speed if _playing else 0.0)
	_apply_visibility()
	_sync_slider()


func _process(delta: float) -> void:
	_poll_acc += delta
	if path != "" and _poll_acc >= POLL_INTERVAL:
		_poll_acc = 0.0
		if FileAccess.get_modified_time(path) != _mtime:
			reload_effect()  # the file changed on disk (an agent patched it)
	if fx == null or not _playing:
		return
	var ap := _player()
	if ap:
		ap.speed_scale = _speed
	_time += delta * _speed
	if _time >= _duration:
		if _loop.button_pressed or bool(doc.get("loop", false)):
			if bool(doc.get("loop", false)):
				_time = fmod(_time, _duration)
			else:
				restart_effect()
				return
		else:
			_time = _duration
			set_playing(false)
	_sync_slider()


func _sync_slider() -> void:
	_seeking = true
	_slider.value = _time
	_seeking = false
	_time_label.text = "%.2f / %.2f s" % [_time, _duration]


func _on_scrub(v: float) -> void:
	if _seeking:
		return
	if _playing:
		set_playing(false)
	seek(v)


func _player() -> AnimationPlayer:
	return fx.get_node_or_null("AnimationPlayer") as AnimationPlayer if fx else null


func _particles() -> Array:
	return fx.find_children("*", "GPUParticles3D", true, false) if fx else []


func _set_particle_speed(s: float) -> void:
	for p in _particles():
		p.speed_scale = s


func _layer_start(id: String) -> float:
	for l in doc.get("layers", []):
		if l is Dictionary and String(l.get("id", "")) == id:
			return float(l.get("start", 0.0))
	return 0.0


# ------------------------------------------------------------------ layers: solo / mute

func _build_layers() -> void:
	for c in _layers_box.get_children():
		c.queue_free()
	for l in doc.get("layers", []):
		if not l is Dictionary:
			continue
		var id := String(l.get("id", ""))
		var row := HBoxContainer.new()
		_layers_box.add_child(row)
		var vis := CheckBox.new()
		vis.text = "%s  (%s)" % [id, l.get("type", "?")]
		vis.button_pressed = not _hidden.get(id, false)
		vis.size_flags_horizontal = SIZE_EXPAND_FILL
		vis.tooltip_text = "Mute or unmute this layer"
		vis.toggled.connect(func(on): set_layer_muted(id, not on))
		row.add_child(vis)
		var solo := Button.new()
		solo.text = "S"
		solo.toggle_mode = true
		solo.tooltip_text = "Solo: show only this layer"
		solo.button_pressed = _solo == id
		solo.toggled.connect(func(on): set_solo(id if on else ""))
		row.add_child(solo)


func set_layer_muted(id: String, muted: bool) -> void:
	_hidden[id] = muted
	_apply_visibility()


func set_solo(id: String) -> void:
	_solo = id
	for row in _layers_box.get_children():
		var b := row.get_child(1) as Button
		if b:
			b.set_pressed_no_signal(row.get_child(0).text.begins_with(id + "  ") and id != "")
	_apply_visibility()


func _apply_visibility() -> void:
	if fx == null:
		return
	for c in fx.get_children():
		if c is Node3D:
			var id := String(c.name)
			var show: bool = not _hidden.get(id, false) and (_solo == "" or _solo == id)
			_set_shown(c, show)


## Not through `visible`: the timeline owns it for layers with a start time.
## Render layers 0 hide geometry from every camera; a light with an empty cull
## mask lights nothing. Recursive, since mesh layers are a pivot holding the mesh.
func _set_shown(n: Node, show: bool) -> void:
	if n is Light3D:
		(n as Light3D).light_cull_mask = 0xFFFFF if show else 0
	elif n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 if show else 0
	for c in n.get_children():
		_set_shown(c, show)


# ------------------------------------------------------------------ parameters

func _build_params() -> void:
	for c in _params_grid.get_children():
		c.queue_free()
	var specs: Dictionary = doc.get("params", {})
	_save_btn.disabled = specs.is_empty()
	for k in specs:
		var spec: Dictionary = specs[k]
		var label := Label.new()
		label.text = k
		label.tooltip_text = String(spec.get("description", ""))
		_params_grid.add_child(label)
		if spec.get("type") == "color":
			var pick := ColorPickerButton.new()
			pick.color = Color.html(String(params.get(k, spec.default)))
			pick.custom_minimum_size = Vector2(80, 24)
			pick.color_changed.connect(func(c): set_param(k, "#" + c.to_html(false)))
			_params_grid.add_child(pick)
		else:
			var spin := SpinBox.new()
			spin.min_value = float(spec.get("min", -1000.0))
			spin.max_value = float(spec.get("max", 1000.0))
			spin.step = 0.05
			spin.value = float(params.get(k, spec.default))
			spin.value_changed.connect(func(v): set_param(k, v))
			_params_grid.add_child(spin)


func set_param(k: String, v: Variant) -> void:
	params[k] = v
	if fx:
		fx.call("set_param", StringName(k), Color.html(v) if v is String else v)


## Writes the current preview values as the params' defaults. Same operation as
## `sparkwright patch --ops '[{"op":"set","path":"/params/<k>/default","value":...}]'`.
func save_param_defaults() -> Dictionary:
	if path == "" or params.is_empty():
		return {"ok": false, "error": "nothing to save"}
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		return {"ok": false, "error": "the file is not valid JSON"}
	for k in params:
		if data.get("params", {}).has(k):
			data.params[k].default = params[k]
	var out := JSON.stringify(SwLibrary.ints(data), "  ", false) + "\n"
	var checked := SwCompiler.check_text(out, path)
	var errors: Array = checked.get("diagnostics", []).filter(func(d): return d.severity == "error")
	if not errors.is_empty():
		_message.text = "not saved: " + String(errors[0].message)
		return {"ok": false, "error": errors[0].message}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(out)
	f.close()
	params = {}
	reload_effect()
	return {"ok": true}


# ------------------------------------------------------------------ lint and stats

func _show_lint(diags: Array, valid: bool = true) -> void:
	_lint_list.clear()
	if diags.is_empty():
		_lint_list.add_item("No problems")
	for d in diags:
		var line := "%s  %s" % [d.get("severity", ""), d.get("message", "")]
		if d.get("fix", "") != "":
			line += "\n    fix: " + String(d.fix)
		var i := _lint_list.add_item(line)
		_lint_list.set_item_custom_fg_color(i, Color(1, 0.45, 0.4) if d.get("severity") == "error" else Color(1, 0.8, 0.4))
	if not valid or doc.is_empty() or not doc.has("duration") or not doc.has("layers"):
		_stats_label.text = ""
		return
	var s := SwStats.analyze(doc)
	_stats_label.text = "%d emitters, %d meshes, %d lights, %d draw calls\npeak %d particles at %.2f s, overdraw ~%.1f" % [
		s.emitters, s.meshes, s.lights, s.draw_calls, s.peak_particles, s.peak_time, s.peak_overdraw]
