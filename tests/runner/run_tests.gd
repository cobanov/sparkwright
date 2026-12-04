extends SceneTree
## Minimal test runner: loads every res://unit/**/test_*.gd, runs its test_* methods
## and exits with status 1 if anything failed.
##   godot --headless --path tests -s res://runner/run_tests.gd [-- --filter name]

func _initialize() -> void:
	# Wait one frame so the main loop (and autoloads, if any) are running.
	await process_frame
	var filter := ""
	var args := OS.get_cmdline_user_args()
	var fi := args.find("--filter")
	if fi >= 0 and fi + 1 < args.size():
		filter = args[fi + 1]
	var files := _find("res://unit")
	files.sort()
	var total := 0
	var failed := 0
	var t0 := Time.get_ticks_msec()
	var capture = load("res://runner/error_capture.gd").new()
	OS.add_logger(capture)
	for path in files:
		var script: GDScript = load(path)
		if script == null:
			print("FAIL load %s" % path)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			if filter and not (filter in path or filter in name):
				continue
			var tc: SwTestCase = script.new()
			tc._current = "%s::%s" % [path.get_file(), name]
			tc.tree = self
			tc.before_each()
			await tc.call(name)
			tc.after_each()
			for e in capture.take():
				if not tc.expected_errors.any(func(x): return x in e):
					tc.failures.append("%s: engine error: %s" % [tc._current, e])
			total += 1
			if tc.failures.is_empty():
				print("ok   ", tc._current)
			else:
				failed += 1
				for f in tc.failures:
					print("FAIL ", f)
	print("\n%d tests, %d failed (%d ms)" % [total, failed, Time.get_ticks_msec() - t0])
	quit(1 if failed > 0 or total == 0 else 0)


func _find(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		out.append_array(_find(dir_path.path_join(d)))
	return out
