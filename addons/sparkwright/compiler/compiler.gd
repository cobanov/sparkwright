@tool
class_name SwCompiler
extends RefCounted
## Turns effect data (parsed JSON) into a node tree. M0 placeholder: one Node3D per
## layer. M1 replaces the body with the real pipeline (migrate, validate, lint,
## resolve, build, timeline).

## Bump when compiled output changes, so the editor reimports effects.
const VERSION := 1


## Returns {"root": Node or null, "errors": Array[String], "warnings": Array[String]}.
static func compile(data: Variant, source_path: String = "") -> Dictionary:
	var errors: Array[String] = []
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % source_path)
		return {"root": null, "errors": errors, "warnings": []}
	var root := Node3D.new()
	root.name = String(data.get("id", source_path.get_file().get_basename()))
	for layer in data.get("layers", []):
		var child := Node3D.new()
		child.name = String(layer.get("id", "layer"))
		child.set_meta("sparkwright_type", layer.get("type", ""))
		root.add_child(child)
		child.owner = root
	return {"root": root, "errors": errors, "warnings": []}


static func compile_text(text: String, source_path: String = "") -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		# JSON.get_error_line() is 0-based (checked on 4.7.2); report 1-based lines.
		return {"root": null, "errors": ["%s:%d: %s" % [source_path, json.get_error_line() + 1, json.get_error_message()]], "warnings": []}
	return compile(json.data, source_path)
