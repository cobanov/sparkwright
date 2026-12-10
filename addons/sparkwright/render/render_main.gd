extends Node
## Render service entry point. Runs inside any Godot project that has the addon:
##
##   godot --path <project> --fixed-fps 60 res://addons/sparkwright/render/render_main.tscn -- <mode>
##
## Modes:
##   --effect E --out DIR [options]   render one job (options: see render_job.gd)
##   --job FILE.json                  render one job or an array of jobs from a file
##   --serve [PORT]                   daemon: newline-delimited JSON over TCP on
##                                    127.0.0.1 (default port 47800)
##   --expect-driver vulkan|metal|opengl3   exit 3 if the renderer fell back
##
## Daemon protocol, one JSON object per line each way:
##   -> {"id": 1, "job": {...}}        <- {"id": 1, "result": {...}}
##   -> {"id": 2, "cmd": "ping"}       <- {"id": 2, "result": {"ok": true, ...}}
##   -> {"id": 3, "cmd": "quit"}       <- {"id": 3, "result": {"ok": true}} and exit
## A non-headless window is required (the dummy renderer of --headless draws nothing);
## the window is kept tiny and the work happens in SubViewports.

const DEFAULT_PORT := 47800

var _args := {}
var _server: TCPServer
var _token := ""
var _peers: Array[Dictionary] = []
var _busy := false
var _queue: Array = []
var _cap: SwCapture


func _ready() -> void:
	_args = _parse(OS.get_cmdline_user_args())
	_cap = SwCapture.new()
	add_child(_cap)
	if _args.has("serve"):
		_serve()
		return
	var jobs := []
	if _args.has("job"):
		var j = JSON.parse_string(FileAccess.get_file_as_string(_args.job))
		jobs = j if j is Array else [j]
	elif _args.has("effect"):
		jobs = [_args]
	else:
		printerr("usage: -- --effect FILE --out DIR [options] | --job FILE.json | --serve [PORT]")
		get_tree().quit(2)
		return
	var code := 0
	for j in jobs:
		var res := await run_job(j)
		if res.has("error"):
			printerr("error: ", res.error)
			code = 1
		elif _args.has("expect-driver") and res.get("rendering_driver") != _args["expect-driver"]:
			# Godot silently falls back from Vulkan to OpenGL when no device is found.
			printerr("expected rendering driver %s, got %s" % [_args["expect-driver"], res.get("rendering_driver")])
			code = 3
	get_tree().quit(code)


## Renders one job dictionary; writes result.json next to the frames.
func run_job(raw: Dictionary) -> Dictionary:
	var n := SwRenderJob.normalize(raw)
	if n.has("error"):
		return n
	var job: Dictionary = n.job
	var res: Dictionary = await _cap.render(job)
	DirAccess.make_dir_recursive_absolute(job.out_dir)
	var out_json := String(job.out_dir).path_join("result.json")
	res["result_json"] = out_json
	var f := FileAccess.open(out_json, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(res, "  "))
		f.close()
	print("SPARKWRIGHT_RESULT_JSON ", JSON.stringify({
		"result_json": out_json, "ms_total": res.get("ms_total", -1),
		"driver": res.get("rendering_driver"), "method": res.get("rendering_method"), "adapter": res.get("adapter"),
	}))
	print("SPARKWRIGHT_RESULT ", out_json, " ms_total=", res.get("ms_total", -1),
		" driver=", res.get("rendering_driver"), " method=", res.get("rendering_method"), " adapter=", res.get("adapter"))
	return res


func _serve() -> void:
	var port := DEFAULT_PORT
	if _args.serve is String and String(_args.serve).is_valid_int():
		port = int(_args.serve)
	_token = String(_args.get("token", OS.get_environment("SPARKWRIGHT_DAEMON_TOKEN")))
	_server = TCPServer.new()
	var err := _server.listen(port, "127.0.0.1")
	if err != OK:
		printerr("cannot listen on 127.0.0.1:%d (%s)" % [port, error_string(err)])
		get_tree().quit(4)
		return
	print("SPARKWRIGHT_DAEMON listening 127.0.0.1:%d pid=%d" % [port, OS.get_process_id()])


func _process(_delta: float) -> void:
	if _server == null:
		return
	while _server.is_connection_available():
		var peer := _server.take_connection()
		_peers.append({"peer": peer, "buf": PackedByteArray()})
	for p in _peers.duplicate():
		var peer: StreamPeerTCP = p.peer
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			_peers.erase(p)
			continue
		var avail := peer.get_available_bytes()
		if avail > 0:
			var got := peer.get_data(avail)
			if got[0] == OK:
				p.buf.append_array(got[1])
			var text: String = p.buf.get_string_from_utf8()
			var nl := text.find("\n")
			while nl >= 0:
				var line := text.substr(0, nl).strip_edges()
				text = text.substr(nl + 1)
				if line != "":
					_queue.append({"peer": peer, "line": line})
				nl = text.find("\n")
			p.buf = text.to_utf8_buffer()
	if not _busy and not _queue.is_empty():
		_handle(_queue.pop_front())


func _handle(item: Dictionary) -> void:
	_busy = true
	var req = JSON.parse_string(item.line)
	var reply := {}
	if not req is Dictionary:
		reply = {"id": null, "result": {"error": "request is not a JSON object"}}
	else:
		var rid = req.get("id")
		# JSON numbers parse as float; echo integral ids back as integers.
		reply.id = int(rid) if rid is float and rid == floorf(rid) else rid
		var cmd := String(req.get("cmd", "render"))
		if _token != "" and String(req.get("token", "")) != _token:
			reply.result = {"error": "unauthorized: invalid daemon token"}
		else:
			match cmd:
				"ping":
					reply.result = {"ok": true, "pid": OS.get_process_id(), "godot": Engine.get_version_info().string,
						"driver": RenderingServer.get_current_rendering_driver_name(),
						"method": RenderingServer.get_current_rendering_method()}
				"quit":
					reply.result = {"ok": true}
				"render":
					if not req.get("job") is Dictionary:
						reply.result = {"error": "missing job object"}
					else:
						reply.result = await run_job(req.job)
				_:
					reply.result = {"error": "unknown cmd '%s'" % cmd}
	var peer: StreamPeerTCP = item.peer
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		peer.put_data((JSON.stringify(reply) + "\n").to_utf8_buffer())
	_busy = false
	if req is Dictionary and req.get("cmd") == "quit":
		get_tree().quit(0)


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
