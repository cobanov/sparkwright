extends SceneTree
## Generates the procedural CC0 texture library into addons/sparkwright/library/textures/.
## Deterministic: same Godot version, same bytes. Run from the repo root:
##   godot --headless --path examples -s "$PWD/library/generators/gen_textures.gd"
## Output paths are derived from this script's location.

const SIZE := 256


func _init() -> void:
	var root := ProjectSettings.globalize_path(get_script().resource_path).get_base_dir().path_join("../..").simplify_path()
	var out := root.path_join("addons/sparkwright/library/textures")
	DirAccess.make_dir_recursive_absolute(out)
	var gens := {
		"glow_soft": _glow_soft,
		"glow_hard": _glow_hard,
		"spark_streak": _spark_streak,
		"star_flare": _star_flare,
		"muzzle_petal": _muzzle_petal,
		"ring_soft": _ring_soft,
		"smoke_puff_2x2": _smoke_puff_2x2,
		"noise_perlin": _noise_perlin,
		"noise_voronoi": _noise_voronoi,
	}
	for id in gens:
		var img: Image = gens[id].call()
		var p := out.path_join(id + ".png")
		img.save_png(p)
		print("wrote ", p)
	quit()


static func _img() -> Image:
	return Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)


static func _uv(x: int, y: int) -> Vector2:
	# -1..1, center of pixel
	return Vector2((x + 0.5) / SIZE * 2.0 - 1.0, (y + 0.5) / SIZE * 2.0 - 1.0)


static func _fill(f: Callable) -> Image:
	var img := _img()
	for y in SIZE:
		for x in SIZE:
			var a: float = clampf(f.call(_uv(x, y)), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img


static func _glow_soft() -> Image:
	return _fill(func(p: Vector2) -> float:
		var r := p.length()
		return exp(-r * r * 6.0) * (1.0 - smoothstep(0.85, 1.0, r)))


static func _glow_hard() -> Image:
	return _fill(func(p: Vector2) -> float:
		var r := p.length()
		var core := 1.0 - smoothstep(0.12, 0.2, r)
		return maxf(core, exp(-r * r * 10.0) * 0.8) * (1.0 - smoothstep(0.85, 1.0, r)))


static func _spark_streak() -> Image:
	# Vertical streak: long along Y, thin along X; brighter toward the head (top).
	return _fill(func(p: Vector2) -> float:
		var across := exp(-p.x * p.x * 60.0)
		var along := 1.0 - smoothstep(0.75, 1.0, absf(p.y))
		var head := lerpf(0.55, 1.0, (1.0 - p.y) * 0.5)
		return across * along * head)


static func _star_flare() -> Image:
	return _fill(func(p: Vector2) -> float:
		var r := p.length()
		var core := exp(-r * r * 18.0)
		var rays := exp(-absf(p.x) * 40.0) * (1.0 - absf(p.y)) + exp(-absf(p.y) * 40.0) * (1.0 - absf(p.x))
		var q := p.rotated(PI / 4.0)
		var diag := (exp(-absf(q.x) * 70.0) * (1.0 - absf(q.y) * 1.4) + exp(-absf(q.y) * 70.0) * (1.0 - absf(q.x) * 1.4)) * 0.45
		return core + rays * 0.8 + maxf(diag, 0.0))


static func _muzzle_petal() -> Image:
	# Teardrop pointing up (+Y in texture = top). Base at the bottom.
	return _fill(func(p: Vector2) -> float:
		var t := (p.y + 1.0) * 0.5  # 0 at the tip (top), 1 at the base (bottom)
		var width := maxf(0.55 * pow(t, 0.6), 0.001)
		var d := absf(p.x) / width
		return (1.0 - smoothstep(0.4, 1.0, d)) * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.8, 0.97, t)))


static func _ring_soft() -> Image:
	return _fill(func(p: Vector2) -> float:
		var r := p.length()
		return exp(-pow((r - 0.78) * 9.0, 2.0)) * (1.0 - smoothstep(0.95, 1.0, r)))


static func _smoke_puff_2x2() -> Image:
	# 2x2 flipbook of four different puffs. RGB carries soft shading, alpha the mask.
	var img := _img()
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	noise.frequency = 0.008
	var half := SIZE / 2
	for cell in 4:
		noise.seed = 101 + cell * 7
		var ox := (cell % 2) * half
		var oy := (cell / 2) * half
		for y in half:
			for x in half:
				var p := Vector2((x + 0.5) / half * 2.0 - 1.0, (y + 0.5) / half * 2.0 - 1.0)
				var n := noise.get_noise_2d(x * 2.0 + cell * 300.0, y * 2.0) * 0.5 + 0.5
				var r := p.length() + (n - 0.5) * 0.4
				var a := (1.0 - smoothstep(0.25, 0.95, r)) * (0.5 + 0.5 * n)
				var shade := clampf(0.75 + (n - 0.5) * 0.6 - p.y * 0.12, 0.0, 1.0)
				img.set_pixel(ox + x, oy + y, Color(shade, shade, shade, clampf(a, 0.0, 1.0)))
	return img


static func _noise_perlin() -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.02
	noise.seed = 7
	var img := noise.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _noise_voronoi() -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.frequency = 0.03
	noise.seed = 11
	var img := noise.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_RGBA8)
	return img
