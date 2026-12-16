extends "loom.gd"
const NAMES:=["Cinder Crown","Glacier Choir","Plasma Bloom","Fault Line","Tidal Bell","Starfall",
	"Event Horizon","Ember Seraph","Moon Lotus","Sun Gate","Stormroot","Sands of Time",
	"Prism Aegis","Mirror Passage","Twin Comets","Crosscut","Wind Spire","Koi Lanterns",
	"Briar Snare","Solar Prominence","Quicksilver","Faraday Cage","Lava Fountain","Glass Break",
	"Verdant Pulse","Polar Veil","Gravity Lens","Storm Relay","Blade Mandala","Astral Collapse"]
const PALETTE:=["ff5412 ffb62a","21c5ed bffff0","fd1876 9c3dfd","ff8c22 ffca59","109fe5 59ffe6","ff6923 ffe29b",
	"962af7 ff50be","ff550a ffcd45","ff559b ffdf85","ffae28 fff3ab","6477ff bbbaff","f29d43 66dfee",
	"117ce7 53f7ff","1072ed ffbd54","ff427a 27c5ff","ff1943 ffc88d","0edd99 b3ff86","ff661e fff1bc",
	"49ba64 fd4169","ff8512 ffdb47","7b9ad9 e4faff","954cff ff6aac","fc3811 ffa72e","24bddd d9fcff",
	"29de84 d6ff79","2de6b7 9a55ff","6a45ed 77d8ff","057eff ffd46a","fdbe42 66e0fe","4e77fe ff8b42"]
var a:Color
var b:Color
var t:float
var life:float
var hit:float
var age:float
const C:=Vector3(0,1.23,0)
const GOLD:=Color(1.,.46,.072)

func sat(x:float)->float:return clampf(x,0.,1.)
func rise(x:float)->float:return 1.-pow(1.-sat(x),3.)
func win(x:float,l:float,m:float,n:float,r:float)->float:return smoothstep(l,m,x)*(1.-smoothstep(n,r,x))
func rand1(i:float)->float:return fposmod(sin(i*78.347+3.2)*43758.6,1.)
func dir(q:float)->Vector3:return Vector3(cos(q),0,sin(q))
func face(q:float)->Vector3:return right*cos(q)+up*sin(q)
func tint(c:Color,alpha:float)->Color:return Color(c,sat(alpha))
# Keep contact on the authored beat. Slow the gather, accelerate the release,
# then settle into the original tail without accumulating frame deltas.
const IMPACT:=[0,1,2,3,4,5,15,22,23,29]
@export var cast_light:=true
var lights:Array[OmniLight3D]=[]

func motion_time(id:int,s:float)->float:
	if id in IMPACT:
		if s<.74:
			return s-.085*sin(PI*s/.74)
		var u:=sat((s-.74)/.68)
		if id==5:return s
		return s+.086*sin(PI*u)*(1.-u)
	return s-.098*sin(PI*s/1.5)*win(s,0.,.38,2.08,3.)

func energy(id:int,s:float)->float:
	var attack:=id in IMPACT
	var peak:=.74 if attack else 1.12
	var sustain:=.32 if id in [8,12,17,20,24,25] else .53
	var tail:=maxf(0.,s-peak)
	var pulse:=smoothstep(peak-(.09 if attack else .37),peak,s)*exp(-tail*(6.4 if attack else 3.8))
	var prep:=.16*win(s,.14,.47,.54,.72) if attack else 0.
	return prep+sustain*win(s,peak-(.07 if attack else .9),peak,1.69,2.91)+pulse*(1. if attack else .42)

func illuminate(slot:int,p:Vector3,c:Color,strength:float):
	if not cast_light or strength<.006:return
	while lights.size()<=slot:
		var lamp:=OmniLight3D.new()
		lamp.omni_range=4.6
		lamp.light_specular=.67
		lamp.visible=false
		lights.append(lamp)
		add_child(lamp)
	var lamp:=lights[slot]
	lamp.position=p
	lamp.light_color=c.lightened(.042).linear_to_srgb()
	lamp.light_energy=strength
	lamp.visible=true

func arc(p:Vector3,r:float,c:Color,w:float,e:float=1.,x:Vector3=X,y:Vector3=Z,start:float=0.,span:float=TAU):
	if r<.003:return
	var path:=PackedVector3Array()
	for i in 57:
		var q:=start+span*i/56.
		path.append(p+(x*cos(q)+y*sin(q))*r)
	strip(path,w,c,e,0,0. if span==TAU else .48)

func flash(p:Vector3,r:float,c:Color,strength:float):
	if strength<.003:return
	orb(p,r*1.6,tint(c,.32*strength),2.2)
	orb(p,r*.55,tint(c,strength),4.)
	var streak:=PackedVector3Array([p-right*r*2.1,p,p+right*r*2.1])
	strip(streak,r*.075,tint(c,strength),3.)

func motes(p:Vector3,r:float,h:float,c:Color,count:int=62):
	for i in count:
		var u:=fposmod(rand1(i)+t*(.38+.31*rand1(i+41)),1.)
		var v:=i*2.4+u*.8
		var s:=sin(u*PI)*life
		orb(p+dir(v)*r*(.36+.74*rand1(i+9))+Y*h*u,(.025+.068*rand1(i+16))*s,c,2.5)

