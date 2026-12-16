shader_type spatial;
#include "../storm/noise.gdshaderinc"
uniform vec3 accent;
uniform float intensity;
uniform float tide_time=-1.;
void fragment(){
	vec2 p=(UV-.5)*42.;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float n=fb(p*3.);
	float edge=max(abs(fract(p.x)-.5),abs(fract(p.y)-.5));
	float lines=1.-smoothstep(.473,.499,edge);
	float circle=1.-smoothstep(.009,.025,abs(r-3.93));
	float rim=1.-smoothstep(.016,.038,abs(r-4.25));
	float ticks=step(.82,cos(64.*a))*(1.-smoothstep(.043,.068,abs(r-4.09)));
	float glyph=1.-smoothstep(.008,.02,abs(r-1.14-.66*abs(cos(a*4.))));
	float fade=1.-smoothstep(4.4,7.8,r);
	ALBEDO=vec3(.063,.084,.131)*(.59+n*.6)*lines*fade;
	ALBEDO+=vec3(.32,.19,.066)*(circle+rim+ticks+.26*glyph);
	EMISSION=accent*(.08+intensity*.57)*(circle+ticks+.26*glyph);
	METALLIC=.34;
	ROUGHNESS=.38+n*.33;
	if(tide_time>=0.){
		for(int i=0;i<2;i++){
			float t=tide_time-(i==0?.05:2.93);
			if(t<0.) continue;
			vec2 q=p-vec2(i==0?-1.23:2.86,0.);
			float dist=length(q);
			float extent=i==0?1.55:1.95;
			ALBEDO*=i==0?1.-.42*smoothstep(0.,.46,t)*(1.-smoothstep(3.2,3.9,t)):1.;
			float wet=smoothstep(0.,.39,t)*(1.-smoothstep(i==0?2.24:.61,i==0?3.08:1.06,t));
			float pool=1.-smoothstep(.12,extent,dist+.32*(n-.5));
			float front=i==0?mod(t*1.9,2.55):t*2.55;
			float wave=dist-front+.105*(n-.5);
			float rings=exp(-abs(wave)*28.)+.42*exp(-abs(wave+.17)*52.);
			float light=pool*wet;
			ROUGHNESS=mix(ROUGHNESS,.09,light);
			EMISSION+=wet*vec3(.008,.26,.33)*(rings*(1.-smoothstep(1.5,2.46,dist))+.64*pool*n);
		}
	}
}
