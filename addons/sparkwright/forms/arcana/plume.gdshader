shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_mix;
uniform sampler3D field : repeat_enable, filter_linear;
uniform sampler2D depth_buffer : hint_depth_texture, filter_nearest;
uniform float clock;
uniform int style;
varying vec3 origin;
varying vec3 local;
varying float scale_z;
void vertex(){
	local=VERTEX;
	origin=inverse(MODELVIEW_MATRIX)[3].xyz;
	scale_z=length(MODELVIEW_MATRIX[2].xyz);
}
float gas(vec3 p){return textureLod(field,p*(1./48.),0.).r-.5;}
float ramp(float x){return 1.-pow(1.-clamp(x,0.,1.),3.);}
void fragment(){
	vec3 ray=normalize(local-origin);
	vec3 size=vec3(2.12,1.88,2.12);
	vec3 inv=1./(ray+vec3(.000001));
	vec3 lo=(-size-origin)*inv,hi=(size-origin)*inv;
	vec3 near3=min(lo,hi),far3=max(lo,hi);
	float entry=max(0.,max(max(near3.x,near3.y),near3.z));
	float z=textureLod(depth_buffer,SCREEN_UV,0.).r;
	vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float stop=length(scene.xyz)/max(.00001,abs(scene.w)*scale_z);
	float end=min(stop,min(min(far3.x,far3.y),far3.z));
	if(end<=entry)discard;
	float age=clock-.74;
	float life=smoothstep(.0,.18,age)*(1.-smoothstep(1.13,2.11,age));
	float spread=ramp(age/.73);
	float head=.26+1.39*spread+.36*age;
	float step_size=(end-entry)/48.;
	float jitter=.5+.45*(fract(41.321*fract(dot(FRAGCOORD.xy,vec2(.1234,.5718))))-.5);
	float transmit=1.;
	vec3 sum=vec3(0.);
	for(int i=0;i<48;i++){
		vec3 p=origin+ray*(entry+(float(i)+jitter)*step_size)+vec3(0.,1.88,0.);
		float r=length(p.xz);
		float y=p.y;
		if(r>1.95||y<.01) continue;
		float shape;
		if(style==0){
			float cap=length(vec2((r-.74*spread)*.83,(y-head)*1.03))-.67*spread;
			float stem=r-(.54-.18*sin(3.1*y))*(1.-smoothstep(head-.35,head+.05,y))*spread;
			shape=-min(cap,stem);
		}else if(style==2){
			shape=.48*spread-length(vec2(r-1.03*spread,(y-.55)*.82));
		}else if(style==7){
			shape=.23+.1*y-length(p.xz-.23*vec2(sin(4.*y-5.*clock),cos(4.*y-5.*clock)));
			shape=min(shape,1.77-y);
		}else if(style==19){
			shape=.25-abs(length(p-vec3(0.,1.4,0.))-.89*spread);
		}else{
			shape=.61-r-.33*y;
		}
		if(shape<-.52)continue;
		vec3 lift=p*vec3(2.6,2.03,2.6)-vec3(.32,1.98,.07)*age;
		vec3 roll=vec3(gas(lift),gas(lift.zxy+8.2),gas(lift.yzx+17.7));
		vec3 stream=(p+.46*roll)*vec3(5.3,3.16,5.3)-vec3(0.,4.5*age,0.);
		float n=gas(stream)+.55*gas(stream.zxy*2.38-age*2.)+.26*gas(stream.yzx*5.13);
		float mass=shape+.58*n+.46*roll.x;
		float fade=life*(1.-smoothstep(1.66,2.,r))*(1.-smoothstep(3.1,3.71,y));
		float fire=smoothstep(-.08,.26,mass+.26*n-.17*roll.y);
		float cooling=smoothstep(.28,1.82,age+.54*(y-head)+.68*roll.z);
		float temp=clamp(fire*(1.-cooling)+.29*n-.18-.43*roll.y,0.,1.);
		float density=fade*smoothstep(-.16,.35,mass)*8.4;
		float absorb=1.-exp(-density*step_size);
		vec3 smoke=vec3(.028,.026,.034)*(.81+roll.y+.6*n)+vec3(.121,.021,.004)*fire;
		float shade=gas(lift+vec3(-.54,.82,.31));
		float rim=smoothstep(-.24,.34,roll.x-shade);
		smoke=mix(smoke,vec3(.036,.046,.074)*(.28+rim),cooling);
		smoke*=.46+1.23*rim;
		vec3 hot=mix(vec3(.0),vec3(.67,.023,.002),smoothstep(.04,.52,temp));
		hot=mix(hot,vec3(2.82,.55,.019),smoothstep(.43,.88,temp));
		hot+=vec3(1.39,1.36,.58)*smoothstep(.79,1.,temp);
		if(style==0)hot*=1.-.94*smoothstep(.03,.41,y-head+.54*n+.31*roll.y);
		if(style==2) hot=vec3(2.85*temp,.073*temp,2.41*temp*temp);
		if(style==7||style==19||style==22) hot+=mix(vec3(.62,.032,.004),vec3(2.44,.58,.035),rim)*fire*(1.-.87*cooling);
		sum+=transmit*absorb*(smoke+hot);
		transmit*=1.-absorb;
		if(transmit<.01)break;
	}
	ALPHA=1.-transmit;
	ALBEDO=sum/max(.001,1.-transmit);
}