func burst(p:Vector3,dt:float,c:Color,count:int=84,speed:float=1.):
	for i in count:
		var s:=dt-rand1(i)*.13
		if s<=0.:continue
		var h:=rand1(i+71)
		var speed3:=(dir(i*2.4)*(.4+rand1(i+13)*2.9)+Y*(1.1+3.8*h))*speed
		var fall:=Y*4.2
		var end:=p+s*(speed3-fall*s)
		if end.y<.015:
			# Analytic first contact, followed by one damped rebound.
			var vy:=speed3.y
			var touch:=(vy+sqrt(vy*vy+16.8*maxf(0.,p.y-.015)))/8.4
			s-=touch
			end=p+touch*(speed3-fall*touch)
			speed3=Vector3(speed3.x*.63,(8.4*touch-vy)*.29,speed3.z*.63)
			end+=s*(speed3-fall*s)
			if end.y<.015:continue
		var fade:=1.-smoothstep(.28,.69+.51*h,dt-rand1(i)*.13)
		if fade<=0.:continue
		var start:=end-(speed3-fall*2.*s)*(.016+.068*rand1(i+7))
		strip(PackedVector3Array([start,start.lerp(end,.71),end]),(.012+.023*h)*fade,c,2.35)
		orb(end,.054*fade,c,2.)

func seal(r:float,c:Color,s:float,turn:float=0.,p:Vector3=O):
	if s<.02:return
	p+=Y*.035
	arc(p,r,tint(c,s),.027,1.4)
	arc(p,r*.82,tint(c,s),.014)
	arc(p,r*.57,tint(c,s),.017)
	for i in 12:
		var q:=turn+i*TAU/12.
		var v:=p+dir(q)*r*.91
		var d:=dir(q+PI/2.)*r
		var u:=dir(q)*r
		strip(PackedVector3Array([v-d*.062,v+u*.064,v+d*.062,v-u*.064,v-d*.062]),.018,tint(c,s),1.4,0,0.)
		if i%2==0:
			strip(PackedVector3Array([p+u*.79,p+dir(q+TAU/3.)*r*.79]),.012,tint(c,s),1.,0,0.)
		orb(v,.064,tint(c,s),2.)

func bolt(p:Vector3,q:Vector3,w:float,c:Color,seed:float,amp:float=.22):
	if w<.001:return
	var path:=PackedVector3Array()
	var along:=(q-p).normalized()
	var transverse:=along.cross(Y if absf(along.y)<.93 else X).normalized()
	var normal:=along.cross(transverse)
	var frame:=floorf(t*22.)
	for i in 31:
		var u:=i/30.
		var j:=seed+frame*37.+i
		var bend:=sin(10.2*u+t*5.3+seed)+.52*cos(21.*u-t*8.+seed*.66)
		var flex:=cos(u*13.-t*6.1+seed)
		var v:=transverse*(.51*bend+.76*(rand1(j)-.5))+normal*(.42*flex+.72*(rand1(j+1.7)-.5))
		path.append(p.lerp(q,u)+v*amp*sin(u*PI))
	strip(path,w*3.5,tint(c,.16),1.32)
	strip(path,w*.83,c,3.7)
	for j in 2:
		var start:=int(7.+j*8.+rand1(seed+j)*4.)
		var branch:=PackedVector3Array()
		var fork:=transverse*(1. if j==0 else -1.)+normal*cos(seed)
		for k in 9:
			var v:=k/8.
			branch.append(path[start+k]+fork*amp*v*(.76+.42*rand1(frame+k+j)))
		strip(branch,w*.35,c,2.12)
	orb(q,.096*minf(1.,w*22.),c,2.2)

func draw_spell(id:int,seconds:float,cam:Camera3D):
	style=id
	t=motion_time(id,seconds)
	clear_geometry()
	for lamp in lights:lamp.visible=false
	if cam==null:return
	begin(cam,t)
	var colorset=PALETTE[id].split(" ")
	a=Color(colorset[0]).srgb_to_linear()
	b=Color(colorset[1]).srgb_to_linear()
	life=win(t,.025,.74,2.13,2.94)
	age=t-.74
	hit=rise(age/.62)
	if t<.015 or t>=2.97:return
	if id in [0,2,7,19,22]:smoke(t)
	if id not in [5,14,17,20,27]:
		var lift:=.54+.81*hit if id in IMPACT else 1.12
		if id in [3,8,22]:lift=.66
		illuminate(0,Y*lift+Z*.29,a.lerp(b,.21),energy(id,t)*(.91 if id==8 else 4.9))
	match id:
		0: eruption()
		1: glacier()
		2: plasma()
		3: fault()
		4: tidal()
		5: starfall()
		6: eclipse()
		7: seraph()
		8: lotus()
		9: gate()
		10: root()
		11: hourglass()
		12: aegis()
		13: passage()
		14: twins()
		15: crosscut()
		16: wind()
		17: koi()
		18: briar()
		19: solar()
		20: mercury()
		21: cage()
		22: lava()
		23: fracture()
		24: verdant()
		25: veil()
		26: lens()
		27: relay()
		28: mandala()
		29: nova()
		_: pass
	submit()

func prime():
	var s:=win(t,0.,.48,.72,.84)
	if s>.001:
		arc(Y*.05,1.42+.19*sin(PI*sat(t/.39)) - 1.12*smoothstep(.26,.74,t),tint(a,s),.041,1.5)
		orb(Y*.18,.76*s,a,2.)
		for i in 21:
			var u:=fposmod(t*1.52+rand1(i),1.)
			orb(Y*(.15+1.5*u)+dir(i)*u*1.4,.065*s,b,2.)

