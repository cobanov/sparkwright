class_name SwTestCase
extends RefCounted
## Base class for unit tests. Methods named `test_*` are run by run_tests.gd.
## Assertions record failures instead of aborting, so one run reports everything.

var failures: Array[String] = []
## Substrings of engine errors this test provokes on purpose.
var expected_errors: Array[String] = []
var _current := ""
## The running SceneTree, for tests that need frames or nodes in the tree.
var tree: SceneTree


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(msg: String) -> void:
	failures.append("%s: %s" % [_current, msg])


func assert_true(cond: bool, msg: String = "expected true") -> void:
	if not cond:
		fail(msg)


func assert_false(cond: bool, msg: String = "expected false") -> void:
	if cond:
		fail(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if not _equal(actual, expected):
		fail("%sexpected %s, got %s" % [msg + ": " if msg else "", var_to_str(expected), var_to_str(actual)])


func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	if _equal(actual, unexpected):
		fail("%sdid not expect %s" % [msg + ": " if msg else "", var_to_str(unexpected)])


func assert_almost(actual: float, expected: float, eps: float = 1e-4, msg: String = "") -> void:
	if absf(actual - expected) > eps:
		fail("%sexpected %f ± %f, got %f" % [msg + ": " if msg else "", expected, eps, actual])


func assert_has(container: Variant, item: Variant, msg: String = "") -> void:
	if not (item in container):
		fail("%s%s not in %s" % [msg + ": " if msg else "", var_to_str(item), var_to_str(container)])


static func _equal(a: Variant, b: Variant) -> bool:
	if (typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT) and (typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT):
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _equal(a[i], b[i]):
				return false
		return true
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _equal(a[k], b[k]):
				return false
		return true
	return a == b


## Waits `n` process frames.
func frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


## Waits `seconds` of game time.
func seconds(t: float) -> void:
	await tree.create_timer(t).timeout
