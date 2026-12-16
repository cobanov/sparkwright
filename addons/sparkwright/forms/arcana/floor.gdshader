shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D slate_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_arm : filter_linear_mipmap, repeat_enable;
#include "../storm/noise.gdshaderinc"
uniform vec3 ink;
uniform float power;
uniform float time;
uniform int style;
varying vec2 ground;
void vertex(){ground=VERTEX.xz;}
void fragment(){
	vec2 p=ground;
	float r=length(p);
	float a=atan(p.y,p.x+.0001);
	float f=fb(p*1.6);
	float m=fb(p*10.+f);
	float bevel=exp(-abs(r-3.32)*142.)+.47*exp(-abs(r-3.24)*151.);
	float ticks=step(.955,cos(a*96.))*(1.-smoothstep(.031,.044,abs(r-3.41)));
	vec2 tex=UV*5.3;
	vec3 base=texture(slate_color,tex).rgb;
	vec3 arm=texture(slate_arm,tex).rgb;
	float fade=1.-smoothstep(3.2,10.8,r);
	float wet=clamp(power,0.,1.)*(1.-smoothstep(.6,3.43,r))*(.47+.52*smoothstep(.16,.74,m));
	float pool=exp(-.38*r*r);
	if(style==5 || style==14 || style==17 || style==27){pool=0.;wet=0.;}
	vec3 color=vec3(.22,.14,.073)*(bevel+ticks)*.48;
	color+=ink*power*(.12*bevel+.14*ticks);
	if(style==3 || style==22){
		float crack=abs(sin(5.*a+1.86*f+.4*m))*r;
		color+=ink*power*(2.3*exp(-crack*14.)+.52*exp(-crack*2.))*(1.-smoothstep(.4,3.1,r));
	}
	if(style==5){
		for(int j=0;j<4;j++){
			float k=float(j);
			float dt=time-.74-k*.29;
			vec2 delta=p-vec2((k-1.5)*1.36,.49*sin(k*4.));
			float radius=length(delta);
			float warm=step(0.,dt)*exp(-max(0.,dt)*3.);
			float seam=abs(sin(5.*atan(delta.y,delta.x+.0001)+2.*f+.61*m))*radius;
			color+=ink*warm*exp(-radius*2.)*(.64+2.7*exp(-seam*22.));
		}
	}
	if(style==4 || style==17 || style==24){
		float wave=fract(r*1.32-time*1.8+.084*m);
		color+=ink*power*.48*exp(-abs(wave-.5)*29.)*exp(-.47*r);
	}
	if(style==9 || style==11 || style==13 || style==24 || style==28 || style==29){
		float rot=a+time*.17;
		float rays=abs(sin(rot*16.));
		float outer=exp(-abs(r-2.05)*98.)+.37*exp(-abs(r-2.15)*99.);
		float stars=abs(abs(sin(rot*8.))*.14+abs(r-1.94)-.14);
		float glyph=exp(-stars*98.)+.5*step(.92,rays)*smoothstep(1.72,1.81,r)*(1.-smoothstep(1.99,2.03,r));
		color+=ink*power*(outer*.45+.58*glyph);
	}
	if(style==12 || style==21 || style==27){
		vec2 h=p*1.52;
		vec2 tile=vec2(1.732,1.);
		vec2 h1=mod(h,tile)-tile*.5;
		vec2 h2=mod(h+tile*.5,tile)-tile*.5;
		vec2 cell=abs(dot(h1,h1)<dot(h2,h2)?h1:h2);
		float edge=max(dot(cell,vec2(.866,.5)),cell.y);
		color+=ink*power*exp(-abs(.49-edge)*87.)*(.14+.63*exp(-abs(r-mod(time*2.12,3.6))*4.))*(1.-smoothstep(2.,3.58,r));
	}
	float shadow=(style==8 || style==20 || style==6 || style==12 || style==21 || style==19) ? .68*min(1.,power*2.6)*exp(-1.32*r*r) : 0.;
	ALBEDO=(1.-shadow)*base*vec3(.17,.22,.32)*fade*(1.-.4*wet);
	NORMAL_MAP=texture(slate_normal,tex).rgb;
	NORMAL_MAP_DEPTH=.72;
	ROUGHNESS=mix(clamp(.22+.51*arm.g,.28,.85),.17,wet);
	AO=arm.r;
	METALLIC=.04+.71*min(1.,bevel+ticks);
	SPECULAR=.22*fade*(1.-shadow);
	EMISSION=color*.68+vec3(.003,.006,.013)*smoothstep(2.,6.,r)
		+ink*(1.-shadow)*pool*power*(.014+.16*base)*arm.r;
}