func eruption():
	prime()
	if age<0.:return
	var h:=rise(age/.82)
	var fade:=1.-smoothstep(1.,2.17,age)
	var p:=Y*(.24+1.22*h+.26*age)
	arc(Y*.04,3.4*rise(age/1.12),tint(a,1.-smoothstep(.11,.85,age)),.14,2.)
	if not volumetric_fire:
		for i in 35:
			var u:=i/35.
			var loc:=p*u+dir(u*17.+t*3.)*.32*h
			var radius:=(.37+.43*u)*h*fade
			orb(loc,radius,tint(a.lerp(Color(.094,.038,.026),sat(age*.65)),.83),1.4,2)
		for i in 54:
			var q:=i*2.4
			var w:=rand1(i+4)*TAU+age*3.7
			var loc:=p+dir(q)*h*(.89+.44*cos(w)+.24*age)+Y*(.42*sin(w)+.3*rand1(i))
			var ash:=smoothstep(.28,1.56,age+.21*sin(w))
			var c:=a.lerp(b,.42*rand1(i+1)).lerp(Color(.035,.024,.035),ash)
			orb(loc,(.48+.54*rand1(i))*h*fade,c,.79-ash*.67,2)
	burst(O,age,b,134,1.28)
	flash(p,1.54,a,exp(-age*5.2))

func glacier():
	prime()
	arc(Y*.04,2.24*hit,tint(a,life),.053,1.8)
	for i in 35:
		var d:=dir(i*2.4)
		var u:=i/35.
		var s:=rise((age-u*.46)/.35)*(1.-smoothstep(1.27+u*.4,2.16,age))
		s*=1.+.075*win(age-u*.46,.14,.29,.3,.53)
		var base:=d*u*.99
		var top:=(d*u*(.72+rand1(i))+Y*(2.79-2.2*u)*(.62+.52*rand1(i+44)))*s
		shard(base,top,(.13+.19*rand1(i))*s,a.lerp(b,.67*rand1(i+1)),1.14,t,.37)
		orb(base+top,.039*s,b,2.)
	motes(O,2.,2.45,b)
	burst(O,age,b,72)
	flash(Y*.4,1.4,b,life*(1.-hit))

func plasma():
	prime()
	if age<0.:return
	var s:=hit*life
	var p:=Y*(.55+.42*hit)
	for i in (0 if volumetric_fire else 26):
		var q:=i*2.4
		orb(p+dir(q)*s*(.97+.35*rand1(i))+Y*.38*sin(q*5.),(.62+.46*rand1(i))*s,b,.39,2)
	for i in 11:
		var v:=p+dir(i*2.4+t)*s*1.46+Y*(rand1(i)-.4)
		bolt(p,v,.041*s,a,i,.38)
	arc(Y*.04,1.94*s,tint(a,life),.088,2.)
	shield(p,1.18*s,a,t)
	for i in 14:
		var height:=(i+.5)/7.-1.
		var q:=i*2.4+t*.88+.17*cos(t*3.+i)
		var end:=p+(dir(q)*sqrt(1.-height*height)+Y*height)*1.18*s
		bolt(p,end,.024*s,b.lerp(a,rand1(i)),i,.184)
		orb(end,.117*s,a,2.31)
	flash(p,.74,a,life)
	burst(p,age,a)

func fault():
	prime()
	for i in 17:
		var x:=(i-8)*.32
		var s:=rise((age-.095*abs(x))/.43)*life
		var d:=1. if x>0. else -1.
		var p:=Vector3(x,.03,d*.15)
		shard(p,Vector3(d*(.29+.77*rand1(i+8)),.47+rand1(i)*1.89,d*.57)*s,.39*s,Color(.33,.12,.054),.84,i,.62)
		for j in 3:
			var offset:=dir(j*1.98+i)*(.21+.45*rand1(j+i))
			shard(p+offset,Vector3(d*.36,.21+rand1(i*4+j)*.64,.17)*s,.19*s,Color(.35,.17,.062),.68,i+j,.53)
		orb(p,.54*s,a,2.)
		var dust:=win(age,.04,.31,.46,1.52)
		orb(p+Z*(.35+.78*hit)+Y*.32,.57*dust,tint(Color(.28,.133,.062),.39),.56,2)
	for i in 7:
		bolt(O,dir(i*.89)*2.86*hit,.038*life,b,i,.41)
	burst(O,age,b,111)
	flash(Y*.12,1.46,b,life*(1.-hit))

func tidal():
	prime()
	var s:=hit*life
	var h:=win(age,0.,.38,.6,1.58)
	for j in 3:
		var u:=age-j*.26
		if u>0.:arc(Y*.043,rise(u/1.96)*3.04,tint(a,life*(1.-smoothstep(.38,1.91,u))),.038)
	if h>.004:
		for j in 12:
			for i in 97:
				var q:=i*TAU/96.
				var crest:=1.21+.23*cos(q*7.+t)+.64*pow(absf(sin(q*6.+t*.72)),6.)
				if i>0:quad(pos.size()-2,face_indices)
				for k in 2:
					var u:=(j+k)/12.
					var r:=(.58+.91*hit+.54*u*u+.07*sin(q*7.+u*6.)+.049*sin(q*13.+u*4.+t*5.)*sin(PI*u))*s
					var v:=dir(q+.21*u)*r+Y*h*u*crest
					vertex(v,tint(a.lerp(b,u*u),.57+.43*u),i/12.,u,.83,6,(dir(q+.21*u)-Y*u*.72).normalized())
		for i in 72:
			var q:=i*TAU/72.
			var height:=1.21+.23*cos(q*7.+t)+.64*pow(absf(sin(q*6.+t*.72)),6.)
			var r:=(.58+.91*hit+.54+.07*sin(q*7.+6.))*s
			orb(dir(q+.21)*r+Y*h*height,.069*h,b,1.7)
	burst(O,age,b,136,1.31)

