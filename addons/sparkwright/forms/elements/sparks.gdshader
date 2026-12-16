shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void vertex(){
	VERTEX=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xyz;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float v=max(0.,1.-length(p));
	ALBEDO=COLOR.rgb*(2.5*v*v+4.*pow(v,6.));
	ALPHA=COLOR.a;
}
