shader_type spatial;
#include "noise.gdshaderinc"
void fragment(){
	vec2 p=UV*96.;
	vec2 a=abs(fract(p)-.5);
	float g=1.-smoothstep(.48,.499,max(a.x,a.y));
	float r=length(p-48.);
	float wear=fb(p*2.4);
	float trim=1.-smoothstep(.015,.036,abs(r-5.8));
	ALBEDO=vec3(.05,.05,.081)*(.6+.5*hash2(floor(p)))*g*(.5+wear)+vec3(.23,.145,.075)*trim;
	ALBEDO*=1.-smoothstep(5.,12.,r);
	ROUGHNESS=.38+.46*wear;
	METALLIC=.44;
}
