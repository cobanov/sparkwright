shader_type spatial;
render_mode cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx;
#include "../storm/noise.gdshaderinc"
uniform sampler2D screen_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float clock;
varying vec3 object_pos;
void vertex(){object_pos=VERTEX;}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.)n=-n;
	vec2 st=vec2(dot(object_pos.xz,vec2(3.1,2.8)),object_pos.y*4.-clock*3.);
	float f=fb(st);
	float micro=fb(st*3.9+f*2.);
	n=normalize(n+vec3(f-.5,micro-.5,0.)*.72);
	NORMAL=n;
	float facing=abs(dot(n,VIEW));
	float fresnel=.02+.98*pow(1.-facing,5.);
	float depth=(1.18-UV.y)*(.055+.26*facing);
	vec3 through=texture(screen_color,clamp(SCREEN_UV-n.xy*vec2(.022,.039)*(1.28-UV.y),vec2(.002),vec2(.998))).rgb;
	vec3 transmit=exp(-vec3(6.7,2.1,1.14)*depth);
	float foam=smoothstep(.87,1.05,UV.y+.26*(micro-.42)+.12*(f-.5));
	ALBEDO=mix(vec3(.001,.014,.022),vec3(.66,.91,.94),foam);
	SPECULAR=.26;
	ROUGHNESS=.064+.076*micro+.24*foam;
	EMISSION=(mix(vec3(.002,.043,.075),through,transmit)*(1.-fresnel)+vec3(.05,.47,.61)*fresnel)*(1.-foam);
	ALPHA=clamp(.39+.42*fresnel+.52*foam+.34*micro,.36,1.);
}
