@tool
extends RefCounted
## Ordered dependencies make cycles impossible. A negative offset overlaps the parent.
static func resolve(doc: Dictionary, errors: Array[Dictionary]) -> Dictionary:
	var spans := {}
	for i in doc.get("phases", []).size():
		var p: Dictionary = doc.phases[i]
		var path := "/phases/%d/" % i
		if spans.has(p.id):
			_error(errors, path+"id", "duplicate phase '%s'" % p.id)
			continue
		var start := float(p.get("offset", 0))
		if p.has("after"):
			if not spans.has(p.after):
				_error(errors, path+"after", "expected an earlier phase, got '%s'" % p.after)
				continue
			var parent: Vector2 = spans[p.after]
			start += parent.x + parent.y
		if start < -0.00001 or start + p.duration > doc.duration + 0.00001:
			_error(errors, path+"duration", "phase '%s' exceeds the effect window" % p.id)
		spans[p.id] = Vector2(maxf(0,start),p.duration)
	for i in doc.layers.size():
		var layer: Dictionary = doc.layers[i]
		var path := "/layers/%d/" % i
		if layer.type == "form":
			for key in layer.motion:
				if not spans.has(layer.motion[key]):
					_error(errors, path+"motion/"+key, "unknown phase '%s'" % layer.motion[key])
			var invalid := []
			if layer.shape != "petals":
				invalid.append_array(["rings","segments","curl","taper"])
			if layer.shape != "pollen":
				invalid.append("count")
			if layer.shape == "storm_floor":
				invalid.append("gravity")
			if layer.shape != "shield":
				invalid.append_array(["hit_x","hit_y"])
			for key in invalid:
				if layer.has(key):
					_error(errors, path+key, "%s does not use %s" % [layer.shape,key])
		elif layer.has("phase") and not ":" in layer.type:
			if not spans.has(layer.phase):
				_error(errors, path+"phase", "unknown phase '%s'" % layer.phase)
			elif layer.has("start"):
				_error(errors, path+"start", "choose phase or start")
	return spans


static func _error(errors: Array[Dictionary], path: String, message: String) -> void:
	errors.append({"severity":"error", "keyword":"phase", "pointer":path, "message":message})


static func schedule(doc: Dictionary, spans: Dictionary) -> Dictionary:
	if spans.is_empty():
		return doc
	var result := doc.duplicate(true)
	for layer in result.layers:
		if layer.has("phase") and not ":" in layer.type:
			layer.start = spans[layer.phase].x
	return result
