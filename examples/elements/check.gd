extends SceneTree
## Test pose continuity, contact and timing without recording images.
func _initialize() -> void:
	await process_frame
	var scene=load("res://elements/showcase.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var ok:=true
	for mode in 4:
		scene.sample(mode*4.)
		var ap:AnimationPlayer=scene.tracks[mode]
		ok=ok and is_equal_approx(ap.current_animation_length,4.)
		var worst:=0.
		for path in scene.paths[mode]:
			ok=ok and path[0].distance_to(path[-1])<.005
			for i in range(1,241):
				worst=maxf(worst,path[i].distance_to(path[i-1]))
		print("clip ",mode," max joint step ",worst)
		ok=ok and worst<.48
		if mode==0: ok=ok and scene.point(2,2.0).y>1.1
		if mode==2: ok=ok and minf(scene.point(2,1.55).y,scene.point(3,1.55).y)>.85
		if mode==3: ok=ok and scene.point(3,.64).y>.5 and scene.point(3,.95).y<.13
		scene.sample(mode*4.+scene.CONTACT[mode]+.08)
		ok=ok and scene.spark_count>50
		scene.fx=false
		scene.sample(mode*4.+1.6)
		ok=ok and scene.spark_count==0 and scene.water.surface.get_surface_count()==0 and scene.streams.mesh_data.get_surface_count()==0
		scene.fx=true
	for frame in [0,60,127,162,182,237]:
		scene.sample(4.+frame/60.)
		var active:bool=frame>0 and frame<237
		ok=ok and (scene.water.surface.get_surface_count()==1)==active
		if active:
			for vertex in scene.water.vertices:
				ok=ok and vertex.is_finite()
	var times:Array[float]=[]
	var water_times:Array[float]=[]
	var last:=Time.get_ticks_usec()
	for k in 2:
		for i in 960:
			scene.sample(i/60.)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if k==1: times.append((now-last)*.001)
			if k==1 and i>=240 and i<480: water_times.append(times[-1])
			last=now
	water_times.sort()
	print("water median ms=",water_times[120]," p95 ms=",water_times[227]," above 16.67ms=",240-water_times.bsearch(16.67))
	times.sort()
	print("checks=",ok," viewport=",root.size," frames=",times.size()," median ms=",times[480]," p95 ms=",times[911]," above 16.67ms=",960-times.bsearch(16.67))
	quit(0 if ok else 1)
