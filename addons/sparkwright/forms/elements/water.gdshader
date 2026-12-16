shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back;
#include "../storm/noise.gdshaderinc"
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float clock;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float flow=UV.x-clock*2.65;
	vec2 st=vec2(flow*2.5,dot(world,vec3(2.2,6.1,3.5)));
	float curl=fb(st);
	float ripple=fb(st*2.8+curl*2.);
	float grain=n2(st*10.+ripple*3.);
	vec3 n=normalize(NORMAL+vec3(curl-.5,ripple-.5,grain-.5)*vec3(.62,.62,.22));
	float facing=clamp(dot(n,VIEW),0.,1.);
	float fres=pow(1.-facing,3.);
	float depth=UV.y*(.55+1.5*facing);
	vec2 shift=n.xy*depth*vec2(.042,.075);
	vec3 behind=texture(scene_color,clamp(SCREEN_UV-shift,vec2(.001),vec2(.999))).rgb;
	vec3 trans=exp(-depth*vec3(10.,4.4,2.5));
	float light=clamp(n.y*.55+.45-.28*n.x,0.,1.);
	vec3 body=mix(vec3(.002,.029,.112),vec3(.003,.26,.25),light*light);
	vec3 col=mix(body,behind+vec3(.0,.033,.079),trans);
	float glint=pow(max(0.,dot(n,normalize(vec3(-.4,.56,.74)))),32.);
	col+=vec3(.19,.91,1.12)*(fres*.56+glint*1.03);
	float crest=smoothstep(.683,.86,.42*curl+.36*ripple+.22*grain+.14*n.y+.09*fres);
	float lace=1.-smoothstep(.005,.042,abs(ripple+.22*grain-.69));
	col+=vec3(.08,.36,.48)*lace*(.18+light*.51);
	ALBEDO=mix(col,vec3(.64,1.08,1.22),crest);
}
