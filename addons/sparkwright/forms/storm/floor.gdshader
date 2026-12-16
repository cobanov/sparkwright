shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
#include "res://addons/sparkwright/forms/motion.gdshaderinc"
#include "res://addons/sparkwright/forms/storm/noise.gdshaderinc"
void vertex(){
	VERTEX=vec3((UV.x-.5)*10.,.016,(UV.y-.5)*10.);
}
void fragment(){
	vec4 phase=motion_age();
	vec2 p=(UV-.5)*10.;
	float r=length(p);
	float age=max(phase.y,0.);
	float compress=smoothstep(0.,1.,phase.z);
	float radius=(.12+2.78*(1.-exp(-6.*age)))*(1.-.94*compress);
	float n=fb(p*4.+sw_clock*.73);
	float d=abs(r-radius+.25*(n-.5));
	float arc=exp(-d*39.)+exp(-d*6.)*.29;
	float arc2=exp(-abs(r-radius*.88-.09*n)*55.);
	float mask=step(0.,phase.y)*(1.-smoothstep(.0,.07,phase.w));
	vec3 ion=vec3(.44,.23,1.);
	vec3 col=ion*mask*(arc+arc2*.53)*(.07+pow(n,3.)*9.);
	col+=ion*exp(-r*1.3)*mask*(.26+.54*compress);
	col+=ion*exp(-abs(r-4.*max(0.,phase.w))*9.)*step(0.,phase.w)*exp(-max(0.,phase.w)*4.)*3.;
	float g=fb(p*7.);
	float cut=abs(p.y+.28*p.x+.39*(g-.5))+.116*abs(p.x)+.57*max(0.,abs(p.x)-1.47);
	float heat=smoothstep(-.05,.045,phase.w)*(1.-smoothstep(.53,1.,phase.w));
	col+=vec3(1.,.087,.014)*heat*exp(-cut*6.)*3.;
	col+=vec3(1.,.44,.09)*heat*max(0.,1.-cut*3.2)*8.*g;
	ALBEDO=col*strength;
	ALPHA=sw_alpha;
}
