extends SwTestCase
## Runs the conformance corpus in spec/tests (see spec/tests/README.md).

func _dir(sub: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../spec/tests").path_join(sub).simplify_path()


func _files(sub: String, ext: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := _dir(sub)
	for f in DirAccess.get_files_at(d):
		if f.ends_with(ext):
			out.append(d.path_join(f))
	return out


func test_valid_cases_pass_and_compile() -> void:
	var files := _files("valid", ".vfx")
	assert_true(files.size() >= 5, "corpus present (%d)" % files.size())
	for path in files:
		var r := SwCompiler.compile_text(FileAccess.get_file_as_string(path), path.get_file())
		assert_eq(r.errors, [], path.get_file())
		if r.root:
			r.root.free()


func test_invalid_cases_report_expected_errors() -> void:
	var files := _files("invalid", ".vfx")
	assert_true(files.size() >= 10, "corpus present")
	for path in files:
		var expect = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".expect.json"))
		var c := SwCompiler.check_text(FileAccess.get_file_as_string(path), path.get_file())
		var got: Array = c.diagnostics.filter(func(d): return d.severity == "error")
		if got.is_empty():
			fail("%s: accepted, expected rejection" % path.get_file())
			continue
		for e in expect.errors:
			var hit := got.any(func(d): return d.get("pointer", "") == e.pointer and d.get("keyword", "") == e.keyword)
			if not hit:
				fail("%s: missing error %s %s; got %s" % [path.get_file(), e.pointer, e.keyword,
					", ".join(got.map(func(d): return "%s %s" % [d.get("pointer"), d.get("keyword")]))])


func test_past_versions_still_compile() -> void:
	for path in _files("versions", ".vfx"):
		var r := SwCompiler.compile_text(FileAccess.get_file_as_string(path), path.get_file())
		assert_eq(r.errors, [], path.get_file())
		if r.root:
			r.root.free()
