extends Node
## One-shot entry point:
##   godot --path render --fixed-fps 60 -- --effect res://... --out /abs/dir [options]
## Options: --camera, --background, --duration, --size WxH, --radius, --fps,
##          --no-frames, --label, --job file.json (all options as JSON).

func _ready() -> void:
	var args := _parse(OS.get_cmdline_user_args())
	if args.has("job"):
		var j = JSON.parse_string(FileAccess.get_file_as_string(args.job))
		if j is Dictionary:
			args.merge(j, true)
	if not args.has("effect"):
		printerr("usage: -- --effect res://path.tscn --out DIR [--camera ...]")
		get_tree().quit(2)
		return
	var job := {
		"effect": args.effect,
		"out_dir": args.get("out", "user://out"),
		"fps": int(args.get("fps", 60)),
		"duration": float(args.get("duration", 1.0)),
		"camera": args.get("camera", "three_quarter"),
		"background": args.get("background", "dark"),
		"radius": float(args.get("radius", 1.5)),
		"save_frames": not args.has("no-frames"),
		"label": args.get("label", String(args.effect).get_file()),
		"yaw": float(args.get("yaw", 0.0)),
	}
	if args.has("position"):
		job["position"] = Array(String(args.position).split(",")).map(func(v): return float(v))
	if args.has("move-to"):
		job["move_to"] = Array(String(args["move-to"]).split(",")).map(func(v): return float(v))
	if args.has("params"):
		var pj = JSON.parse_string(String(args.params))
		if pj is Dictionary:
			job["params"] = pj
	if args.has("size"):
		var s := String(args.size).split("x")
		job["size"] = [int(s[0]), int(s[1])]
	var cap := SwCapture.new()
	add_child(cap)
	var res: Dictionary = await cap.render(job)
	var out_json := String(job.out_dir).path_join("result.json")
	var f := FileAccess.open(out_json, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("SPARKWRIGHT_RESULT ", out_json, " ms_total=", res.get("ms_total", -1),
		" driver=", res.get("rendering_driver"), " method=", res.get("rendering_method"), " adapter=", res.get("adapter"))
	# Fail loudly instead of rendering on a fallback driver (Godot silently falls
	# back from Vulkan to OpenGL when no Vulkan device is found).
	if args.has("expect-driver") and res.get("rendering_driver") != args["expect-driver"]:
		printerr("expected rendering driver %s, got %s" % [args["expect-driver"], res.get("rendering_driver")])
		get_tree().quit(3)
		return
	get_tree().quit(0 if not res.has("error") else 1)


static func _parse(argv: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < argv.size():
		var a := argv[i]
		if a.begins_with("--"):
			var key := a.substr(2)
			if i + 1 < argv.size() and not argv[i + 1].begins_with("--"):
				out[key] = argv[i + 1]
				i += 1
			else:
				out[key] = true
		i += 1
	return out
