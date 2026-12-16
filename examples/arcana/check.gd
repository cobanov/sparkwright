extends SceneTree
func _initialize():
	await process_frame
	var scene=load("res://arcana/gallery.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var fx=scene.fx
	var hashes={}
	assert(fx.NAMES.size()==30 and fx.PALETTE.size()==30)
	for id in 30:
		for t in [0.,.35,.74,.98,1.32,1.79,2.16,2.76,2.999]:
			scene.sample(id,t)
			if t==0. or t>2.99:
				assert(fx.surface.get_surface_count()==0)
			if t==1.32:
				assert(fx.surface.get_surface_count()==1)
				assert(fx.pos.size()>20 and fx.ix.size()%3==0)
				for v in fx.pos:assert(v.is_finite())
				for k in fx.ix:assert(k>=0 and k<fx.pos.size())
				var signature=hash(fx.pos)
				assert(not hashes.has(signature))
				hashes[signature]=true
		scene.sample(id,1.32)
		assert(hashes.has(hash(fx.pos)))
		await RenderingServer.frame_post_draw
	print("distinct poses ",hashes.size())
	var times:Array[float]=[]
	for id in 30:
		var local:Array[float]=[]
		var last:=Time.get_ticks_usec()
		for i in 60:
			scene.sample(id,i*.05)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			local.append((now-last)*.001)
			last=now
		times.append_array(local)
		local.sort()
		print("%02d median %.2f p95 %.2f"%[id+1,local[30],local[56]])
	times.sort()
	print("frames=",times.size()," median=",times[900]," p95=",times[1709]," over budget=",1800-times.bsearch(16.67))
	quit()
