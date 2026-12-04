@tool
class_name SwProcTextures
extends RefCounted
## Procedural textures for `proc:` references. Each is a small resource built from
## Godot's own gradient and noise textures, so nothing is baked to disk.

const NAMES := ["radial", "radial_hard", "linear", "linear_fade", "noise", "noise_cells", "ring", "white"]

static var _cache := {}


static func make(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var t: Texture2D = null
	match name:
		"white":
			var g := Gradient.new()
			g.set_color(0, Color.WHITE)
			g.set_color(1, Color.WHITE)
			var gt := GradientTexture2D.new()
			gt.gradient = g
			gt.width = 4
			gt.height = 4
			t = gt
		"radial", "radial_hard", "ring":
			var g := Gradient.new()
			match name:
				"radial":
					g.offsets = PackedFloat32Array([0.0, 1.0])
					g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
				"radial_hard":
					g.offsets = PackedFloat32Array([0.0, 0.35, 0.45, 1.0])
					g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
				"ring":
					g.offsets = PackedFloat32Array([0.0, 0.6, 0.8, 1.0])
					g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
			var gt := GradientTexture2D.new()
			gt.gradient = g
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(0.5, 0.0)
			gt.width = 128
			gt.height = 128
			t = gt
		"linear", "linear_fade":
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0) if name == "linear_fade" else Color(0, 0, 0, 1)])
			var gt := GradientTexture2D.new()
			gt.gradient = g
			gt.width = 128
			gt.height = 4
			t = gt
		"noise", "noise_cells":
			var n := FastNoiseLite.new()
			n.noise_type = FastNoiseLite.TYPE_PERLIN if name == "noise" else FastNoiseLite.TYPE_CELLULAR
			n.fractal_type = FastNoiseLite.FRACTAL_FBM if name == "noise" else FastNoiseLite.FRACTAL_NONE
			n.frequency = 0.02 if name == "noise" else 0.03
			n.seed = 7
			var nt := NoiseTexture2D.new()
			nt.noise = n
			nt.seamless = true
			nt.width = 128
			nt.height = 128
			t = nt
	if t:
		t.resource_name = "proc:" + name
		_cache[name] = t
	return t
