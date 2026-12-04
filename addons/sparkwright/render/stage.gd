class_name SwStage
extends RefCounted
## Builds the render stage: camera, background, environment with glow, a 1 m
## capsule and a 1 m grid for scale. Pure function of its arguments.

const CAMERAS := ["three_quarter", "top_down", "side", "gameplay_far"]
const BACKGROUNDS := ["dark", "mid", "bright", "checker_ground"]

const _BG_COLORS := {
	"dark": Color("15171c"),
	"mid": Color("5a5e68"),
	"bright": Color("d9dce2"),
	"checker_ground": Color("1b1e24"),
}

const _GRID_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 base_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.12);
uniform bool checker = false;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz;
	vec2 g = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - clamp(min(g.x, g.y), 0.0, 1.0);
	vec3 c = base_color.rgb;
	float a = base_color.a;
	if (checker) {
		float ch = mod(floor(p.x) + floor(p.y), 2.0);
		c = mix(vec3(0.16), vec3(0.24), ch);
		a = 1.0;
	}
	ALBEDO = mix(c, line_color.rgb, line * line_color.a);
	ALPHA = max(a, line * line_color.a);
}
"""


## Returns a Node3D holding the whole stage. `radius` is the effect's bounds radius
## in meters and drives camera distance.
static func build(camera: String, background: String, radius: float, aspect: float = 1.0) -> Node3D:
	assert(camera in CAMERAS, "unknown camera preset %s" % camera)
	assert(background in BACKGROUNDS, "unknown background preset %s" % background)
	var root := Node3D.new()
	root.name = "Stage"

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _BG_COLORS[background]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 0.8
	sun.rotation_degrees = Vector3(-55, -35, 0)
	root.add_child(sun)

	var grid := MeshInstance3D.new()
	grid.name = "Grid"
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	grid.mesh = plane
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	# The checker ground is opaque: drawn in the transparent pass (because the shader
	# writes ALPHA) it was depth-sorted against the effect and covered it.
	sh.code = _GRID_SHADER.replace("\tALPHA = max(a, line * line_color.a);\n", "") if background == "checker_ground" else _GRID_SHADER
	mat.shader = sh
	mat.render_priority = -100  # the line grid draws before any effect layer
	mat.set_shader_parameter("checker", background == "checker_ground")
	var line := Color(1, 1, 1, 0.14) if background != "bright" else Color(0, 0, 0, 0.18)
	mat.set_shader_parameter("line_color", line)
	grid.material_override = mat
	root.add_child(grid)

	var capsule := MeshInstance3D.new()
	capsule.name = "ScaleCapsule"
	var cm := CapsuleMesh.new()
	cm.height = 1.0
	cm.radius = 0.2
	capsule.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.45, 0.47, 0.52)
	capsule.material_override = cmat
	capsule.position = Vector3(-(radius + 0.6), 0.5, 0)
	root.add_child(capsule)

	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 40.0
	cam.near = 0.05
	cam.far = 200.0
	root.add_child(cam)
	_place_camera(cam, camera, radius, aspect)
	return root


static func _place_camera(cam: Camera3D, preset: String, radius: float, _aspect: float) -> void:
	# Frame a sphere of `radius` (plus the scale capsule) with some margin.
	var r := maxf(radius, 0.25) * 1.35 + 0.4
	var d := r / tan(deg_to_rad(cam.fov * 0.5))
	var target := Vector3(0, 0.35, 0)
	match preset:
		"three_quarter":
			cam.position = target + Vector3(0.55, 0.45, 0.70).normalized() * d
		"top_down":
			cam.position = target + Vector3(0, 1, 0.0001) * d
		"side":
			cam.position = target + Vector3(0, 0.05, 1).normalized() * d
		"gameplay_far":
			target = Vector3.ZERO
			cam.position = Vector3(0, 13, 9)
	cam.look_at_from_position(cam.position, target, Vector3.UP if preset != "top_down" else Vector3.FORWARD)
	cam.set_meta("target", target)


## Meters per pixel at the camera target's depth, for converting screen extents.
static func meters_per_pixel(cam: Camera3D, viewport_height: int) -> float:
	var target: Vector3 = cam.get_meta("target", Vector3.ZERO)
	var dist := cam.position.distance_to(target)
	return 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) / float(viewport_height)
