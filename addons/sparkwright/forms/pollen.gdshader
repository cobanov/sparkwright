shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
#include "res://addons/sparkwright/forms/motion.gdshaderinc"
varying float power;
varying float hue;
void vertex(){
	vec4 phase = motion_age();
	float t = sw_clock;
	float i=UV2.x;
	float a=fract(sin(i*32.17)*532.4);
	float b=fract(sin(i*17.71)*412.4);
	float c=fract(sin(i*61.91)*893.4);
	float age=clamp((phase.z-.35)*.6-.32*c,0.,3.);
	float r=.06+(.3+2.1*a)*smoothstep(0.,1.6,age);
	float y=.12+sw_fall(age,1.2*b+.42,gravity*.08846);
	float angle=i*2.4+t*(.4+c);
	float size=.017+.043*pow(b,5.);
	power=smoothstep(0.,.22,age)*(1.-smoothstep(1.1,2.9,age))*(.45+.45*sin(t*6.+i));
	if(UV2.y<.292){
		r=(.08+.26*b)*smoothstep(.25,1.,phase.x);
		y=.24+.27*c+.07*sin(i+t*3.);
		power=smoothstep(0.,.6,phase.y)*(1.-smoothstep(.02,.45,phase.w));
	}
	if(i<1.){
		r=.0; y=.42; size=.22+.07*sin(t*3.)+.38*sw_pulse(phase.z);
	}
	if(UV2.y>=.82){
		r=(.38+a*2.1)*(1.-smoothstep(0.,1.,phase.x));
		y=-.7+b*2.-.6*phase.x;
		power=smoothstep(0.,.35,phase.x)*(1.-smoothstep(.65,1.,phase.x));
	}
	power*=strength*sw_alpha*(1.-smoothstep(.65,1.,phase.w));
	hue=c;
	vec3 center=vec3(r*cos(angle),y,r*sin(angle));
	VERTEX=center+mat3(inverse(MODELVIEW_MATRIX))*vec3((UV-.5)*size*2.,0.);
}
void fragment(){
	vec2 p=abs(UV*2.-1.);
	float v=max(0.,1.-length(p));
	float star=pow(max(0.,1.-min(p.x,p.y)*7.),3.)*v;
	ALBEDO=mix(vec3(1.,.09,.21),vec3(1.,.68,.17),hue)*power*(5.*pow(v,4.)+star*1.6);
	ALPHA=1.;
}
