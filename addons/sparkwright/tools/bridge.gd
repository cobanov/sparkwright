extends SceneTree
## Headless bridge used by the CLI: runs the addon's compiler (the only
## implementation, ADR 0003) and prints one JSON result line.
##
##   godot --headless --path <project> -s res://addons/sparkwright/tools/bridge.gd -- <cmd> <file>
##
## Commands:
##   check FILE    migrate + schema + lint; {"diagnostics": [...], "format": N}
##   compile FILE  check, then build the scene; adds {"nodes": N, "warnings": [...]}
##   stats FILE    {"stats": {...}} from SwStats (includes the time series)
##   migrate FILE  {"document": {...}, "from": N, "to": N} (does not write the file)
##   stack OUT A B...  stacks PNG images vertically into OUT (before/after sheets)
##   compare A B [DIFF_OUT]  color comparison of two images (golden tests):
##                 {"rmse": RGB RMSE 0-1, "changed": fraction of pixels whose
##                 color channel differs by more than 0.1, "max_tile": largest mean
##                 color difference over an 8x8 block, "size_match": bool}
## Output: a line "SPARKWRIGHT_JSON <json>". Exit code 0 even when the effect has
## errors (they are data); 2 for bad usage.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		_emit({"error": "usage: <check|compile|stats|migrate> FILE"})
		quit(2)
		return
	var cmd := args[0]
	if cmd == "compare":
		_emit(_compare(args[1], args[2], args[3] if args.size() > 3 else ""))
		quit(0)
		return
	if cmd == "stack":
		_emit(_stack(args[1], args.slice(2)))
		quit(0)
		return
	var path := args[1]
	if not FileAccess.file_exists(path):
		_emit({"error": "file not found: %s" % path})
		quit(2)
		return
	var text := FileAccess.get_file_as_string(path)
	var c := SwCompiler.check_text(text, path)
	var out := {"diagnostics": c.diagnostics}
	match cmd:
		"check":
			pass
		"compile":
			if c.errors.is_empty():
				var r := SwCompiler.compile_text(text, path)
				out.diagnostics = r.diagnostics
				if r.root:
					out.nodes = _count(r.root)
					r.root.free()
				for e in r.errors:
					if not c.errors.has(e):
						out.diagnostics.append({"severity": "error", "pointer": "", "keyword": "compile", "message": e})
		"stats":
			if c.data != null and c.errors.is_empty():
				out.stats = SwStats.analyze(c.data)
		"migrate":
			var raw = JSON.parse_string(text)
			if raw is Dictionary:
				var m := SwMigrations.migrate(raw)
				out.from = raw.get("format")
				out.to = SwMigrations.CURRENT
				if m.errors.is_empty():
					out.document = m.data
		_:
			_emit({"error": "unknown command '%s'" % cmd})
			quit(2)
			return
	_emit(out)
	quit(0)


func _stack(out_path: String, inputs: PackedStringArray) -> Dictionary:
	var imgs: Array[Image] = []
	var w := 0
	var h := 0
	for p in inputs:
		var img := Image.load_from_file(p)
		if img == null:
			return {"error": "cannot read %s" % p}
		img.convert(Image.FORMAT_RGBA8)
		imgs.append(img)
		w = maxi(w, img.get_width())
		h += img.get_height()
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var y := 0
	for img in imgs:
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, y))
		y += img.get_height()
	var err := out.save_png(out_path)
	if err != OK:
		return {"error": "cannot write %s" % out_path}
	return {"path": out_path}


func _compare(a_path: String, b_path: String, diff_path: String) -> Dictionary:
	var a := Image.load_from_file(a_path)
	var b := Image.load_from_file(b_path)
	if a == null or b == null:
		return {"error": "cannot read %s" % (a_path if a == null else b_path)}
	if a.get_size() != b.get_size():
		return {"size_match": false, "rmse": 1.0, "changed": 1.0, "a_size": [a.get_width(), a.get_height()], "b_size": [b.get_width(), b.get_height()]}
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var diff: Image = null
	if diff_path != "":
		diff = Image.create_empty(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8)
	var sum := 0.0
	var changed := 0
	var n := a.get_width() * a.get_height()
	# Mean color difference per TILE x TILE block. Whole-image averages hide a
	# change confined to a small effect (a recolored spark is 0.02% of a sheet);
	# a block average still catches it while averaging out per-pixel noise.
	const TILE := 8
	var tiles_x := ceili(a.get_width() / float(TILE))
	var tile_sum := PackedFloat32Array()
	tile_sum.resize(tiles_x * ceili(a.get_height() / float(TILE)))
	for y in a.get_height():
		for x in a.get_width():
			# Compare color, not luminance: a hue shift at equal brightness is a
			# regression too. rmse is over the three channels; a pixel counts as
			# changed when any channel moves by more than 0.1.
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var dr := ca.r - cb.r
			var dg := ca.g - cb.g
			var db := ca.b - cb.b
			sum += (dr * dr + dg * dg + db * db) / 3.0
			var d := maxf(absf(dr), maxf(absf(dg), absf(db)))
			tile_sum[(y / TILE) * tiles_x + x / TILE] += (absf(dr) + absf(dg) + absf(db)) / 3.0
			if d > 0.1:
				changed += 1
			if diff:
				var lb := cb.get_luminance()
				diff.set_pixel(x, y, Color(minf(d * 4.0, 1.0), lb * 0.3, lb * 0.3))
	if diff:
		diff.save_png(diff_path)
	var max_tile := 0.0
	for s in tile_sum:
		max_tile = maxf(max_tile, s / float(TILE * TILE))
	return {"size_match": true, "rmse": snappedf(sqrt(sum / n), 0.00001), "changed": snappedf(float(changed) / n, 0.00001),
		"max_tile": snappedf(max_tile, 0.00001)}


func _count(n: Node) -> int:
	var k := 1
	for c in n.get_children():
		k += _count(c)
	return k


func _emit(d: Dictionary) -> void:
	print("SPARKWRIGHT_JSON ", JSON.stringify(d))
