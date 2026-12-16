extends Node3D
## Four playable forms with a shared clock for skeletons, ribbons and impacts.
const Streams=preload("res://addons/sparkwright/forms/elements/streams.gd")
const HUMAN=preload("human.glb")
const CLIPS:=[preload("fire.glb"),preload("water.glb"),preload("air.glb"),preload("earth.glb")]
const NAMES:=["FIRE","WATER","AIR","EARTH"]
const COLORS:=[Color("ff5613"),Color("23bcff"),Color("87ffe1"),Color("ffb73b")]
const HUMAN_BONES:=["hand_l","hand_r","foot_r","foot_l"]
const BONES:=["PalmR","PalmL","FootL","FootR"]
const START:=Vector3(-1.23,0.,0.)
const AIM:=Vector3(2.86,1.26,0.)
const CONTACT:=[2.48,2.92,2.39,2.89]
const SECS:=4.
const RATE:=60
const COUNT:=320
var actors:Array[Node3D]=[]
var tracks:Array[AnimationPlayer]=[]
var paths:Array=[]
var camera:=Camera3D.new()
var key:=OmniLight3D.new()
var rim:=DirectionalLight3D.new()
var ground:=ShaderMaterial.new()
var water:=preload("res://addons/sparkwright/forms/elements/water.gd").new()
var streams:=Streams.new()
var sparks:=MultiMesh.new()
var stones:Array[MeshInstance3D]=[]
var rock_mat:=ShaderMaterial.new()
var marker:=Node3D.new()
var ring_mat:=StandardMaterial3D.new()
var label:=Label.new()
var rng:=RandomNumberGenerator.new()
var time:=0.
var speed:=1.
var paused:=false
var single:=false
var fx:=true
var fixed:=false
var study:=OS.has_environment("FORMS_STUDY")
var mode:=0
var spark_count:=0
var seconds:=0.

func _ready() -> void:
	arena()
	fx=not study
	load_clips()
	sample(0.)
	var out:=OS.get_environment("FORMS_FRAMES")
	if out.is_empty():
		return
	set_process(false)
	var quick:=OS.has_environment("FORMS_TEST")
	for frame in 960:
		if quick and frame%240 not in [[35,53,68,104,119,135,153,182],[39,68,101,127,143,162,180,196],[37,70,88,104,119,132,150,179],[36,60,94,119,139,158,178,199]][int(frame/240)]:
			continue
		sample(frame/60.)
		await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		if image.save_jpg(out+"/%04d.jpg"%frame,.98)!=OK:
			get_tree().quit(1)
			return
	get_tree().quit()

