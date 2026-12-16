extends SceneTree
func _initialize():
	await process_frame
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(0,3,8)
	cam.look_at(Vector3.UP)
	var spell=load("res://addons/sparkwright/forms/arcana/effect.tscn").instantiate()
	root.add_child(spell)
	spell.position=Vector3(1,0,0)
	spell.rotation.y=.35
	spell.set_process(false)
	for id in 30:
		var previous:=-1.
		for i in 181:
			var now:float=spell.motion_time(id,i/60.)
			assert(now>previous and now<=3.001)
			previous=now
		if id in spell.IMPACT:assert(is_equal_approx(spell.motion_time(id,.74),.74))
		spell.play(id)
		spell.seek(1.42)
		assert(spell.surface.get_surface_count()==1)
		assert(spell.drops.visible==(id==20))
		if id==20:
			assert(spell.drops.multimesh.instance_count==19)
		if id in [1,3,4,5,8,9,11,13,18,22,23,26,27,28]:
			assert(spell.faces.get_surface_count()==1)
			for k in spell.face_indices:
				assert(k>=0 and k<spell.pos.size())
		if id==4:assert(spell.physical.material_override==spell.liquid)
		spell._process(2.)
		assert(spell.faces.get_surface_count()==0 and not spell.drops.visible and not spell.shell.visible and not spell.plume.visible)
		for light in spell.lights:assert(not light.visible)
		assert(not spell.playing and spell.surface.get_surface_count()==0)
	spell.play(5)
	for j in 4:
		spell.seek(.74+.29*j)
		assert(spell.lights[j].visible)
		assert(is_equal_approx(spell.lights[j].position.x,(j-1.5)*1.36))
	spell.cast_light=false
	spell.seek(1.2)
	for light in spell.lights:assert(not light.visible)
	spell.looping=true
	spell.play(7)
	spell._process(4.25)
	assert(spell.playing and is_equal_approx(spell.elapsed,1.25))
	# Pooled casts must stop illuminating a level when the camera goes away.
	spell.looping=false
	spell.cast_light=true
	spell.play(2)
	spell.seek(1.2)
	assert(spell.plume.visible and spell.shell.visible and spell.lights[0].visible)
	cam.free()
	spell._process(2.)
	assert(not spell.playing and spell.surface.get_surface_count()==0)
	assert(not spell.plume.visible and not spell.shell.visible)
	for light in spell.lights:assert(not light.visible)
	print("30 standalone effects and replay passed")
	quit()