func starfall():
	for j in 4:
		var dt:=age-j*.29
		var p:=Vector3((j-1.5)*1.36,.08,.49*sin(j*4.))
		var path:=PackedVector3Array()
		for i in 26:
			var u:=i/25.
			var l:=maxf(0.,-dt+.4*(1.-u))
			path.append(p+Vector3(6.,7.,-1.)*l)
		illuminate(j,path[-1]+Y*.52,a.lerp(b,.28),win(dt,-.42,-.04,0.,.79)*(1.8+5.*exp(-absf(dt)*9.)))
		strip(path,.22*win(dt,-.72,-.23,.0,.35),a,2.)
		orb(path[-1],.33*win(dt,-.75,-.31,0.,.26),b,2.,2)
		if dt<=0.:continue
		arc(p,1.32*rise(dt/.71),tint(a,1.-smoothstep(.12,.89,dt)),.074,2.)
		for i in 8:orb(p+dir(i*2.4)*rise(dt/.45)*.47+Y*dt,.72*win(dt,0.,.12,.26,.96),a,1.,2)
		for k in 7:
			var rock:=dir(k*2.4)*(.46+rand1(k)*.32)
			var v:=p+rock*rise(dt/.49)+Y*maxf(0.,dt*(2.25+rand1(k)-4.1*dt))
			var size:=win(dt,0.,.13,.47,1.03)
			shard(v,(rock+Y*.42)*size*.31,.12*size,Color(.13,.046,.016),1.,k,.49)
		burst(p,dt,b,41,.88)
		flash(p,.97,b,exp(-dt*5.))

func eclipse():
	var p:=C+Y*.1
	var s:=life*(.94+.06*cos(t*5.))
	for j in 12:
		var path:=PackedVector3Array()
		for i in 39:
			var u:=i/38.
			var q:=j*TAU/12.+u*u*4.6-t*2.4+.18*cos(j*3.4+t*2.+u*5.)
			var r:=s*(.45+1.51*pow(1.-u,1.5))
			path.append(p+(right*cos(q)+up*.65*sin(q)+up*cos(q)*.17)*r)
		strip(path,s*(.061+.136*rand1(j)),a.lerp(b,rand1(j)*.75),.89,4)
	for i in 70:
		var u:=fposmod(t*.61+rand1(i),1.)
		var q:=i*2.4-u*3.5
		var v:=face(q)
		shard(p+(right*cos(q)+up*.53*sin(q))*(.54+2.25*(1.-u))*s,v*.18*s,.055*s,b,1.16,t)
	orb(p,.615*s,b,2.)
	orb(p,.55*s,Color.BLACK,1.,7)
	arc(p,.53*s,b,.032*s,2.1,right,up)

func seraph():
	var s:=rise((t-.4)/.72)*life
	var p:=C+Y*(.15+.36*s+.12*sin(t*5.))
	for side:float in [-1.,1.]:
		for j in 3:
			for i in 14:
				var f:=i/13.
				var grow:=rise((t-.32-.29*f-.086*j)/.47)*life
				var path:=PackedVector3Array()
				for k in 16:
					var u:=k/15.
					var x:=.11+(.73+2.37*f)*(1.-.22*j)*(.29+.71*u)
					var y:=.22+1.17*f-.53*f*f+.68*f*f*u-.86*u*(1.-f)-.23*j+.13*sin(u*PI)
					var lag:=t-.063*x-.041*j
					y+=x*(.21*win(lag,.48,.82,.86,1.18)-.16*win(lag,.9,1.26,1.31,1.8))
					y+=.169*x*sin(4.6*t-.71*x)+.06*sin(u*5.+f*4.)
					path.append(p+Vector3(x*side*grow,y*grow,.11*j+.23*sin(PI*u)))
				strip(path,(.103+.021*j)*grow,a.lerp(b,.035+.13*j),1.02,4,.7)
				if j==0:
					var age_tip:=fposmod(t*1.65+rand1(i),1.)
					var tip:=path[-1]+Vector3(.46*side,.56+rand1(i)*.45,0)*age_tip
					orb(tip,.073*grow*sin(PI*age_tip),b,2.15)
	for j in 3:
		var path:=PackedVector3Array()
		for i in 37:
			var u:=i/36.
			path.append(p*u+dir(t*6.+u*7.+j*2.1)*(.14+.22*(1.-u))*s)
		strip(path,.11*life,a,1.65)
	motes(O,2.38,2.92,b,96)
	orb(p,.51*s,a,2.)
	orb(p,.295*s,Color(.013,.003,.005),1.,7)
	arc(p,.32*s,b,.043*s,2.,right,up)

func lotus():
	var center:=Y*(.27+.18*life)
	for j in 4:
		var n:=16-j*3
		for i in n:
			var q:=TAU*i/n+j*2.4+t*.31
			var s:=rise((t-.1-.14*j-.1*sin(q))/.89)*life
			s*=1.+.087*win(t-.14*j,.6,.91,.95,1.46)
			petal(center,q,j,s,a.lerp(Color(1.,.39,.31),.12*j+.13*rand1(i)))
	for k in 19:
		var s:=win(t,.65,1.22,2.05,2.75)
		var v:=dir(k*2.4)*(.12+.19*rand1(k))+Y*(1.19+.22*rand1(k+8))
		var tip:=center+v*s
		strip(PackedVector3Array([center,center+v*.6*s,tip]),.013*s,b,1.73)
		orb(tip,.094*s,b,2.1)
	for i in 48:
		var u:=fposmod(t*.44+rand1(i),1.)
		var p:=dir(i*2.4+u*2.8)*(.61+1.59*u)+Y*(.36+2.51*u)
		var d:=face(i+u*5.)*.14*life*sin(PI*u)
		strip(PackedVector3Array([p-d,p+Y*.03,p+d]),d.length()*.48,a,1.5,4)
	orb(center+Y*1.12,.44*life,b,1.18)
	motes(center,1.,2.01,b)
	arc(Y*.035,1.86*life,tint(a,life),.027)

