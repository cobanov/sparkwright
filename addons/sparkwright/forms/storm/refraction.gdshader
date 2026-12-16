shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 origin;
uniform float radius;
uniform float amplitude;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	vec2 ratio=vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.);
	vec2 delta=(SCREEN_UV-origin)*ratio;
	float dr=length(delta)-radius;
	float v=exp(-dr*dr*870.);
	vec2 offset=delta/max(.001,length(delta))/ratio*v*amplitude;
	ALBEDO=texture(screen_tex,SCREEN_UV-offset).rgb;
	ALPHA=v;
}
