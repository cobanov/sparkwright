extends SceneTree
# Renders a 128x128 preview of every library mesh into
# addons/sparkwright/library/meshes/previews/<id>.png and records it as the
# entry's `preview` in the manifest. Needs a real renderer (not --headless):
#   godot --path render -s res://../library/generators/gen_mesh_previews.gd
# or with an absolute path to this script.

const OUT := "res://addons/sparkwright/library/meshes/previews/"
const MANIFEST := "res://addons/sparkwright/library/manifest.json"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.09, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.37, 0.42)
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 35
	vp.add_child(cam)
	cam.position = Vector3(0, 1.4, 2.6)
	cam.look_at(Vector3.ZERO)
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.87, 0.92)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	vp.add_child(mi)

	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var n := 0
	for a in data.assets:
		if a.kind != "mesh":
			continue
		var r := SwLibrary.mesh("lib:" + a.id)
		var mesh: Mesh = r.get("resource")
		if mesh == null:
			push_error("mesh %s: %s" % [a.id, r.get("error")])
			continue
		mi.mesh = mesh
		var aabb := mesh.get_aabb()
		var s := 1.0 / maxf(aabb.get_longest_axis_size(), 0.001)
		mi.scale = Vector3.ONE * s * 1.3
		mi.position = -aabb.get_center() * s * 1.3
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = OUT + a.id + ".png"
		vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		a["preview"] = path.trim_prefix("res://")
		n += 1
	var f := FileAccess.open(MANIFEST, FileAccess.WRITE)
	f.store_string(JSON.stringify(SwLibrary.ints(data), "  ", false) + "\n")
	f.close()
	print("mesh previews: ", n)
	quit()