func gate():
	var s:=win(t,.47,1.09,1.94,2.73)
	seal(1.86*life,a,life,t*.37)
	for i in 24:
		var q:=i*TAU/24.
		var r:=.4+.14*cos(q*7.+t)
		var path:=PackedVector3Array()
		for k in 20:
			var u:=k/19.
			path.append(dir(q+u*.8+t)*r*(.53+.6*u)*s+Y*u*s*4.6)
		strip(path,.118*s,tint(a,.31),.88,6,.24)
	for j in 3:
		var h:=fposmod(.38*t+j/3.,1.)
		var y:=Y*(.12+2.86*h)
		var r:=(.76+.34*h)*s
		arc(y,r,tint(b,s),.043,2.)
		arc(y+Y*.079,r*.94,tint(a,s),.017,1.4)
		for i in 12:
			var q:=i*TAU/12.+t
			shard(y+dir(q)*r-Y*.13*s,Y*.3*s,.082*s,b,1.31,t,.5)
	motes(O,1.45,3.3,b,98)
	flash(Y*.19,1.4,b,s)

func root():
	var s:=win(t,.19,.63,2.03,2.76)
	if s<.005:return
	for j in 5:
		var end:=dir(j*2.4+t*.67)*(.97+.36*cos(j*2.))*s
		var p:=Y*3.03
		for i in 4:
			var u:=(i+1)/4.
			var v:=end*u+Y*(3.03-2.99*u)+dir(float(i*j)+floorf(t*12.))*.16
			bolt(p,v,.051*s,a,i+j*9.,.31)
			bolt(v,v+dir(i*2.4+j)*s*.63-Y*.54,.016*s,b,j-i,.29)
			p=v
		orb(end,.64*s,a,1.83)
		if s>.4:burst(end,fposmod(t+.17*j,.65),b,13,.47)
	for i in 13:
		orb(Y*2.87+right*(rand1(i)-.5)*3.67,.58*s,Color(.116,.105,.295),.18,2)
	flash(Y*2.74,.88,a,s*(.46+.49*sin(36.*t)))

func hourglass():
	var p:=C+Y*.16
	for side:float in [-1.,1.]:
		var y:=Y*side*1.22*life
		arc(p+y,1.04*life,a,.049,1.73)
		arc(p+y*.94,.98*life,b,.018,1.4)
		for j in 8:
			var path:=PackedVector3Array()
			for i in 32:
				var u:=i/31.
				var q:=j*TAU/8.+t*side*1.55+u*2.36
				path.append(p+y*u+dir(q)*life*(.031+.95*u*u))
			strip(path,.046*life,a if side>0 else b,1.46)
		for j in 112:
			var u:=fposmod(t*.65+rand1(j),1.)
			var q:=j*2.4+u*3.11
			orb(p+y*u+dir(q)*u*u*rand1(j+8)*life,.045*life,a if side>0 else b,1.75)
	for i in 3:
		var v:=dir(t*.42+i*TAU/3.)*1.08
		shard(p+(v-Y*1.21)*life,Y*2.42*life,.068*life,a,1.14,t,.5)
	flash(p,.48,b,life)

func aegis():
	var s:=life
	var p:=C+Y*.18
	var r:=1.39*s
	var active:=clampi(int(floor((t-.88)/.51)),0,2)
	var strike:=Vector3(-.65+.48*active,.41-.28*active,.76).normalized()
	shield(p,r,a,t,strike,t-.88-active*.51 if t>=.88 else 4.)
	arc(p,r,b,.023*s,1.72,right,up)
	arc(Y*.026,1.32*s,tint(a,.61*life),.043)
	for j in 3:
		var dt:=t-.88-j*.51
		if dt<-.4 or dt>.61:continue
		var n:=Vector3(-.65+.48*j,.41-.28*j,.76).normalized()
		var v:=p+n*r
		illuminate(j+1,v,b,4.1*win(dt,-.04,0.,.02,.32))
		var side:=n.cross(Y).normalized()
		if dt<0.:
			var tail:=v+Vector3(-1.,.63,.1)*(-dt)*8.
			strip(PackedVector3Array([tail-X,tail,tail+X*.12]),.081,GOLD,2.)
		else:
			arc(v,rise(dt/.48)*.78,tint(GOLD,1.-dt/.61),.053,2.,side,side.cross(n))
			flash(v,.89,GOLD,exp(-dt*6.))
			burst(v,dt,GOLD,21,.44)

func passage():
	var p:=C+Y*.16
	var s:=life
	orb(p,1.31*s,Color(.001,.008,.023),1.,7)
	for i in 17:
		var path:=PackedVector3Array()
		for j in 40:
			var u:=j/39.
			var q:=u*u*5.4+t*2.5+i*TAU/17.
			path.append(p+face(q)*s*(1.26-1.18*u)+Z*(1.-u)*.12)
		strip(path,(.036+.079*rand1(i))*s,tint(a.lerp(Color(.02,.74,.9),rand1(i)*.65),.66),1.01)
	for j in 3:arc(p,s*(1.22+.09*j),b,.028*s,1.61,right,up)
	for i in 19:
		var q:=TAU*i/19.-t*.57
		shard(p+face(q)*s*1.37,face(q)*s*.29,.089*s,b,1.62,t,.45)
	motes(O,1.81,2.69,b)
	orb(p,.24*s,Color.BLACK,1.,7)

func twins():
	for k in 2:
		var col:=a if k==0 else b
		var path:=PackedVector3Array()
		for i in 59:
			var u:=i/58.
			var q:=t*2.8+k*PI-2.25*(1.-u)
			path.append(C+Vector3(2.34*sin(q),.9*sin(2.*q),1.12*cos(q))*life)
		illuminate(k,path[-1],col,life*2.65)
		strip(path,.147*life,col,2.)
		for j in 43:
			orb(path[j+6]+face(j*2.4)*rand1(j)*.22,.063*life,col,2.)
		orb(path[-1],.38*life,col,1.8,5)
		arc(path[-1],.49*life,GOLD,.022*life,1.48,right,Y*.48+Z*.82)
		flash(path[-1],.64,col,life)



