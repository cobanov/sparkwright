@tool
class_name SwSchemaValidator
extends RefCounted
## Interpreter for the restricted JSON Schema 2020-12 subset in spec/schema/SUBSET.md
## (ADR 0005). Errors are {pointer, keyword, message}; the conformance corpus checks
## pointers, the CLI's Ajv-based validator must agree on them.

const IGNORED := ["$schema", "$id", "$defs", "title", "description", "x-stability", "default", "examples"]

var _root: Dictionary
var _regex_cache := {}


func _init(schema: Dictionary) -> void:
	_root = schema


func validate(data: Variant) -> Array[Dictionary]:
	var errors: Array[Dictionary] = []
	_v(data, _root, "", errors)
	return errors


func _v(node: Variant, schema: Dictionary, ptr: String, errors: Array[Dictionary]) -> void:
	if schema.has("$ref"):
		_v(node, _resolve(schema["$ref"]), ptr, errors)
	if schema.has("type") and not _type_ok(node, schema.type):
		errors.append(_err(ptr, "type", "must be %s" % _type_name(schema.type)))
		return
	if schema.has("const") and not _eq(node, schema.const):
		errors.append(_err(ptr, "const", "must be %s" % JSON.stringify(schema.const)))
	if schema.has("enum"):
		var ok := false
		for e in schema.enum:
			if _eq(node, e):
				ok = true
				break
		if not ok:
			var hint := _nearest(str(node), schema.enum.map(func(e): return str(e))) if node is String else ""
			errors.append(_err(ptr, "enum", "must be one of %s%s" % [", ".join(schema.enum.map(func(e): return JSON.stringify(e))), hint]))
	if schema.has("anyOf"):
		_any_of(node, schema.anyOf, ptr, errors, "anyOf")
	if schema.has("oneOf"):
		_any_of(node, schema.oneOf, ptr, errors, "oneOf")
	if _is_number(node):
		var n := float(node)
		if schema.has("minimum") and n < float(schema.minimum):
			errors.append(_err(ptr, "minimum", "must be >= %s" % _num(schema.minimum)))
		if schema.has("maximum") and n > float(schema.maximum):
			errors.append(_err(ptr, "maximum", "must be <= %s" % _num(schema.maximum)))
		if schema.has("exclusiveMinimum") and n <= float(schema.exclusiveMinimum):
			errors.append(_err(ptr, "exclusiveMinimum", "must be > %s" % _num(schema.exclusiveMinimum)))
		if schema.has("exclusiveMaximum") and n >= float(schema.exclusiveMaximum):
			errors.append(_err(ptr, "exclusiveMaximum", "must be < %s" % _num(schema.exclusiveMaximum)))
	elif node is String:
		if schema.has("minLength") and node.length() < int(schema.minLength):
			errors.append(_err(ptr, "minLength", "must have at least %d characters" % int(schema.minLength)))
		if schema.has("maxLength") and node.length() > int(schema.maxLength):
			errors.append(_err(ptr, "maxLength", "must have at most %d characters" % int(schema.maxLength)))
		if schema.has("pattern") and _regex(schema.pattern).search(node) == null:
			errors.append(_err(ptr, "pattern", "must match %s" % schema.pattern))
	elif node is Array:
		if schema.has("minItems") and node.size() < int(schema.minItems):
			errors.append(_err(ptr, "minItems", "must have at least %d items" % int(schema.minItems)))
		if schema.has("maxItems") and node.size() > int(schema.maxItems):
			errors.append(_err(ptr, "maxItems", "must have at most %d items" % int(schema.maxItems)))
		var prefix: Array = schema.get("prefixItems", [])
		for i in node.size():
			if i < prefix.size():
				_v(node[i], prefix[i], "%s/%d" % [ptr, i], errors)
			elif schema.has("items"):
				_v(node[i], schema.items, "%s/%d" % [ptr, i], errors)
	elif node is Dictionary:
		if schema.has("maxProperties") and node.size() > int(schema.maxProperties):
			errors.append(_err(ptr, "maxProperties", "must have at most %d entries" % int(schema.maxProperties)))
		for r in schema.get("required", []):
			if not node.has(r):
				errors.append(_err(ptr, "required", "missing required field '%s'" % r))
		var props: Dictionary = schema.get("properties", {})
		var pprops: Dictionary = schema.get("patternProperties", {})
		for key in node:
			var child_ptr := "%s/%s" % [ptr, _escape(key)]
			var matched := false
			if props.has(key):
				matched = true
				_v(node[key], props[key], child_ptr, errors)
			for pat in pprops:
				if _regex(pat).search(key) != null:
					matched = true
					_v(node[key], pprops[pat], child_ptr, errors)
			if not matched and schema.has("additionalProperties"):
				var ap = schema.additionalProperties
				if ap is bool and ap == false:
					var known: Array = props.keys()
					errors.append(_err(child_ptr, "additionalProperties", "unknown field '%s'%s" % [key, _nearest(key, known)]))
				elif ap is Dictionary:
					_v(node[key], ap, child_ptr, errors)


