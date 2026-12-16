@tool
class_name SwCompiler
extends RefCounted
## The only compiler (ADR 0003). Pipeline: parse → migrate → schema validate →
## semantic lint → resolve references and parameters → build nodes → timeline.
## A compile is a pure function of the file, the library and the engine version.

## Bump when compiled output changes, so the editor reimports effects.
const VERSION := 7
const Phases := preload("res://addons/sparkwright/compiler/phases.gd")
const SCHEMA_PATH := "res://addons/sparkwright/spec/effect-0.schema.json"
const EFFECT_SCRIPT := "res://addons/sparkwright/runtime/sw_effect.gd"

static var _validator: SwSchemaValidator


static func validator() -> SwSchemaValidator:
	if _validator == null:
		var schema = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
		_validator = SwSchemaValidator.new(schema)
	return _validator


## Parse + migrate + validate + lint, without building nodes.
## Returns {"data", "errors": Array[String], "diagnostics": Array[Dictionary]}.
## diagnostics: schema errors ({pointer, keyword, message, severity: "error"}) and
## lint results ({severity, layer, pointer, message, fix}).
static func check_text(text: String, source_path: String = "") -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		# JSON.get_error_line() is 0-based (checked on 4.7.2); report 1-based lines.
		var msg := "%s:%d: %s" % [source_path, json.get_error_line() + 1, json.get_error_message()]
		return {"data": null, "errors": [msg], "diagnostics": [{"severity": "error", "pointer": "", "keyword": "syntax", "message": msg}]}
	return check(json.data, source_path)


static func check(data: Variant, source_path: String = "") -> Dictionary:
	var diags: Array[Dictionary] = []
	if typeof(data) != TYPE_DICTIONARY:
		diags.append({"severity": "error", "pointer": "", "keyword": "type", "message": "top level must be an object"})
		return _finish(null, diags, source_path)
	var mig := SwMigrations.migrate(data)
	for e in mig.errors:
		diags.append({"severity": "error", "pointer": "/format", "keyword": "format", "message": e})
	if not mig.errors.is_empty():
		return _finish(null, diags, source_path)
	var doc: Dictionary = mig.data
	for e in validator().validate(doc):
		e["severity"] = "error"
		diags.append(e)
	if diags.is_empty():
		var spans := Phases.resolve(doc, diags)
		if not diags.is_empty():
			return _finish(doc, diags, source_path)
		for d in SwLint.run(Phases.schedule(doc, spans), source_path):
			d["keyword"] = "lint"
			diags.append(d)
	return _finish(doc, diags, source_path)


static func _finish(doc: Variant, diags: Array[Dictionary], source_path: String) -> Dictionary:
	var errors: Array[String] = []
	for d in diags:
		if d.severity == "error":
			errors.append(format_diagnostic(d, source_path))
	return {"data": doc, "errors": errors, "diagnostics": diags}


static func format_diagnostic(d: Dictionary, source_path: String = "") -> String:
	var where := source_path
	if d.get("pointer", ""):
		where += ("#" if where else "") + d.pointer
	var s := "%s: %s" % [where, d.message] if where else String(d.message)
	if d.get("fix", ""):
		s += " — fix: " + d.fix
	return s


## Returns {"root": Node or null, "errors", "warnings", "diagnostics"}.
static func compile_text(text: String, source_path: String = "") -> Dictionary:
	var c := check_text(text, source_path)
	return _build(c, source_path)


static func compile(data: Variant, source_path: String = "") -> Dictionary:
	return _build(check(data, source_path), source_path)


static func _build(c: Dictionary, source_path: String) -> Dictionary:
	var warnings: Array[String] = []
	for d in c.diagnostics:
		if d.severity == "warning":
			warnings.append(format_diagnostic(d, source_path))
	if not c.errors.is_empty():
		return {"root": null, "errors": c.errors, "warnings": warnings, "diagnostics": c.diagnostics}
	var spans := Phases.resolve(c.data, [])
	var doc := Phases.schedule(c.data, spans)
	var ctx := SwBuildContext.new(doc)
	ctx.phases = spans
	var root := Node3D.new()
	root.name = doc.id
	root.set_script(load(EFFECT_SCRIPT))
	ctx.root = root
	var built := []
	for layer in doc.layers:
		if not layer.get("enabled", true):
			continue
		var b: Script = SwRegistry.builder(layer.type)
		var node: Node = b.build(layer, ctx)
		if layer.has("min_quality"):
			ctx.layer_quality[String(layer.id)] = ["low", "medium", "high"].find(String(layer.min_quality))
		root.add_child(node)
		_own(node, root)
		built.append([layer, node, b])
	ctx.resolve_bindings()
	for item in built:
		item[2].timeline(item[0], item[1], ctx)
	ctx.resolve_bindings()
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	lib.add_animation(&"play", ctx.anim)
	ap.add_animation_library(&"", lib)
	root.add_child(ap)
	ap.owner = root
	warnings.append_array(ctx.warnings)
	if not ctx.errors.is_empty():
		root.free()
		return {"root": null, "errors": ctx.errors, "warnings": warnings, "diagnostics": c.diagnostics}
	root.effect_id = StringName(doc.id)
	root.duration = ctx.duration
	root.loop = ctx.loop
	root.finish_time = ctx.finish_time if not ctx.loop else ctx.duration
	root.drain_time = ctx.max_lifetime
	root.bounds_radius = ctx.bounds_radius
	root.priority = int(doc.get("priority", 50))
	root.importance = String(doc.get("importance", ""))
	root.layer_count = doc.get("layers", []).size()
	root.param_specs = doc.get("params", {}).duplicate(true)
	root.bindings = ctx.bindings
	root.cues = ctx.cues
	root.shakes = ctx.shakes
	root.layer_quality = ctx.layer_quality
	root.instancing = String(doc.get("instancing", "pooled"))
	root.shared_emit = ctx.shared_emit
	root.format_version = SwMigrations.CURRENT
	root.compiler_version = VERSION
	return {"root": root, "errors": [], "warnings": warnings, "diagnostics": c.diagnostics}


## Compiles a .vfx file (res:// or absolute path) into a PackedScene without going
## through the import pipeline. Returns {scene, warnings} or {error}.
static func load_vfx(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "%s: file not found" % path}
	var r := compile_text(FileAccess.get_file_as_string(path), path)
	if r.root == null:
		return {"error": "\n".join(r.errors)}
	var ps := PackedScene.new()
	var err := ps.pack(r.root)
	r.root.free()
	if err != OK:
		return {"error": "%s: could not pack scene (%s)" % [path, error_string(err)]}
	return {"scene": ps, "warnings": r.warnings}


static func _own(node: Node, owner_node: Node) -> void:
	node.owner = owner_node
	for c in node.get_children():
		_own(c, owner_node)