func crosscut():
	for j in 4:
		var dt:=t-.42-j*.43
		var s:=win(dt,0.,.15,.32,1.12)*win(t,.0,.16,2.41,2.89)
		if s<=0.:continue
		var path:=PackedVector3Array()
		var q:float=[.46,2.56,-.19,1.24][j]
		for i in 43:
			var u:=lerpf(sat((dt-.27)/.97),rise(dt/.29),i/42.)
			var p:=C+face(q)*((u-.5)*(3.4 if j==3 else 5.5))+face(q+PI*.5)*(.46*sin(PI*u)-.29)
			path.append(p)
		var c:=a if j%2==0 else b
		strip(path,.29*s,c,1.25,4)
		strip(path,.064*s,c,3.5)
		for k in 3:
			var off:=PackedVector3Array()
			for i in path.size():off.append(path[i]+face(q+PI*.5)*(.23+k*.041)*sin(i*PI/42.))
			strip(off,.013*s,c,1.71)
		flash(path[-1],.49,c,s)
		burst(C,dt-.11,c,37,.61)

func wind():
	for i in 11:
		var path:=PackedVector3Array()
		for j in 51:
			var u:=j/50.
			var h:=(i+u*3.)/13.
			var q:=i*2.4+u*5.03-t*(2.6+3./(1.+h*3.))
			var r:=(.11+1.55*pow(h,1.43)+.1*sin(q*2.+t))*life
			path.append(dir(q)*r+Vector3(.28*sin(h*6.+t),3.01*h*life,0.))
		strip(path,(.054+.126*i/10.)*life,tint(a,.76),.86,6,.64,Y)
		strip(path,.019*life,b,1.72)
	for j in 63:
		var u:=fposmod(rand1(j)+.67*t,1.)
		var q:=j*2.4-t*4.1
		var p:=dir(q)*(.28+1.55*u+rand1(j)*.43)*life+Y*u*2.86
		var d:=dir(q+PI*.5)*.17*life
		strip(PackedVector3Array([p-d,p+Y*.036,p+d]),.057*life,b,1.06,4)
	arc(Y*.036,.72*life,a,.052,1.72)

func koi():
	for side in 2:
		var col:=a if side==0 else b
		var path:=PackedVector3Array()
		for i in 51:
			var u:=i/50.
			var q:=side*PI+t*2.1-u*1.85
			var r:=1.78+.1*sin(14.*u-t*12.)*u
			path.append(dir(q)*r*life+Y*(1.19+.64*sin(q+.44*t)+.2*sin(u*5.)))
		illuminate(side,path[0],col,life*1.7)
		for i in range(49,9,-1):
			orb(path[i],life*(.18-.0023*i),tint(col,.41),1.41)
		for i in range(18,0,-1):
			var s:=life*(.077+.223*sin(i*PI/18.))
			orb(path[i],s,col,1.29,5,.77)
		orb(path[3]+up*.037,.043*life,Color.BLACK,1.,7)
		for signum:float in [-1.,1.]:
			for j in 2:
				var p:=path[17 if j==0 else 8]
				var d:=(path[20]-path[14]).normalized()*.48
				var v:=(up*.34*signum+d)*life*(1.-.42*j)
				strip(PackedVector3Array([p,p+v*.4+d*.23,p+v]),.118*life,col,1.32,4)
		arc(Vector3(path[3].x,.03,path[3].z),.61*life,tint(col,.48),.022)
	motes(O,1.87,2.2,b,84)

func briar():
	for j in 8:
		var path:=PackedVector3Array()
		var s:=rise((t-.065*j)/1.1)*life
		for i in 41:
			var u:=i/40.*s
			var q:=j*TAU/8.+u*2.91+t*.22
			var r:=1.7-1.48*u+.31*sin(u*8.)
			var p:=dir(q)*r+Y*u*(2.48+.38*cos(j))
			path.append(p)
			if i%6==1:
				var d:=(dir(q)*.32+Y*.19)*s
				shard(p,d,.073*s,a,1.32,t)
				if i%12==1:orb(p+d,.089*s,b,1.73,5)
		strip(path,.105*s,a,.84,4,.31)
		orb(path[-1],.17*s,b,1.5,5)
	motes(O,2.,2.51,b)
	orb(C,.54*life,b,1.16,5)

func solar():
	var p:=C+Y*.17
	for j in 21:
		var path:=PackedVector3Array()
		var q:=j*2.4+t*.47
		var h:=life*(.61+.65*rand1(j))*(.54+.41*sin(t*4.+j))
		for i in 27:
			var u:=i/26.
			path.append(p+face(q+u*.64)*(.76*life+sin(PI*u)*h))
		strip(path,.079*life,a,1.4)
	for i in (0 if volumetric_fire else 72):
		var q:=i*2.4
		orb(p+face(q)*.81*life,life*(.17+.24*rand1(i)),a,1.17,2)
	orb(p,.96*life,Color(.014,.002,.003),1.,7)
	arc(p,.949*life,b,.041*life,2.,right,up)
	flash(p+face(t*2.2)*.97*life,.62,b,life)
	motes(O,2.24,2.84,a,78)

