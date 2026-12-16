shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "../storm/noise.gdshaderinc"
uniform sampler2D stone_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform int style;
uniform float clock;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(n,VIEW)<0.)n=-n;
	NORMAL=n;
	vec3 color=COLOR.rgb;
	// Local facet coordinates keep the material attached to each moving plate.
	vec2 uv=vec2(UV.x*.41,UV.y*1.17);
	float g=fb(uv*8.);
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float border=1.-smoothstep(.004,.021+fwidth(edge),edge);
	float grazing=pow(1.-abs(dot(n,VIEW)),3.);
	if(style==8){
		float u=UV.x;
		float across=abs(UV.y*2.-1.);
		float ridge=pow(.5+.5*cos(across*48.-u*13.+g*3.),5.);
		float edge=pow(across,6.)+.56*smoothstep(.83,1.,u);
		float vein=exp(-across*21.);
		vec3 pigment=mix(vec3(.092,.001,.038),color,smoothstep(.08,.81,u+.11*g));
		pigment=mix(pigment,vec3(1.,.32,.23),.38*smoothstep(.67,1.,u));
		ALBEDO=pigment*(.19+.35*u+.17*ridge)+vec3(.2,.056,.03)*vein;
		ROUGHNESS=.39+.21*g;
		BACKLIGHT=pigment*(.06+.39*u);
		EMISSION=pigment*(.022+.23*edge+.13*vein+.05*ridge);
	}else if(style==3 || style==22 || style==5){
		vec3 arm=texture(stone_arm,uv).rgb;
		vec3 base=texture(stone_color,uv).rgb;
		vec3 detail=texture(stone_normal,uv).xyz*2.-1.;
		vec3 t=normalize(cross(n,abs(n.y)<.94?vec3(0,1,0):vec3(1,0,0)));
		NORMAL=normalize(n+t*detail.x*.38+cross(n,t)*detail.y*.38);
		ALBEDO=mix(vec3(.03,.014,.01),base*vec3(.66,.46,.33),.93);
		ROUGHNESS=clamp(arm.g,.47,.97);
		AO=arm.r;
		float root=pow(1.-UV.y,4.);
		float lava=(1.-smoothstep(.015,.072,abs(g-.46)))*root;
		EMISSION=vec3(1.,.16,.008)*(root*.43+lava*3.7)*(1.-smoothstep(1.25,2.79,clock));
	}else if(style==1 || style==23){
		vec2 p=uv*6.;
		float frost=fb(p*6.+g);
		float seam=abs(fract(p.x*.87+p.y*.4+.21*g)-.5);
		float veins=(1.-smoothstep(.002,.015+fwidth(seam),seam))*smoothstep(.42,.71,frost);
		float thickness=sin(UV.y*3.14159)*(.96+.63*grazing)+.43*(1.-UV.y);
		vec3 trans=exp(-vec3(4.6,1.43,.93)*thickness);
		ALBEDO=mix(vec3(.002,.032,.078),color,trans)*(.34+.52*g);
		ROUGHNESS=.055+.24*frost;
		SPECULAR=.31;
		CLEARCOAT=.37;
		CLEARCOAT_ROUGHNESS=.09;
		BACKLIGHT=color*.23;
		EMISSION=color*(.021+.23*grazing+.22*trans+.53*border+.84*veins)*(.4+.87*UV.y);
	}else{
		float brushed=n2(vec2(uv.x*218.,uv.y*5.));
		METALLIC=.92;
		ALBEDO=mix(color,vec3(.9,.81,.63),.18);
		ROUGHNESS=.15+.19*brushed;
		EMISSION=color*(.091+.27*grazing+.67*border);
	}
}
