extends Node3D
func _ready() -> void:
	$Ward.play()
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	add_child(camera)
	camera.fov = 31
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("050b18")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.035
	env.glow_intensity = 0.88
	camera.environment = env
	var output := OS.get_environment("WARD_FRAMES")
	if not output.is_empty():
		$Ward.set_process(false)
		$Ward/AnimationPlayer.pause()
		var start := clampi(OS.get_environment("WARD_START").to_int(),0,299)
		for frame in range(start,300):
			if OS.has_environment("WARD_TEST") and frame not in [42,105,151,155,169,187,201,222,249]:
				continue
			var time := frame/60.0
			$Ward/AnimationPlayer.seek(time,true)
			pose(camera,time)
			await RenderingServer.frame_post_draw
			var err := get_viewport().get_texture().get_image().save_png(output+"/%03d.png"%frame)
			if err != OK:
				get_tree().quit(1)
				return
		get_tree().quit()

func _process(_delta: float) -> void:
	if $Ward.is_processing():
		pose($Camera3D,$Ward/AnimationPlayer.current_animation_position)

func pose(camera: Camera3D, t: float) -> void:
	var yaw := -.92+1.12*smoothstep(0.,2.65,t)+.59*smoothstep(2.85,4.9,t)
	var distance := 4.5+.82*smoothstep(2.9,4.1,t)
	camera.position = Vector3(sin(yaw),.13*cos(t*1.3),cos(yaw))*distance
	camera.look_at(Vector3.ZERO)

# Demo space and local shield space coincide. Intersect the curved face
# z = 0.34 * (1 - x*x - y*y) before starting the contact phase.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not $Ward.is_processing():
		return
	var camera: Camera3D = $Camera3D
	var p := camera.project_ray_origin(event.position)
	var d := camera.project_ray_normal(event.position)
	var a := .34*(d.x*d.x+d.y*d.y)
	var b := d.z+.68*(p.x*d.x+p.y*d.y)
	var c := p.z-.34+.34*(p.x*p.x+p.y*p.y)
	var discriminant := b*b-4.*a*c
	if discriminant < 0. or b >= 0.:
		return
	var hit := p+d*(2.*c/(-b+sqrt(discriminant)))
	if Vector2(hit.x,hit.y).length()>1.0:
		return
	$Ward.set_param(&"hit_x",hit.x)
	$Ward.set_param(&"hit_y",hit.y)
	var times: Vector4 = $Ward/ward.material_override.get_shader_parameter("onset")
	$Ward/AnimationPlayer.seek(times.z,true)
