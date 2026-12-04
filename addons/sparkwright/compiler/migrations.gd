@tool
class_name SwMigrations
extends RefCounted
## Forward-only, chained, lossless format migrations (ADR 0006). MIGRATIONS[n] turns
## a format-n document into format n+1. Migrations never touch `ext` objects.
## The CLI carries the same chain in TypeScript; both run spec/tests/versions/.

const CURRENT := 0
const MIGRATIONS: Array[Callable] = []


## Returns {"data": Dictionary, "from": int, "errors": Array[String]}.
static func migrate(data: Dictionary) -> Dictionary:
	if not data.has("format"):
		return {"data": data, "from": -1, "errors": ["missing required field 'format'"]}
	var f = data.format
	if not (typeof(f) == TYPE_INT or typeof(f) == TYPE_FLOAT) or float(f) != floorf(float(f)):
		return {"data": data, "from": -1, "errors": ["'format' must be an integer"]}
	var from := int(f)
	if from > CURRENT:
		return {"data": data, "from": from, "errors": ["format %d is newer than this Sparkwright supports (%d); update the addon" % [from, CURRENT]]}
	if from < 0:
		return {"data": data, "from": from, "errors": ["format must be >= 0"]}
	var out: Dictionary = data.duplicate(true)
	for v in range(from, CURRENT):
		out = MIGRATIONS[v].call(out)
		out.format = v + 1
	out.format = CURRENT
	return {"data": out, "from": from, "errors": []}
