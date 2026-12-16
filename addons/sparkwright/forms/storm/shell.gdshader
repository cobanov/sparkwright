shader_type spatial;
#include "res://addons/sparkwright/forms/storm/noise.gdshaderinc"
uniform float heat=0.;
uniform float erosion=0.;
uniform float energy=0.;
uniform float tick=0.;
varying vec3 coord;
void vertex(){coord=VERTEX;}
float split_cell(vec2 p){
	vec2 cell=floor(p);
	float a=10.;
	float b=10.;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 k=cell+vec2(float(x),float(y));
			vec2 d=k+.12+.76*vec2(hash2(k),hash2(k+61.))-p;
			float v=dot(d,d);
			b=min(b,max(a,v)); a=min(a,v);
		}
	}
	return sqrt(b)-sqrt(a);
}
void fragment(){
	vec2 p=(coord.xy+coord.z*vec2(.34,.61))*5.7;
	float fleck=n2(p*3.);
	float gate=fb(p*1.3)*.64+abs(1.27-coord.y)*.32;
	if(erosion>gate+.02){discard;}
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float edge=split_cell(p+fleck*.28);
	float fire=smoothstep(gate-.12,gate+.12,heat)*step(.001,heat);
	vec3 c=COLOR.rgb;
	ALBEDO=c*(1.-heat*.54);
	METALLIC=.29;
	ROUGHNESS=.45;
	EMISSION=vec3(1.,.13,.012)*fire*(.085+3.4*exp(-edge*17.))*(.62+fleck);
	EMISSION+=energy*vec3(.51,.32,1.)*(rim*3.0+.035+exp(-edge*38.)*.42)*(.86+.14*sin(48.*tick));
	EMISSION+=vec3(1.,.67,.19)*step(.925,c.r)*1.7;
}
