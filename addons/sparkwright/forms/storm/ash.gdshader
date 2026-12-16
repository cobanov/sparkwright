shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float age=0.;
uniform bool stone=false;
varying float brightness;
void vertex(){
	vec3 seed=INSTANCE_CUSTOM.xyz;
	float t=max(0.,age-.13*seed.z);
	float life=1.-smoothstep(.42,.85+.64*seed.y,t);
	vec3 p=VERTEX;
	p*=life;
	p.xy=mat2(vec2(cos(t*8.),sin(t*8.)),vec2(-sin(t*8.),cos(t*8.)))*p.xy;
	vec3 center=MODEL_MATRIX[3].xyz;
	vec3 drift=normalize(center-vec3(.23,1.,0.)+seed-.5);
	vec3 shift=drift*(.3+2.7*seed.z)*t;
	shift.x+=t*(.42+1.43*seed.x);
	shift.y+=t*(.6+2.2*seed.y)-t*t*2.1;
	if(stone){
		shift.y=t*(1.35+seed.y*4.4)-t*t*5.;
		shift.xz=vec2(cos(seed.x*TAU),sin(seed.x*TAU))*t*(.52+2.8*seed.z);
	}
	shift.y=max(.04-center.y,shift.y);
	VERTEX=p+mat3(inverse(MODEL_MATRIX))*shift;
	brightness=(.4+.6*seed.z)*life;
}
void fragment(){
	ALBEDO=stone ? vec3(.048,.027,.06)+vec3(.58,.115,.04)*pow(1.-abs(dot(NORMAL,VIEW)),4.) : mix(vec3(.69,.18,1.),vec3(3.,.39,.045),brightness)*2.;
}
