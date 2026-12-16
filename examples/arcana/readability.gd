extends SceneTree
## Render the same instant in color and greyscale with four competing casts.
func _initialize():
	await process_frame
	var gallery=load("res://arcana/gallery.tscn").instantiate()
	root.add_child(gallery)
	gallery.set_process(false)
	gallery.title.hide()
	var camera:Camera3D=gallery.cam
	var actors:=[gallery.fx]
	for pos in [Vector3(-3,0,-2),Vector3(3,0,-2),Vector3(-3,0,2),Vector3(3,0,2)]:
		var cast=gallery.Spells.new()
		gallery.add_child(cast)
		cast.position=pos
		actors.append(cast)
	var folder:=OS.get_environment("ARCANA_REVIEW_OUT")
	if folder.is_empty():folder="user://"
	var ids:=[12,1,5,8,27]
	for step in 3:
		var t:float=[.59,.97,1.58][step]
		gallery.sample(ids[0],t)
		camera.position=Vector3(3,11,10)
		camera.look_at(Vector3.UP*.67)
		camera.fov=39.
		for i in actors.size():
			actors[i].draw_spell(ids[i],t,camera)
		for frame in 3:await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		for mode in ["color","grey"]:
			if mode=="grey":shot.convert(Image.FORMAT_L8)
			if shot.save_png(folder.path_join("overlap-%d-%s.png"%[step,mode]))!=OK:
				quit(1)
				return
	quit()