func load_clips() -> void:
	# Cache one pass over each rig. A ribbon can then follow a wrist at any
	# subframe, independently of frame rate or seek direction.
	var legacy:=OS.has_environment("FORMS_TEMPEST")
	var anchors:=BONES if legacy else HUMAN_BONES
	for idx in 4:
		var actor:Node3D=(CLIPS[idx] if legacy else HUMAN).instantiate()
		add_child(actor)
		actors.append(actor)
		actor.position=START
		actor.rotation.y=1.18
		if legacy:
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://addons/sparkwright/forms/storm/shell.gdshader")
			actor.find_children("*","MeshInstance3D")[0].material_override=mat
		else:
			var body:MeshInstance3D=actor.find_child("SuperHero_Male",true,false)
			var base:StandardMaterial3D=body.mesh.surface_get_material(0)
			var suit:=ShaderMaterial.new()
			suit.shader=preload("training.gdshader")
			suit.set_shader_parameter("skin",base.albedo_texture)
			suit.set_shader_parameter("detail",base.normal_texture)
			body.material_override=suit
		var ap:AnimationPlayer=actor.get_node("AnimationPlayer")
		tracks.append(ap)
		ap.play(ap.get_animation_list()[0] if legacy else NAMES[idx].to_lower())
		ap.pause()
		var rig:Skeleton3D=actor.find_children("*","Skeleton3D")[0]
		var path:=[PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
		for frame in 241:
			ap.seek(frame/60.,true)
			rig.force_update_all_bone_transforms()
			for hand in 4:
				path[hand].append(rig.to_global(rig.get_bone_global_pose(rig.find_bone(anchors[hand])).origin))
		paths.append(path)
		actor.visible=false

func arena() -> void:
	add_child(camera)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("080c18")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("afc6ff")
	env.ambient_light_energy=.55
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.glow_enabled=true
	env.glow_intensity=.67
	camera.environment=env
	get_viewport().msaa_3d=Viewport.MSAA_2X
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-51,-28,0)
	sun.light_energy=1.32
	sun.shadow_enabled=true
	add_child(rim)
	rim.rotation_degrees=Vector3(-25,132,0)
	rim.light_energy=1.15
	add_child(key)
	key.omni_range=3.65
	var plane:=MeshInstance3D.new()
	plane.mesh=PlaneMesh.new()
	plane.mesh.size=Vector2(42,42)
	ground.shader=preload("res://addons/sparkwright/forms/elements/ring.gdshader")
	plane.material_override=ground
	add_child(plane)
	add_child(water)
	add_child(streams)
	add_child(marker)
	var target:=MeshInstance3D.new()

	var tmat:=StandardMaterial3D.new()
	tmat.albedo_color=Color("293b5a")
	tmat.metallic=.66
	tmat.roughness=.26
	target.mesh=rock(12,4)
	target.scale=Vector3(.5,1.23,.5)
	target.material_override=tmat
	marker.add_child(target)
	var ring:=MeshInstance3D.new()
	var hoop:=TorusMesh.new()
	hoop.inner_radius=.46
	hoop.outer_radius=.49
	ring.mesh=hoop
	ring.rotation=Vector3(.65,0.,.35)
	ring_mat.emission_enabled=true
	ring.material_override=ring_mat
	marker.add_child(ring)
	rock_mat.shader=preload("res://addons/sparkwright/forms/elements/rock.gdshader")
	for i in 42:
		var m:=MeshInstance3D.new()
		m.mesh=rock(i,5+i%3)
		m.material_override=rock_mat
		add_child(m)
		stones.append(m)
	var specks:=MultiMeshInstance3D.new()
	sparks.transform_format=MultiMesh.TRANSFORM_3D
	sparks.use_colors=true
	sparks.mesh=QuadMesh.new()
	sparks.instance_count=COUNT
	specks.multimesh=sparks
	specks.custom_aabb=AABB(Vector3(-10,-4,-10),Vector3(20,15,20))
	specks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glint:=ShaderMaterial.new()
	glint.shader=preload("res://addons/sparkwright/forms/elements/sparks.gdshader")
	specks.material_override=glint
	add_child(specks)
	var ui:=CanvasLayer.new()
	add_child(ui)
	ui.add_child(label)
	label.position=Vector2(32,24)
	label.add_theme_font_size_override("font_size",23)

func rock(id:int,n:int) -> ArrayMesh:
	rng.seed=id*1009+141
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j in 4:
		for i in n:
			var a:=i*TAU/n+.14*j
			var r:=rng.randf_range(.39,.61)*(.62 if j==0 or j==3 else 1.)
			var y:float=[-.52,-.31,.27,.48][j]
			st.add_vertex(Vector3(r*cos(a),y+rng.randf_range(-.079,.079),r*sin(a)))
	for j in 3:
		for i in n:
			var k:=j*n+i
			var l:=j*n+(i+1)%n
			for idx in [k,l,k+n,l,l+n,k+n]:
				st.add_index(idx)
	for i in range(1,n-1):
		for idx in [0,i+1,i,3*n,3*n+i,3*n+i+1]:
			st.add_index(idx)
	st.deindex()
	st.generate_normals()
	return st.commit()

