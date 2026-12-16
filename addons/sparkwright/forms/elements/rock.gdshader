shader_type spatial;
#include "../storm/noise.gdshaderinc"
uniform float heat;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 p=local.xy+local.z*.72;
	float n=fb(p*6.);
	float edge=abs(n-.48+.14*sin(p.y*16.));
	ALBEDO=mix(vec3(.086,.039,.023),vec3(.42,.21,.076),n);
	ROUGHNESS=.86;
	EMISSION=vec3(1.7,.47,.045)*heat*exp(-edge*62.);
}
