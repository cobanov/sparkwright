shader_type spatial;
render_mode unshaded, cull_disabled,depth_draw_never,blend_mix;
#include "../storm/noise.gdshaderinc"
uniform float clock;
uniform int style;
uniform vec3 tone;
uniform vec3 strike;
uniform float elapsed;
varying vec3 radial;
void vertex(){radial=normalize(VERTEX);}
void fragment(){
	vec3 n=normalize(radial);
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.4);
	float wave=length(n-strike);
	float cloud=fb(vec2(n.x*3.8+n.z*1.6,n.y*4.+clock*1.3));
	float pulse=exp(-49.*(wave-elapsed*3.6)*(wave-elapsed*3.6))*(1.-smoothstep(.12,.52,elapsed));
	float hot=exp(-wave*wave*6.-elapsed*4.);
	float phase=clock*.22;
	vec2 p=vec2(atan(n.z,n.x)+phase,asin(clamp(n.y,-1.,1.)));
	float nearest=99.;
	float second=99.;
	for(int k=-1;k<=1;k++){
		float row=round(p.y*5.1)+float(k);
		float cells=max(1.,round(31.*cos(row/5.1)));
		float dx=abs(fract(p.x*cells/6.283185+.5*row+.5)-.5);
		float dy=p.y*5.1-row;
		float d=dx*dx+dy*dy;
		second=min(second,min(max(nearest,d),(1.-dx)*(1.-dx)+dy*dy));
		nearest=min(nearest,d);
	}
	float edge=exp(-abs(second-nearest)*22.);
	float shine=pow(max(0.,dot(reflect(-VIEW,NORMAL),normalize(vec3(-.64,.53,.5)))),67.);
	float opacity=FRONT_FACING?1.:.37;
	vec3 col=tone*(.17+.3*cloud+1.26*rim+edge*(.31+.32*cloud));
	if(style==12)col+=vec3(1.85,.66,.11)*(hot+1.23*pulse)*(.54+1.24*edge);
	else col+=tone*.73*pow(.5+.5*sin(35.*cloud+clock*4.),6.);
	ALBEDO=col+vec3(.65,.82,.97)*shine;
	ALPHA=opacity*clamp(.22+.74*rim+.39*edge+.24*cloud+hot+pulse,.08,.94);
}
