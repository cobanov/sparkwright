// Reference shader (M0 spike c): a slash revealed along an arc mesh.
// UV.x runs along the arc (0 = start, 1 = end), UV.y across it (0 = inner, 1 = outer).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.75, 0.45, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity = 5.0;
uniform float progress = 0.0;
uniform float tail = 0.55;
uniform float fade = 1.0;
uniform sampler2D noise_tex : hint_default_white, repeat_enable;

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float d = progress - u;
	float trail = smoothstep(-0.02, 0.0, d) * (1.0 - smoothstep(0.0, tail, d));
	float across = smoothstep(0.0, 0.7, v) * (1.0 - smoothstep(0.93, 1.0, v));
	float edge = smoothstep(0.78, 0.93, v) * (1.0 - smoothstep(0.95, 1.0, v));
	float n = texture(noise_tex, vec2(u * 2.0 - progress * 1.5, v * 0.35)).r;
	float a = trail * across * mix(0.55, 1.0, n) * fade;
	vec3 c = mix(color.rgb, edge_color.rgb, edge * trail);
	ALBEDO = c * intensity;
	ALPHA = clamp(a, 0.0, 1.0);
}
