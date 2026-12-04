extends SwTestCase
## The five reference effects compile without errors.

const DIR := "res://../examples/fx/"


func _compile(name: String) -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../examples/fx/%s.vfx" % name).simplify_path()
	var text := FileAccess.get_file_as_string(path)
	assert_true(text != "", "read %s" % path)
	return SwCompiler.compile_text(text, path)


func test_reference_effects_compile() -> void:
	for name in ["hit_spark", "muzzle_flash", "explosion", "melee_slash", "projectile_trail"]:
		var r := _compile(name)
		assert_eq(r.errors, [], name)
		for d in r.diagnostics:
			if d.severity != "info":
				fail("%s: unexpected %s: %s" % [name, d.severity, SwCompiler.format_diagnostic(d)])
		if r.root:
			r.root.free()
