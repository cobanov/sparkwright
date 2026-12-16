extends SceneTree
## godot --path examples --resolution 1920x1080 --disable-vsync -s res://guard/bench_forms.gd
## Fixed arena, synchronized active effects. No video capture or disk IO in the sample.
const SETS := [[0,"ward"],[1,"ward"],[8,"ward"],[24,"ward"],[1,"bloom"],[8,"bloom"],[8,"lite"]]
const WARMUP := 60
const SAMPLES := 240
const WARD := preload("res://addons/sparkwright/forms/prism_ward.vfx")
const BLOOM := preload("res://addons/sparkwright/forms/eclipse_bloom.vfx")

func _initialize() -> void:
	await process_frame
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var arena=load("res://guard/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.step_scene(0.0,1.0/60.0)
	arena.ward.hide()
	arena.beam.hide()
	var vp:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	print("viewport ",root.size," MSAA ",root.msaa_3d," vsync ",DisplayServer.window_get_vsync_mode())
	# Benchmark-only variant. Keep all petals, sample each surface less densely.
	var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/sparkwright/forms/eclipse_bloom.vfx"))
	doc.layers[0].segments=8
	var compiled:=SwCompiler.compile(doc)
	var lite:=PackedScene.new()
	if compiled.root==null or lite.pack(compiled.root)!=OK:
		push_error("Could not compile reduced geometry")
		quit(1)
		return
	compiled.root.free()
	print("fields: pass, kind, count, [median,p95] for frame ms, GPU ms (zero if unavailable), CPU render ms, draws, primitives")
	var order:=SETS.duplicate()
	for rep in 3:
		for pair in order:
			var count:int=pair[0]
			var actors: Array[SwEffect]=[]
			var players: Array[AnimationPlayer]=[]
			var bloom:bool=pair[1]!="ward"
			var scene:PackedScene=lite if pair[1]=="lite" else (BLOOM if bloom else WARD)
			for i in count:
				var fx:SwEffect=scene.instantiate()
				arena.add_child(fx)
				fx.play()
				fx.set_process(false)
				var ap:AnimationPlayer=fx.get_node("AnimationPlayer")
				ap.pause()
				players.append(ap)
				actors.append(fx)
				var col:=i%4
				var row:=int(i/4)%2
				fx.position=Vector3(-2.22,1.22,0) if count==1 else Vector3((col-1.5)*1.95,1.22,(row-.5)*2.15)
				if bloom:
					fx.scale=Vector3.ONE*.64
				else:
					fx.rotation.y=PI/2.
					fx.scale=Vector3.ONE*1.16
					fx.get_node("ward").set_instance_shader_parameter("hold_guard",1.)
					fx.get_node("ward").set_instance_shader_parameter("sw_alpha",.66)
			var data:=[[],[],[],[],[]]
			var last:=Time.get_ticks_usec()
			for frame in WARMUP+SAMPLES:
				var t:=float(frame%60)/60.
				for ap in players:
					ap.seek(2.35+t if bloom else 2.5+t,true)
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec()
				if frame>=WARMUP:
					data[0].append((now-last)*.001)
					data[1].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
					data[2].append(RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu())
					data[3].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					data[4].append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
				last=now
			var stats:=[rep,pair[1],count]
			for s in data:
				s.sort()
				stats.append([s[SAMPLES/2],s[227]])
			print("BENCH ",JSON.stringify(stats))
			for fx in actors:
				fx.free()
		order.reverse()
	quit()
