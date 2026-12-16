shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "../storm/noise.gdshaderinc"
uniform int kind;
uniform float clock;
void fragment(){
	float u=UV.x;
	float v=UV.y*2.-1.;
	float side=abs(v);
	float n=fb(vec2(9.*u-clock*3.9,v*1.8));
	float band=abs(v+.38*(n-.5));
	float trim=1.-smoothstep(.80,.96,side);
	float core=exp(-band*6.);
	float alpha=trim;
	vec3 color;
	if(kind==0){
		float edge=side+.82*(n-.5);
		alpha=(1.-smoothstep(.5,.96,edge))*trim;
		color=mix(vec3(2.4,.024,.002),vec3(3.4,.76,.024),clamp(1.1-edge*1.41,0.,1.));
		color+=vec3(1.7,1.35,.32)*core;
	}else if(kind==1){
		float crest=1.-smoothstep(.025,.16,abs(v-.58+.42*(n-.5)));
		float foam=smoothstep(.55,.75,n+.19*side);
		color=mix(vec3(.006,.102,.39),vec3(.02,1.02,1.43),n+v*.27);
		color+=vec3(.61,1.13,1.32)*(crest+.72*foam);
		alpha*=.82+.16*n;
	}else if(kind==2){
		float thread=exp(-abs(band-.67)*34.);
		color=vec3(.57,1.22,1.06)*(.55+core+thread);
		alpha*=.14+.73*core+.42*thread;
	}else{
		color=mix(vec3(.27,.09,.035),vec3(1.9,.83,.12),core);
		alpha*=n;
	}
	ALBEDO=color;
	ALPHA=alpha*COLOR.a*smoothstep(0.,.08,u)*(1.-smoothstep(.94,1.,u));
}
