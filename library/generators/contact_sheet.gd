extends SceneTree
# Builds a contact sheet of every PNG in a folder, composited over a dark
# checker so alpha is visible. Usage:
#   godot --headless -s library/generators/contact_sheet.gd -- DIR OUT.png [CELL]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	var out: String = args[1]
	var cell: int = int(args[2]) if args.size() > 2 else 128
	var files: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png"):
			files.append(f)
	files.sort()
	var cols := 8
	var rows := ceili(files.size() / float(cols))
	var sheet := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	for i in files.size():
		var img := Image.load_from_file(dir.path_join(files[i]))
		img.convert(Image.FORMAT_RGBA8)
		img.resize(cell - 4, cell - 4, Image.INTERPOLATE_BILINEAR)
		var ox := (i % cols) * cell + 2
		var oy := (i / cols) * cell + 2
		for y in img.get_height():
			for x in img.get_width():
				var bg := 0.12 if ((x / 8 + y / 8) % 2 == 0) else 0.18
				var c := img.get_pixel(x, y)
				var v := Color(lerpf(bg, c.r, c.a), lerpf(bg, c.g, c.a), lerpf(bg, c.b, c.a), 1.0)
				sheet.set_pixel(ox + x, oy + y, v)
	sheet.save_png(out)
	print("contact sheet: ", files.size(), " images -> ", out)
	quit()
