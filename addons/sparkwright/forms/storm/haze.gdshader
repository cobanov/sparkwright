shader_type spatial;
render_mode blend_mix,unshaded,cull_disabled,depth_draw_never;
#include "noise.gdshaderinc"
uniform float age=0.;
uniform float hot=0.;
varying float height;
void vertex(){
	VERTEX=(INV_VIEW_MATRIX*vec4(VERTEX,0.)).xyz;
	height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment(){
	vec2 q=UV*2.-1.;
	float d=dot(q,q);
	if(d>1.){discard;}
	float sum=0.;
	for(int k=0;k<7;k++){
		float z=float(k)*.26-.78;
		float n=fb(q*2.6+vec2(z*1.8,age*1.24)+fb(q*4.7+age));
		sum+=max(0.,n-.28-.30*(d+z*z))*.56;
	}
	ALBEDO=mix(vec3(.32,.21,.58),vec3(.57,.19,.11),hot)*(.55+sum);
	ALPHA=clamp(sum,0.,.66)*(1.-smoothstep(.4,1.,age))*smoothstep(0.,.13,age)*(1.-d)*smoothstep(0.,.50,height)*.78;
}