func mercury():
	var p:=C+Y*.16
	silver.set_shader_parameter("clock",t)
	var release:=maxf(0.,t-.69)
	var rebound:=sin(release*13.)*exp(-release*3.6)
	var stretch:=1.-.31*win(t,.23,.63,.65,.79)+.47*rebound
	p.y+=.39*rebound-.22*win(t,.24,.6,.65,.82)
	illuminate(0,p+X*.79,a,life*1.86)
	metal_drop(0,p,.779*life,stretch)
	for i in 18:
		var q:=i*2.4+t*(1.09+.38*rand1(i))
		var f:=.5+.5*sin(t*3.5+i)
		var orbit:=Vector3((1.07+1.27*f)*cos(q),.91*sin(q*2.+i),1.12*sin(q))
		var delay:=.08+.18*rand1(i+5)
		var loc:=p+orbit*win(t-delay,0.,.86,2.,2.68)+Y*.21*sin(13.*(release-delay))*smoothstep(0.,delay,release)*exp(-release*2.5)
		metal_drop(i+1,loc,(.066+.196*rand1(i))*life)
		orb(loc,.47*life,tint(a,.095),1.1)
	arc(Y*.04,1.4*life,tint(a,.57*life),.024)
	motes(O,2.,2.3,b,24)

func cage():
	var s:=life
	var p:=C+Y*.16
	for j in 3:
		var q:=t*1.6+j*TAU/3.
		var x:=dir(q)
		var y:=Y*.87+dir(q+PI*.5)*.5
		arc(p,1.26*s,a,.039*s,1.35,x,y)
		for i in 7:
			var ang:=i*TAU/7.+t*1.72
			var v:=p+(x*cos(ang)+y*sin(ang))*s*1.26
			var w:=p+(x*cos(ang+TAU/7.)+y*sin(ang+TAU/7.))*s*1.26
			bolt(v,w,.023*s,a,j*7.+i,.19)
			orb(v,.108*s,b,1.76)
			if i==2:bolt(v,p,.046*s,b,j,.42)
	shield(p,1.24*s,a,t)
	orb(p,.47*s,b,1.78,5)
	flash(p,.64,a,s)
	burst(p,age,b,48,.52)

func lava():
	prime()
	var s:=win(age,0.,.25,1.,1.9)
	for i in 38:
		var q:=i*2.4
		var u:=fposmod(age*.83+rand1(i),1.)
		var path:=PackedVector3Array()
		for j in 21:
			var d:=u*(.17+.83*j/20.)
			var h:=d*(1.-d)*4.*(1.16+1.68*rand1(i+8))*s
			path.append(dir(q)*d*(1.12+1.58*rand1(i+1))*s+Y*h)
		strip(path,(.017+.047*rand1(i))*s,a.lerp(b,.5*rand1(i)),1.48)
		orb(path[-1],(.065+.139*rand1(i))*s,a,1.53,2)
	for j in 16:
		var q:=j*2.4
		shard(dir(q)*.58,Y*(.24+rand1(j)*.41)*s+dir(q)*s*.52,.23*s,Color(.186,.037,.017),.92,t)
	burst(O,age,b,126,1.27)
	flash(Y*.13,.96,a,s)

func fracture():
	var p:=C+Y*.18
	var s:=win(t,0.,.51,.81,1.)
	for j in 4:
		arc(p,.91*s,tint(a,s),.023,1.22,Y,dir(t*2.+j*PI/4.))
	orb(p,.84*s,a,1.26,5)
	for i in 102:
		var q:=i*2.4
		var v:=rand1(i+9)
		var n:=(right*cos(q)+up*.68*sin(q)+Z*(v-.5)*2.).normalized()
		var dt:=age-.14*v
		if dt<0.:continue
		var d:=rise(dt/.84)
		var loc:=p+n*(.59+d*(.33+1.52*v))+Y*(.43*d-1.25*dt*dt)
		if loc.y<.04:loc.y=.04+absf(sin(13.*dt))*.14*(1.-smoothstep(.72,1.33,dt))
		var l:=life*(.14+.42*rand1(i+8))
		shard(loc,n*l*cos(t*4.+i)+face(q+1.2)*l*.52,.079*life,a.lerp(b,v),1.43,t*4.,.49)
	flash(p,1.25,b,win(age,-.06,.044,.12,.54))
	burst(p,age,b,85,.71)


func verdant():
	seal(1.58*life,a,life,-t*.38)
	for j in 2:
		var path:=PackedVector3Array()
		for i in 75:
			var u:=i/74.
			var q:=u*TAU*1.31+j*PI-t*3.2
			var p:=dir(q)*(.53+.44*sin(u*PI))*life+Y*u*2.89*life
			path.append(p)
			if i%7==0:
				var d:=(dir(q+1.4)*.22+Y*.21)*life
				strip(PackedVector3Array([p,p+d*.66+Y*.06,p+d]),.086*life,b,1.15,4)
		strip(path,.089*life,a,1.58)
	for i in 12:
		var u:=fposmod(t*.59+rand1(i),1.)
		var p:=dir(i*2.4)*1.61+Y*u*2.47
		var s:=sin(PI*u)*life*.119
		for v in [right,up]:
			strip(PackedVector3Array([p-v*s,p+v*s]),s*.24,b,1.7,0,0.)
	motes(O,1.32,2.96,b)
	flash(C,.73,b,life*(.65+.35*cos(t*8.)))

func veil():
	for j in 3:
		var path:=PackedVector3Array()
		for i in 109:
			var u:=i/108.
			var q:=u*7.+j*1.13+t*2.
			var p:=Vector3((u-.5)*5.76,1.33+.56*sin(q)+.21*cos(q*2.),.62*sin(q*2.)+.26*j)
			var s:=sin(PI*u)*life
			var col:=a.lerp(b,.5+.5*sin(q*.75))
			path.append(p-Y*.71*s)
			if i%2==0:
				var h:=.71+.17*rand1(i+21*j)+.17*sin(q*5.)
				strip(PackedVector3Array([p-Y*.68*s,p+Y*.28*s,p+Y*h*s]),.132*s,tint(col,.36),.92,6,.36)
		strip(path,.039*life,a.lerp(b,.38*j),1.56)
	motes(O,2.65,3.21,b,138)

