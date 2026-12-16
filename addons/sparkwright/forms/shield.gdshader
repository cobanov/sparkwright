shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
#include "res://addons/sparkwright/forms/motion.gdshaderinc"
instance uniform float hold_guard = 0.0;
instance uniform float hit_x = 0.0;
instance uniform float hit_y = 0.0;
varying vec2 rest;
varying float fade;
varying float seed;
varying float kind;
varying float radial;
varying float dist_hit;

mat2 spin(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

void vertex(){
	vec4 phase=motion_age();
	vec2 hit=vec2(hit_x,hit_y);
	hit/=max(1.,length(hit)/.88);
	float seconds=phase.z*span.z;
	seed=fract(sin(dot(UV2,vec2(21.171,37.383))+2.)*1931.7);
	kind=step(5.,UV2.y);
	rest=UV2+UV*.103;
	radial=length(UV2);
	dist_hit=length(rest-hit);
	if(kind<.5){
		float lock=smoothstep(0.,.41,phase.x-radial*.49-.07*seed);
		float d=length(UV2-hit);
		float age=(1.-hold_guard)*max(0.,phase.w*2.03-.165*d-.055*seed);
		float dip=sw_recoil(seconds,d);
		float ripple=sw_wave(seconds,d);
		float angle=(1.-lock)*(1.5+seed);
		vec2 dir=normalize(UV2-hit+vec2(.0001));
		vec2 xy=spin(angle)*UV2*(1.+.72*(1.-lock)-.038*dip);
		vec3 center=vec3(xy,sw_cap(radial)-.24*dip+.032*ripple-(1.-lock)*.58);
		float roll=age*(2.8+seed*6.)+(1.-lock)*3.;
		vec3 offset=vec3(UV*.103,sw_cap(length(rest))-sw_cap(radial));
		offset.yz=spin(roll)*offset.yz;
		offset.xz=spin(roll*(seed-.55)*3.)*offset.xz;
		offset.xy=spin(angle+age*(seed-.5)*4.)*offset.xy;
		center.xy+=dir*age*(.23+.86*seed);
		center.y+=sw_fall(age,.34+seed*.85,gravity);
		center.z+=age*(seed*1.8-.95);
		fade=sqrt(lock)*(1.-smoothstep(.55,1.28+.43*seed,age));
		VERTEX=center+offset*lock;
	}else{
		float i=UV2.x;
		float age=seconds-.08*seed;
		float theta=i*2.39996;
		float speed=.55+2.8*seed;
		vec3 ray=vec3(cos(theta),sin(theta),.2+.8*fract(i*.382));
		vec3 p=vec3(hit,sw_cap(length(hit)))+ray*speed*max(0.,age);
		p.y-=gravity*.5*age*age;
		vec2 size=vec2(.022+.056*seed,.004+.006*seed);
		p.xy+=spin(theta)*(UV*2.-1.)*size;
		VERTEX=p;
		fade=step(0.,age)*(1.-smoothstep(.04,.28+.47*seed,age));
	}
}

float band(float x,float w){
	return 1.-smoothstep(w,w+max(.001,fwidth(x)),abs(x));
}

void fragment(){
	vec4 phase=motion_age();
	float seconds=phase.z*span.z;
	vec3 ice=vec3(.06,.73,1.);
	vec3 gold=vec3(1.,.48,.105);
	vec3 col;
	if(kind>.5){
		vec2 q=abs(UV*2.-1.);
		col=mix(ice,gold,step(.26,seed))*4.*max(0.,1.-q.x-q.y);
	}else{
		vec2 q=abs(UV);
		float edge=.866025-max(q.y,dot(q,vec2(.866025,.5)));
		float r=length(rest);
		float theta=atan(rest.y,rest.x+.00001);
		float wave=sw_wave(seconds,dist_hit);
		float flash=exp(-dist_hit*11.-max(0.,seconds)*13.)*step(0.,seconds);
		float reveal=smoothstep(0.,.36,phase.y-r*.43);
		float sweep=exp(-abs(r-phase.y*1.55)*27.);
		float heat=step(0.,seconds)*smoothstep(.0,.4,seconds)*exp(-2.*max(0.,phase.w*2.03-.15*dist_hit));
		heat*=mix(1.,1.-smoothstep(.25,.65,seconds),hold_guard);
		float wire=band(edge,.019)+.27*exp(-edge*9.);
		float ticks=step(.76,cos(theta*72.+sw_clock*.9))*band(r-.727,.021);
		float glyph=band(r-.78,.004)+band(r-.685,.002)+ticks;
		float star=.19+.34*pow(abs(cos(theta*3.)),9.);
		glyph+=band(r-star,.004)+band(r-.145,.006)+band(r-.11,.002);
		float rim=step(.79,radial)*band(edge-.10,.014);
		float crack=band(edge-.04,.018)*heat*(.5+seed);
		col=vec3(.009,.055,.17)*(.63+seed+.34*sin(sw_clock*3.+seed*9.));
		col+=ice*(wire*(.26+.25*seed+1.25*sweep+wave)+sweep*.40+rim*.72);
		col+=gold*(glyph*reveal*(1.15+.55*sin(theta*6.+sw_clock))+crack*2.6);
		col+=vec3(.54,.91,1.)*(wave*.96+flash*5.);
		col+=gold*exp(-r*21.)*reveal*3.;
	}
	ALBEDO=col*strength;
	ALPHA=fade*sw_alpha;
}
