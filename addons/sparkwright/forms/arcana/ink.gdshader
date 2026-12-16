shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_never, blend_mix;
#include "../storm/noise.gdshaderinc"
uniform float clock;
uniform int style;
varying vec3 wp;
void vertex(){wp=VERTEX;}
void fragment(){
	float k=UV2.y;
	float u=UV.x,v=UV.y*2.-1.;
	float e=UV2.x;
	vec3 c=COLOR.rgb;
	float a=COLOR.a;
	vec2 q=UV*2.-1.;
	float r=length(q);
	vec3 outc=c;
	if(k<.5){
		// Lit filament with a fast core, a dark edge and cracks in the penumbra.
		float n=fb(vec2(7.*u-3.*clock,v*1.8+wp.y*.54));
		float h=abs(v+.25*(n-.5));
		float line=exp(-h*10.);
		float cuts=smoothstep(.2,.7,n+.2*abs(v));
		vec3 fringe=mix(c*c,c.brg,.105)*.28;
		vec3 mantle=mix(fringe,c*(.94+.37*n),1.-smoothstep(.02,.89,h));
		outc=mantle+line*(1.18*c+.66*sqrt(c)+vec3(.33));
		a*=(1.-smoothstep(.28,.99,h+.44*(n-.45)))*(.68+.32*cuts);
	}else if(k<1.5){
		float core=exp(-r*r*53.);
		outc=mix(c*c*.37,c,exp(-r*r*7.))+core*(1.53*c+.71*sqrt(c)+vec3(.44));
		float star=exp(-abs(q.x*q.y)*116.)*(1.-smoothstep(.0,.87,r));
		if(style!=0 && style!=2 && style!=3 && style!=5 && style!=22)outc+=star*c*.89;
		a*=pow(max(0.,1.-r*r),3.);
	}else if(k<2.5){
		// Rolling mottled clouds, warm inner folds, soft outskirts.
		vec2 p=q*1.31+vec2(wp.x*1.37,wp.y*.65-clock*1.4);
		p+=vec2(.49*sin(wp.y*5.+clock),.37*cos(4.*wp.x+clock));
		float n=fb(p+fb(p*1.7+clock)*1.8);
		float f=fb(p*3.3+n*1.7);
		float d=1.-r+.81*(n-.56)+.33*(f-.55);
		float hot=smoothstep(.36,1.16,d-.3*q.y+.29*f);
		outc=mix(vec3(.006,.005,.016),c*(.42+1.83*hot),smoothstep(.04,.86,d+f*.36));
		outc+=vec3(1.,.56,.14)*pow(hot,5.)*min(1.,c.r*1.8);
		outc*=.54+.8*smoothstep(.22,.79,f);
		a*=smoothstep(.05,.45,d)*(1.-smoothstep(.71,1.,r));
	}else if(k<4.5){
		float n=fb(vec2(u*3.-clock*1.4,v*3.)+wp.xz*.8);
		float vein=exp(-abs(v)*25.)+.3*pow(.5+.5*sin(v*38.+u*11.),6.);
		outc=c*(.085+.64*n+vein*.57+.47*abs(v))+vec3(.68,.44,.35)*pow(u,5.)*.54;
		if(style==7){
			float shaft=exp(-abs(v+.14*sin(u*3.14))*24.);
			float threads=pow(.5+.5*cos(99.*u-13.*abs(v)+n),5.);
			vec3 tint=mix(vec3(.32,.008,.017),vec3(1.32,.18,.008),smoothstep(.0,.64,u));
			outc=mix(tint,vec3(1.76,.93,.24),smoothstep(.54,1.,u)*(.61+.38*threads));
			outc+=vec3(1.,.54,.06)*(.16*threads+.64*shaft+.18*abs(v));
			a*=1.-smoothstep(.72,1.,abs(v)+threads*.21);
		}
		a*=1.-smoothstep(.91,1.,abs(v));
	}else if(k<5.5){
		float h=sqrt(max(0.,1.-r*r));
		vec3 n=vec3(q.x,-q.y,h);
		float f=fb(q*3.7+vec2(clock,-clock));
		float edge=pow(1.-h,1.44);
		float glint=pow(max(0.,dot(n,normalize(vec3(-.45,.58,.65)))),55.);
		outc=c*(.018+f*f*.46+edge*2.6)+vec3(.97,.99,1.)*glint*.8;
		float storm=fb(q*6.3+f*3.2-clock*.62);
		float swirl=1.-smoothstep(.002,.046,abs(storm-.55));
		outc+=c*(swirl*.43+pow(storm,3.)*.79)*(1.-edge);
		a*=1.-smoothstep(.962,1.,r);
	}else if(k<6.5){
		float n=fb(vec2(u*4.-clock,v*2.));
		outc=mix(c*c*.22,c*(.54+.71*n),smoothstep(-.94,.61,v));
		outc+=sqrt(c)*1.24*smoothstep(.64,.96,v);
		a*=(1.-smoothstep(.87,1.,abs(v)))*(.52+.48*n);
	}else{
		outc=c;
		a*=1.-smoothstep(.9,1.,r);
	}
	float body=0.;
	if(k>1.5 && k<2.5){
		body=.065;
		NORMAL=normalize(vec3(q.x,-q.y,sqrt(max(.001,1.-r*r))));
	}else if(k>3.5 && k<4.5){
		body=style==8 || style==18 || style==24 ? .43 : .22;
		vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		NORMAL=normalize(n*sign(dot(n,VIEW))+vec3(.19*v,-.12*v,.08));
	}else if(k>4.5 && k<5.5){
		body=.51;
		NORMAL=normalize(vec3(q.x,-q.y,sqrt(max(.001,1.-r*r))));
	}
	ROUGHNESS=k>4.5?.14:.47;
	SPECULAR=.57*body;
	ALBEDO=c*body*.71;
	vec3 hdr=outc*e*(1.-body*.73);
	// Compress highlights with a common scale to preserve hue.
	float peak=max(hdr.r,max(hdr.g,hdr.b));
	EMISSION=hdr/(1.+.21*max(0.,peak-1.42));
	if(style==3 && k>1.5 && k<2.5)a*=smoothstep(-.42,.56,-q.y);
	ALPHA=clamp(a,0.,1.);
}