func lens():
	var p:=C+Y*.16
	var s:=life
	for i in 116:
		var u:=fposmod(.66*t+rand1(i),1.)
		var q:=2.4*i+u*u*6.31
		var r:=(.26+2.67*(1.-u))*s
		var v:=p+Vector3(r*cos(q),(.28*r+.19)*sin(q)+.28*sin(2.*q),r*sin(q))
		var d:=(-dir(q)*.14+dir(q+PI*.5)*(.08+.32*u))*s
		shard(v,d,.051*s,a.lerp(b,u),1.25,t,.48)
	for i in 5:
		var path:=PackedVector3Array()
		for k in 55:
			var u:=k/54.
			var v:=cos(u*PI)*1.37
			var r:=.22+1.69*v*v
			path.append(p+Y*v*s+dir(u*6.+t*2.2+i*1.26)*r*s*.67)
		strip(path,.041*s,tint(b,.71),1.44)
	orb(p,.52*s,a,1.64,5)
	arc(p,1.18*s,b,.052*s,1.38,X,Z+Y*.29)
	flash(p,.62,a,s)

func relay():
	var prev:=O
	for i in 4:
		var p:=Vector3((i-1.5)*1.48,0.,.65*cos(3.*i))
		var s:=rise((t-.11*i)/.45)*life
		var v:=p+Y*(1.21+.47*sin(4.*i+t))*s
		arc(p+Y*.031,.51*s,b,.027,1.52)
		shard(p,v-p,.23*s,Color(.088,.15,.31),1.2,t,.19)
		arc(v-Y*.26*s,.24*s,b,.03*s,1.33)
		orb(v,.21*s,b,1.27,5)
		var dt:=t-.48-i*.31
		var pulse:=win(dt,0.,.12,.49,1.41)
		if i>0 and pulse>.01:
			for j in 3:
				bolt(prev,prev.lerp(v,rise(dt/.24)),(.051-.016*j)*pulse,a,i*5.+j,.33+.14*j)
		illuminate(i,v,a,pulse*3.4)
		flash(v,.79,a,pulse)
		burst(v,dt-.14,b,19,.47)
		prev=v

func mandala():
	var p:=C+Y*.19
	var s:=life
	for i in 3:
		var r:=(.47+.23*i)*s
		arc(p,r,a,.023*s,1.7,right,up)
	for j in 2:
		for i in 12:
			var q:=i*TAU/12.+t*(.72-1.16*j)
			var d:=face(q)
			var w:=face(q+1.57)
			var f:=.16*sin(4.*t+j*PI)
			var root:=p+d*(.56+.39*j+f)*s
			shard(root,(d*.72+w*.27)*s,.127*s,b if j==0 else a,1.32,q,.25)
			shard(root-w*.165*s,w*.33*s,.049*s,GOLD,1.7,q,.5)
			orb(root,.09*s,a,1.46)
	orb(p,.34*s,b,1.2,5)
	flash(p,.54,a,s)
	motes(O,1.93,2.64,b)

func nova():
	var p:=C+Y*.1
	var dt:=t-1.13
	var charge:=win(t,0.,.71,1.08,1.39)
	for j in 2:
		var trace:=PackedVector3Array()
		for i in 43:
			var u:=i/42.
			var collapse:=maxf(.0,1.-pow(sat((t-.27*(1.-u))/1.13),3.))
			var q:=j*PI+t*3.7-3.9*sqrt(collapse)-1.62*(1.-u)
			trace.append(p+Vector3(cos(q)*1.77,sin(q)*.89,sin(q)*.91)*pow(collapse,.62))
		var c:=b if j==0 else a
		strip(trace,.081*charge,c,1.7)
		orb(trace[-1],.28*charge,c,1.53,5)
	var s:=rise(dt/1.13)*life
	seal(1.64*life,a,life,t*.67)
	for j in 9:
		var path:=PackedVector3Array()
		for i in 40:
			var u:=i/39.
			var q:=u*4.+j*TAU/9.+t*t*4.1
			var r:=charge*(.22+(1.-u)*(2.21-1.34*charge))
			path.append(p+face(q)*r)
		strip(path,.101*charge,a.lerp(b,.14*float(j%3)),1.53,4)
	for j in 3:
		var path:=PackedVector3Array()
		for i in 97:
			var q:=i*TAU/96.
			var h:=.34*sin(3.*q+t*5.+j)+.09*sin(q*13.-t*4.)
			var v:=Vector3(2.72*cos(q),.34*cos(q)+.54*sin(q)+h,2.*sin(q))
			path.append(p+v*s)
			if i%8==0:orb(path[-1],.11*s,b,1.63)
		strip(path,s*(.13-.034*j),b if j==0 else a,1.77,6,0.)
	for i in 7:
		var q:=i*2.4+t*.61
		if dt>0.:bolt(p,p+face(q)*s*(1.04+rand1(i)),.028*s,a,i,.35)
	orb(p,(.91-.56*charge)*life,a,1.43,5)
	for i in 27:
		var q:=i*2.4+2.3*t
		var v:=Vector3(2.7*cos(q),.34*cos(q)+.54*sin(q),2.*sin(q))*s
		orb(p+v,.33*s,tint(b,.53),1.24,2)
	flash(p,1.29,b,win(dt,-.16,.02,.13,.62))
	burst(p,dt,b,117,.82)
	motes(O,2.2,2.91,a,83)
