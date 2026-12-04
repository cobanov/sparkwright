// Reference shader (M0 spike c): camera-facing quad stretched along the particle's
// Y axis. Use with ParticleProcessMaterial.particle_flag_align_y so Y = velocity.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform sampler2D tex : source_color, hint_default_white;
uniform float intensity = 4.0;
uniform float stretch = 4.0;

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - center);
	vec3 side = normalize(cross(axis, to_cam));
	vec3 world = center + side * VERTEX.x * s + axis * VERTEX.y * s * stretch;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = COLOR.rgb * t.rgb * intensity;
	ALPHA = clamp(COLOR.a * t.a, 0.0, 1.0);
}
