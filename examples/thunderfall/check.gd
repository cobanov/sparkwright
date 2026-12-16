extends SceneTree
## Run with a graphics device. Warm up one full loop before three measured loops.
func _initialize() -> void:
	await process_frame
	var stage=load("res://thunderfall/demo.tscn").instantiate()
	root.add_child(stage)
	stage.set_process(false)
	var valid:bool=stage.ashes.multimesh.instance_count==1300 and stage.rubble.multimesh.instance_count==61
	# Check pose timing and both feet after import, including glTF interpolation.
	valid=valid and stage.a.get_bone_count()==36 and stage.b.get_bone_count()==17
	stage.pose(1.2)
	var palm:Vector3=stage.bone(stage.a,"PalmR")
	var foot_r:Vector3=stage.bone(stage.a,"FootR")
	var foot_l:Vector3=stage.bone(stage.a,"FootL")
	var drift:=0.
	for f in range(72,240):
		stage.pose(f/60.)
		if f<=75:
			valid=valid and palm.distance_to(stage.bone(stage.a,"PalmR"))<.001
		drift=maxf(drift,foot_l.distance_to(stage.bone(stage.a,"FootL")))
		drift=maxf(drift,foot_r.distance_to(stage.bone(stage.a,"FootR")))
	print("max foot drift (m) ",drift," bones ",stage.a.get_bone_count(),"/",stage.b.get_bone_count())
	valid=valid and drift<.02
	var samples: Array[float]=[]
	var cpu: Array[float]=[]
	var previous:=Time.get_ticks_usec()
	for pass_id in 4:
		for frame in 330:
			var start:=Time.get_ticks_usec()
			stage.sample(frame/60.)
			var build:=Time.get_ticks_usec()-start
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if pass_id>0:
				samples.append((now-previous)*.001)
				cpu.append(build*.001)
			previous=now
			if frame==130:
				valid=valid and not stage.ashes.visible and stage.arcs.batch.get_surface_count()==1
			if frame==270:
				valid=valid and stage.ashes.visible and not stage.get_node("Briar").visible
	samples.sort()
	cpu.sort()
	print("size=",root.size," samples=",samples.size()," frame median/p95 ms=",samples[495],"/",samples[940]," CPU sample median/p95 ms=",cpu[495],"/",cpu[940]," over 16.67ms=",samples.size()-samples.bsearch(16.67)," valid=",valid)
	quit(0 if valid else 1)
