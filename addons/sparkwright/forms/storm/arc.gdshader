shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
void fragment(){
	float v=abs(UV.y*2.-1.);
	ALBEDO=COLOR.rgb*(exp(-v*4.)*1.5+vec3(1.)*exp(-v*18.)*6.);
	ALPHA=COLOR.a;
}