func _unhandled_key_input(e:InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	if not e is InputEventKey: return
	if e.keycode>=KEY_1 and e.keycode<=KEY_4:
		time=float(e.keycode-KEY_1)*SECS
		single=true
		paused=false
	match e.keycode:
		KEY_SPACE: paused=not paused
		KEY_A: single=false; paused=false; time=0.
		KEY_C: fixed=not fixed
		KEY_V: fx=not fx
		KEY_S: speed=.25 if speed==1. else 1.
		KEY_R: time=mode*SECS; paused=false
		KEY_RIGHT: paused=true; time=fposmod(time+1./60.,16.)
		KEY_LEFT: paused=true; time=fposmod(time-1./60.,16.)
	sample(time)

func _process(dt:float) -> void:
	if paused: return
	time+=dt*speed
	if single:
		time=mode*SECS+fposmod(time,SECS)
	time=fposmod(time,16.)
	sample(time)

func point(which:int,t:float) -> Vector3:
	var f:=clampf(t*RATE,0.,239.999)
	return paths[mode][which][int(f)].lerp(paths[mode][which][int(f)+1],f-floorf(f))

func window(t:float,a:float,b:float,c:float,d:float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func spark(p:Vector3,size:float,alpha:float) -> void:
	if spark_count>=COUNT or alpha<.01 or p.y<0.: return
	var c:Color=COLORS[mode]
	c.a=alpha
	sparks.set_instance_transform(spark_count,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p))
	sparks.set_instance_color(spark_count,c)
	spark_count+=1

func trail(hand:int,t:float,span:float,w:float,amount:float) -> void:
	if amount<.01: return
	var path:=PackedVector3Array()
	for i in 22:
		path.append(point(hand,t-span*(1.-i/21.)))
	streams.trace(path,w,amount)

func jet(origin:Vector3,start:float,finish:float,size:float,bow:float) -> void:
	var u:=(seconds-start)/(finish-start)
	if u<=0. or u>1.60: return
	var alpha:=1.-smoothstep(.97,1.53,u)
	var head:=minf(1.,u)
	var back:=clampf(u-.75,0.,1.)
	for j in 6:
		var path:=PackedVector3Array()
		for i in 32:
			var f:=i/31.
			var v:=lerpf(back,head,f)
			var center:=origin.lerp(AIM,v)
			center.y+=bow*sin(PI*v)
			var a:=TAU*j/5.+v*9.-u*4.
			var dev:=Vector3(0.,sin(a),cos(a))*size*(.80+.18*cos(v*12.+j))*(1.-f*.7)
			if mode==0:
				center.y+=.07*sin(22.*f+u*19.+j)*sin(f*PI)
				center.y+=.19*(1.-f)*sin(u*11.+j)
			if j>0: center+=dev
			path.append(center)
			if i%3==0:
				spark(center+dev*(1.+j*.21),.022+.056*f,alpha*.75)
		streams.trace(path,size if j==0 else size*.28,alpha if j==0 else alpha*.82)

func flames(t:float) -> void:
	for i in 2:
		var hand:=i*2
		var launch:=.85 if i==0 else 1.95
		var a:=window(t,launch-.54,launch-.14,launch+.08,launch+.45)
		if a<.01: continue
		trail(hand,t,.19,.092+.039*i,.75*a)
		for j in 7:
			var path:=PackedVector3Array()
			var angle:=j*2.4+t*5.
			var offset:=Vector3(cos(angle),0,sin(angle))*(.076+.033*i)
			for k in 10:
				var u:=k/9.
				var v:=point(hand,t-u*.058)+offset*(1.-u*.8)+Vector3.RIGHT*(.098+.11*i)
				v.y+=u*(.17+.22*abs(sin(j*17.)))
				v.x+=.064*sin(u*5.+j+t*17.)
				path.append(v)
			streams.trace(path,.068,a)
			spark(path[-1]+Vector3(.06*sin(j),.24*abs(cos(j+t*6.)),0),.042,a)
	jet(point(0,.85),.85,1.24,.21,.09)
	jet(point(2,1.995)+Vector3.RIGHT*.09,1.995,2.48,.33,.24)

func crest(j:int,u:float,t:float) -> Vector3:
	var lift:=smoothstep(.17,1.02,t)
	var a:=t*3.7-u*5.8+j*PI
	var radius:=(.91+.36*sin(u*PI))*(.92+.14*cos(t*3.))
	var height:=.10+lift*(.22+.32*j+.96*u+.31*sin(a+t))
	# Lower the near side so the rising arm reads against a dark silhouette.
	height*=1.-.76*smoothstep(-.28,.69,sin(a))
	var p:=START+Vector3(cos(a)*radius,height,sin(a)*radius)
	var wrist:=point(j,t)
	var flank:=wrist+Vector3(.58,-.07,-.56)
	var curved:=p.lerp(flank.lerp(wrist,smoothstep(.80,1.,u)),smoothstep(.67,.98,u))
	var near:=smoothstep(-.13,.29,curved.z)*(1.-smoothstep(.22,.68,absf(curved.x-START.x)))
	curved.y=lerpf(curved.y,minf(curved.y,.63),near*(1.-smoothstep(.67,.86,u)))
	return curved

func fray(path:PackedVector3Array,amount:float,t:float,j:int) -> void:
	if amount<.06: return
	# Broken crests peel away from the main sheet and rejoin it downstream.
	for k in 3:
		var line:=PackedVector3Array()
		var begin:=(.08+.18*k+.07*sin(t*4.+j))*path.size()
		var count:=int(path.size()*.39)
		for i in count:
			var u:=float(i)/(count-1)
			var a:=TAU*u+k*2.4+j+t*4.
			var d:=Vector3(sin(a),.63+.47*cos(a*1.3),cos(a))
			var idx:=int(begin)+i
			line.append(path[idx].lerp(path[idx+1],begin-floorf(begin))+d*amount*sin(PI*u)*(.14+.05*k))
		water.tube(line,amount*(.023+.015*k),k*4.7)

func tide(t:float) -> void:
	var amount:=window(t,.09,.71,2.27,2.73)
	if amount>.001:
		for j in 2:
			var path:=PackedVector3Array()
			for i in 65:
				path.append(crest(j,i/64.,t))
			water.tube(path,(.136+.041*j)*amount,j*2.13)
			fray(path,amount,t,j)
			for k in 67:
				var seed:=k*2.39996+j*1.85
				var age:=fposmod(t+seed,.42)
				var birth:=t-age
				if birth<.15: continue
				var u:=.37+.33*cos(seed)
				var p:=crest(j,u,birth)
				var velocity:=(p-crest(j,u,birth-.015))/.015
				var spray:=velocity.limit_length(4.)*.66+Vector3.UP*(1.5+.82*sin(seed))
				spark(p+age*spray-Vector3.UP*4.9*age*age,.021+.033*abs(sin(seed)),amount*(1.-smoothstep(.21,.42,age)))
	# Stretch and empty both streams into the target, maintaining wrist contact.
	for j in 2:
		var start:=2.24+j*.09
		var u:=(t-start)/(CONTACT[1]-start)
		if u<=0. or u>=1.4: continue
		var head:=minf(1.,u*u*(1.75-.75*u))
		var tail:=smoothstep(.56,1.4,u)
		var path:=PackedVector3Array()
		for i in 57:
			var f:=i/56.
			var v:=lerpf(tail,head,f)
			var a:=v*5.2+j*PI-t*3.2
			var p:=point(j,minf(t,2.49)).lerp(AIM,v)
			p+=Vector3(0.,.26+.66*sin(a),.48*cos(a))*sin(PI*v)
			path.append(p)
			if i%2==0:
				spark(p+Vector3(0.,sin(i*4.+t),cos(i+t))*f*.33,.063,.8)
		water.tube(path,(.225-.067*j)*window(u,0.,.27,.99,1.4),j*4.)
		fray(path,window(u,0.,.26,.94,1.29),t,j)
	var age:=t-CONTACT[1]
	if age<=0. or age>.88: return
	# The rim expands first. Its tips fall under gravity after the hit.
	for j in 11:
		var path:=PackedVector3Array()
		var a:=j*TAU/11.
		var spread:=1.-exp(-age*7.)
		var length:=spread*(.79+.49*absf(sin(j*17.)))
		for i in 18:
			var f:=i/17.
			var r:=length*f
			var angle:=a+.28*f+age*.85
			var p:=AIM+Vector3(-r*.55+.1*sin(j),cos(angle)*r,sin(angle)*r)
			p.y=maxf(.026,p.y+age*(1.1-4.9*age)+.22*sin(f*PI))
			path.append(p)
		water.tube(path,.126*window(age,0.,.06,.18,.71),a)
		for i in 13:
			var v:=.55+.54*absf(sin(31.*i+17.*j))
			var dir:=Vector3(-1.3+1.45*cos(i),1.7+3.*cos(a+i*.04),3.*sin(a))
			spark(AIM+dir*v*age-Vector3.UP*4.9*age*age,.024+.044*v,1.-smoothstep(.32,.86,age))

func cyclone(t:float) -> void:
	var alpha:=window(t,.21,.93,1.88,2.52)
	var scale:=.45+.59*window(t,.4,1.43,1.85,2.58)
	for j in 6:
		var path:=PackedVector3Array()
		for i in 44:
			var u:=i/43.
			var spin:=6.2+2.8/(1.+.72*j)
			var a:=t*spin+j*2.4-u*(4.95+.51*sin(j))
			var r:=scale*(1.03+.155*j+.26*sin(j*38.)+.37*cos(u*5.))
			var y:=(.08+.24*j+u*.72)*scale
			var p:=START+Vector3(cos(a)*r,y+.18*cos(a),sin(a)*r*.77)
			path.append(p)
			if i%3==0: spark(p,.051,alpha*.48)
		streams.trace(path,.063+.055*(j%3),alpha*.66)
	trail(3,t,.34,.25,alpha)
	var age:=t-1.78
	if age>0. and age<.86:
		for j in 6:
			var path:=PackedVector3Array()
			for i in 42:
				var u:=i/41.
				var a:=u*4.83+age*6.+j*1.57
				var r:=(.48+age*.79)*(.83+.18*cos(j))
				path.append(Vector3(-1.1+6.48*age+u*.57+.23*cos(a),1.55+r*cos(a),r*sin(a)))
			streams.trace(path,.14,window(age,0.,.14,.53,.82))

func strata(t:float) -> void:
	rock_mat.set_shader_parameter("heat",window(t,.90,1.29,2.52,3.24))
	var push:=pow(clampf((t-2.28)/.61,0.,1.),1.32)
	for i in stones.size():
		var m:=stones[i]
		var n:=i*2.39996
		var depth:=fposmod(float(i)*.713,1.)
		var delay:=.904+.19*depth
		var h:=t-delay
		var release:=maxf(t-2.88,0.)
		var rise:=smoothstep(.0,.34,h)
		var lift:=smoothstep(1.16,1.94,t)
		var size:=.52 if i<5 else .075+.15*depth
		var radius:=.69 if i<5 else 1.14
		var p:=Vector3(.16+cos(n)*.35,-.49+rise*.81+lift*(1.+sin(n)*radius),cos(n)*radius)
		p.y+=sin(t*4.+n)*.046
		p=p.lerp(AIM+Vector3(.18*cos(n),.22*sin(n),.31*cos(n)),push)
		p+=Vector3(.44+depth,sin(n)*1.7+.65,cos(n)*2.)*release*1.4
		p.y-=release*release*6.
		m.position=p
		m.rotation=Vector3(n*.21+t*lift,n+push*3.,release*9.+n*.36)
		m.scale=Vector3(.84,1.26,.92)*size*maxf(.001,1.-smoothstep(.29,.81,release))
		m.visible=h>0. and release<.81
	for i in 6:
		var path:=PackedVector3Array()
		var a:=i*TAU/6.
		for k in 17:
			var u:=k/16.
			var v:=a+.083*sin(21.*u+i)
			var p:=START+Vector3(.61+cos(v)*u*1.78,.018,sin(v)*u*1.55)
			path.append(p)
			var age:=t-.90-u*.23
			if age>=0: spark(p+Vector3.UP*age*(2.5-4.*age),.093,1.-smoothstep(.1,.65,age))
		streams.trace(path,.042,window(t,.89,1.05,1.45,2.16))

func impact(age:float) -> void:
	if age<0. or age>.83: return
	for j in 102:
		var a:=j*2.39996
		var v:=fposmod(j*.714,1.)
		var dir:=Vector3(cos(a)*.78,sin(a),sin(j*3.3401))
		var p:=AIM+dir*(.8+v*3.)*age-Vector3.UP*age*age*2.7
		if mode==0: p.y+=age*1.2

		if mode==2: p.x+=age*1.48
		spark(p,.039+.133*v,.95*(1.-smoothstep(.07,.84,age)))
	for j in (1 if mode==3 else 3):
		var path:=PackedVector3Array()
		for i in 46:
			var a:=i*TAU/45.+j*2.
			var r:=(1.-exp(-age*6.))*(1.45-.29*j)
			if mode==3:
				path.append(Vector3(AIM.x,.04,0.)+Vector3(cos(a),0.,sin(a))*r)
			else:
				path.append(AIM+Vector3(.3*j*sin(a),cos(a),sin(a))*r)
		streams.trace(path,.115,(1.-smoothstep(.02,.48,age))*.94)

func sample(at:float) -> void:
	mode=int(fposmod(at,16.)/SECS)
	var t:=fposmod(at,SECS)
	seconds=t
	for i in 4:
		actors[i].visible=i==mode
	tracks[mode].seek(t,true)
	var col:Color=COLORS[mode]
	label.text="0%d    /    %s"%[mode+1,NAMES[mode]]
	label.modulate=col.lightened(.43)
	var age:float=t-CONTACT[mode]
	var shock:=exp(-age*7.) if age>=0 else 0.
	var jab:=t-1.24
	if mode==0 and jab>=0.: shock+=exp(-jab*10.)
	if mode==3 and t>=.905: shock+=.75*exp(-(t-.905)*8.)
	var focus:=smoothstep(-.90,-.05,age)*(1.-smoothstep(.46,1.08,age))
	if mode==0: focus=maxf(focus,window(t,.58,1.09,1.28,1.82))
	if fixed: focus=.75
	var yaw:=.28 if fixed else .20-.28*sin(t*PI/SECS)
	var look:=Vector3(-.12+.58*focus,1.08+.39*float(mode==2)*sin(PI*t/SECS),0.)
	camera.position=look+Vector3(7.1*sin(yaw),2.76,7.1*cos(yaw))
	camera.fov=31.4+focus*2.2
	if mode==1 and fx and not fixed:
		var travel:=window(t,1.85,2.93,3.4,4.)
		var close:=window(t,0.,.74,1.89,2.82)
		var blend:=window(t,0.,.63,3.53,4.)
		var offset:=camera.position-look
		look=look.lerp(Vector3(-.3-.82*close+1.13*travel,1.03,0.),blend)
		camera.position=look+offset.lerp(Vector3(1.46*close+.36,1.98+.42*travel,6.42),blend)
		camera.fov=lerpf(camera.fov,28.-2.75*close+3.2*travel,blend)
	if not fx:
		look=START+Vector3(0.,1.04+.36*float(mode==2),0.)
		camera.position=look+Vector3(1.35,1.19,5.67)
		camera.fov=31.5 if mode==2 else 24.5
		shock=0.
	camera.look_at(look+Vector3(sin(t*122.),cos(t*146.),0)*shock*.053)
	rim.light_color=col.lightened(.30)
	key.light_color=col
	key.position=point(0,t).lerp(AIM,focus)
	key.light_energy=(.55+1.5*sin(PI*t/SECS)+shock*6.) if fx else 0.
	ground.set_shader_parameter("accent",col)
	ground.set_shader_parameter("intensity",shock+.28*sin(t*PI/SECS))
	marker.visible=fx
	marker.position=AIM+Vector3(.43*shock,.08*sin(t*3.)+.19*shock,0.)
	marker.rotation=Vector3(-.32*shock,.92*t,.11*sin(3.*t)-.56*shock)
	ring_mat.emission=col
	ring_mat.emission_energy_multiplier=1.+6.*shock
	spark_count=0
	water.begin(t)
	ground.set_shader_parameter("tide_time",t if fx and mode==1 else -1.)
	streams.begin(mode,t,camera)
	for m in stones: m.visible=false
	if fx:
		match mode:
			0: flames(t); impact(jab)
			1: tide(t)
			2: cyclone(t)
			3: strata(t)
		if mode!=1: impact(age)
	sparks.visible_instance_count=spark_count
	water.finish()
	streams.finish()
