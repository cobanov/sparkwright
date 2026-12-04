@tool
class_name SwLibrary
extends RefCounted
## Resolves asset references (lib:, proc:, res://) to Godot resources.
## lib: ids come from addons/sparkwright/library/manifest.json.

const ROOT := "res://addons/sparkwright/library/"
const ALLOWED_RES_TYPES := ["Texture2D", "Mesh", "Shader"]

static var _manifest: Dictionary = {}
static var _manifest_mtime := 0
static var _mesh_cache: Dictionary = {}


static func manifest() -> Dictionary:
	# Reloaded when the file changes, so a long-running render daemon sees new assets.
	var mtime := FileAccess.get_modified_time(ROOT + "manifest.json")
	if _manifest.is_empty() or mtime != _manifest_mtime:
		_manifest_mtime = mtime
		var txt := FileAccess.get_file_as_string(ROOT + "manifest.json")
		var data = JSON.parse_string(txt)
		var by_id := {}
		if data is Dictionary:
			for a in data.get("assets", []):
				by_id[a.id] = a
		_manifest = by_id
	return _manifest


static func asset(id: String) -> Dictionary:
	return manifest().get(id, {})


static func ids(kind: String) -> Array:
	var out := []
	for id in manifest():
		if manifest()[id].kind == kind:
			out.append(id)
	out.sort()
	return out



## Manifest tags of a lib: texture; empty for other references.
static func texture_tags(ref: Variant) -> Array:
	if not (ref is String) or not String(ref).begins_with("lib:"):
		return []
	var a := asset(String(ref).substr(4))
	return a.get("tags", []) if a.get("kind", "") == "texture" else []


## Returns {"resource": Resource or null, "error": String, "meta": Dictionary}.
static func texture(ref: String) -> Dictionary:
	if ref.begins_with("lib:"):
		var a := asset(ref.substr(4))
		if a.is_empty() or a.kind != "texture":
			return {"resource": null, "error": "unknown texture %s%s" % [ref, _hint(ref.substr(4), ids("texture"), "lib:")], "meta": {}}
		var path := "res://addons/sparkwright/" + String(a.path).trim_prefix("addons/sparkwright/")
		var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if tex == null and FileAccess.file_exists(path):
			# Not imported yet (a daemon started before the asset was added): read the PNG.
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
		if tex == null:
			return {"resource": null, "error": "library texture %s failed to load from %s" % [ref, path], "meta": a}
		return {"resource": tex, "error": "", "meta": a}
	if ref.begins_with("proc:"):
		var t := SwProcTextures.make(ref.substr(5))
		if t == null:
			return {"resource": null, "error": "unknown procedural texture %s%s" % [ref, _hint(ref.substr(5), SwProcTextures.NAMES, "proc:")], "meta": {}}
		return {"resource": t, "error": "", "meta": {}}
	return _load_res(ref, "Texture2D")


static func mesh(ref: Variant) -> Dictionary:
	if ref is Dictionary:
		return {"resource": SwProcMeshes.make(ref), "error": "", "meta": {}}
	var r := String(ref)
	if r.begins_with("lib:"):
		var a := asset(r.substr(4))
		if a.is_empty() or a.kind != "mesh":
			return {"resource": null, "error": "unknown mesh %s%s" % [r, _hint(r.substr(4), ids("mesh"), "lib:")], "meta": {}}
		var key := r
		if not _mesh_cache.has(key):
			_mesh_cache[key] = SwProcMeshes.make(a.mesh)
		return {"resource": _mesh_cache[key], "error": "", "meta": a}
	if r.begins_with("proc:"):
		var m := SwProcMeshes.make({"proc": r.substr(5)})
		if m == null:
			return {"resource": null, "error": "unknown procedural mesh %s" % r, "meta": {}}
		return {"resource": m, "error": "", "meta": {}}
	return _load_res(r, "Mesh")


static func _load_res(path: String, type: String) -> Dictionary:
	if not path.begins_with("res://") or ".." in path:
		return {"resource": null, "error": "%s must be a res:// path without '..'" % path, "meta": {}}
	if not ResourceLoader.exists(path):
		return {"resource": null, "error": "%s does not exist" % path, "meta": {}}
	var res := ResourceLoader.load(path, type)
	if res == null or not res.is_class(type):
		return {"resource": null, "error": "%s is not a %s" % [path, type], "meta": {}}
	return {"resource": res, "error": "", "meta": {}}


static func _hint(word: String, candidates: Array, prefix: String) -> String:
	var best := ""
	var best_d := 4
	for c in candidates:
		var d := SwSchemaValidator.edit_distance(word, c)
		if d < best_d:
			best_d = d
			best = c
	return " (did you mean '%s%s'?)" % [prefix, best] if best else ""


## JSON.parse_string turns every number into a float; this turns integral floats
## back into ints so rewritten JSON files keep "2" instead of "2.0".
static func ints(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		return v.map(func(x): return ints(x))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = ints(v[k])
		return out
	return v