## anyOf/oneOf: when no branch matches, report the most specific branch's errors.
## Branches that fail on a discriminating field (a `type` const or pattern directly
## under ptr) are less specific than branches that fail deeper.
func _any_of(node: Variant, branches: Array, ptr: String, errors: Array[Dictionary], kw: String) -> void:
	var best: Array[Dictionary] = []
	var best_score := -INF
	var matches := 0
	var types: Array[String] = []
	for b in branches:
		var e: Array[Dictionary] = []
		_v(node, b, ptr, e)
		if e.is_empty():
			matches += 1
			continue
		types.append(_branch_name(b))
		var score := _specificity(e, ptr)
		if score > best_score:
			best_score = score
			best = e
	if kw == "anyOf" and matches > 0:
		return
	if kw == "oneOf" and matches == 1:
		return
	if kw == "oneOf" and matches > 1:
		errors.append(_err(ptr, "oneOf", "matches more than one alternative"))
		return
	# Every branch failed at ptr itself (wrong kind of value): one clear message.
	if best_score <= 0.0:
		errors.append(_err(ptr, kw, "must be %s" % " or ".join(_unique(types))))
	else:
		errors.append_array(best)


func _specificity(errs: Array[Dictionary], ptr: String) -> float:
	var depth := 0
	var discriminator_failed := false
	for e in errs:
		var rel: String = e.pointer.substr(ptr.length())
		var d := rel.count("/")
		if rel == "/type" and e.keyword in ["const", "pattern", "enum"]:
			discriminator_failed = true
		depth = maxi(depth, d)
		if d == 0 and e.keyword == "type":
			depth = maxi(depth, 0)
	if discriminator_failed:
		return 0.5 - errs.size() * 0.001
	if depth == 0:
		var only_type := errs.all(func(e): return e.keyword in ["type", "pattern", "const", "enum"] and e.pointer == ptr)
		if only_type:
			return 0.0
	return 1.0 + depth - errs.size() * 0.001


func _branch_name(b: Dictionary) -> String:
	if b.has("$ref"):
		var r: String = b["$ref"]
		var target := _resolve(r)
		if target.has("type"):
			return _type_name(target.type)
		return r.get_file()
	if b.has("type"):
		return _type_name(b.type)
	return "a valid value"


func _resolve(ref: String) -> Dictionary:
	assert(ref.begins_with("#/"), "only local $ref is supported: %s" % ref)
	var cur: Variant = _root
	for part in ref.substr(2).split("/"):
		cur = cur[part.replace("~1", "/").replace("~0", "~")]
	return cur


func _type_ok(node: Variant, t: Variant) -> bool:
	if t is Array:
		for x in t:
			if _type_ok(node, x):
				return true
		return false
	match t:
		"object": return node is Dictionary
		"array": return node is Array
		"string": return node is String
		"boolean": return node is bool
		"null": return node == null
		"number": return _is_number(node)
		"integer": return _is_number(node) and float(node) == floorf(float(node))
	return false


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _eq(a: Variant, b: Variant) -> bool:
	if _is_number(a) and _is_number(b):
		return float(a) == float(b)
	return typeof(a) == typeof(b) and a == b


static func _type_name(t: Variant) -> String:
	if t is Array:
		return " or ".join(t.map(func(x): return _type_name(x)))
	return {"object": "an object", "array": "an array", "string": "a string", "boolean": "true or false",
		"null": "null", "number": "a number", "integer": "an integer"}.get(t, str(t))


static func _num(v: Variant) -> String:
	var f := float(v)
	return str(int(f)) if f == floorf(f) else str(f)


static func _escape(key: String) -> String:
	return key.replace("~", "~0").replace("/", "~1")


static func _err(ptr: String, kw: String, msg: String) -> Dictionary:
	return {"pointer": ptr, "keyword": kw, "message": msg}


static func _unique(a: Array) -> Array:
	var out := []
	for x in a:
		if not x in out:
			out.append(x)
	return out


func _regex(pattern: String) -> RegEx:
	if not _regex_cache.has(pattern):
		var r := RegEx.new()
		r.compile(pattern)
		_regex_cache[pattern] = r
	return _regex_cache[pattern]


## " (did you mean 'x'?)" for the closest candidate within edit distance 3.
static func _nearest(word: String, candidates: Array) -> String:
	var best := ""
	var best_d := 4
	for c in candidates:
		var d := edit_distance(word, str(c))
		if d < best_d:
			best_d = d
			best = str(c)
	return " (did you mean '%s'?)" % best if best else ""


static func edit_distance(a: String, b: String) -> int:
	var prev := PackedInt32Array()
	prev.resize(b.length() + 1)
	for j in b.length() + 1:
		prev[j] = j
	for i in range(1, a.length() + 1):
		var cur := PackedInt32Array()
		cur.resize(b.length() + 1)
		cur[0] = i
		for j in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			cur[j] = mini(mini(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost)
		prev = cur
	return prev[b.length()]
