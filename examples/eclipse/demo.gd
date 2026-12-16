extends Node3D
func _ready() -> void:
	$Bloom.play()
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	add_child(camera)
	camera.fov = 31
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("090816")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.035
	env.glow_intensity = 0.88
	camera.environment = env
	var output := OS.get_environment("BLOOM_FRAMES")
	if not output.is_empty():
		$Bloom.set_process(false)
		$Bloom/AnimationPlayer.pause()
		var start := clampi(OS.get_environment("BLOOM_START").to_int(),0,359)
		for frame in range(start,360):
			if OS.has_environment("BLOOM_TEST") and frame not in [58,112,155,206,274,311]:
				continue
			var time := frame/60.0
			$Bloom/AnimationPlayer.seek(time,true)
			pose(camera,time)
			await RenderingServer.frame_post_draw
			var err := get_viewport().get_texture().get_image().save_png(output+"/%03d.png"%frame)
			if err != OK:
				get_tree().quit(1)
				return
		get_tree().quit()

func _process(_delta: float) -> void:
	if $Bloom.is_processing():
		pose($Camera3D,fposmod($Bloom.get_time(),$Bloom.duration))

func pose(camera: Camera3D, t: float) -> void:
	var pitch := .58+.42* smoothstep(.8,3.8,t)-.3*smoothstep(4.,6.,t)
	camera.position = Vector3(sin(-.24*t)*cos(pitch),sin(pitch),cos(-.24*t)*cos(pitch))*(7.8+.78*smoothstep(1.,2.6,t)+2.3*smoothstep(3.8,5.5,t))
	camera.look_at(Vector3(0,.5-.38*smoothstep(1.,2.5,t),0))
