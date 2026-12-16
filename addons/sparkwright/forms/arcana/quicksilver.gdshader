shader_type spatial;
render_mode specular_schlick_ggx;
uniform float clock;
float shape(vec3 d){
	vec3 p=d*3.6;
	float f=sin(p.x+clock*2.)*cos(p.y-clock*1.7)+sin(p.z+clock*1.6)*cos(p.x)+sin(p.y+clock)*cos(p.z);
	float spike=pow(max(0.,f*.67),4.);
	return 1.+.146*f+.41*spike;
}
void vertex(){
	if(INSTANCE_ID==0){
		vec3 d=normalize(VERTEX);
		vec3 x=normalize(cross(d,abs(d.y)<.92?vec3(0,1,0):vec3(1,0,0)));
		vec3 y=cross(d,x);
		float r=shape(d);
		vec3 px=normalize(d+x*.005);
		vec3 py=normalize(d+y*.005);
		VERTEX=d*r;
		NORMAL=normalize(cross(px*shape(px)-VERTEX,py*shape(py)-VERTEX));
	}
}
void fragment(){
	ALBEDO=vec3(.69,.78,.89);
	METALLIC=1.;
	ROUGHNESS=.091;
	CLEARCOAT=.38;
	CLEARCOAT_ROUGHNESS=.064;
}
