extends Node3D
const StormArcs=preload("res://addons/sparkwright/forms/storm/arcs.gd")
const Scatter=preload("res://addons/sparkwright/forms/storm/scatter.gd")
var arcs:=StormArcs.new()
var ashes:=Scatter.new()
var rubble:=Scatter.new()
var warp:=MeshInstance3D.new()
var camera:=Camera3D.new()
var light:=OmniLight3D.new()
var violet:=OmniLight3D.new()
var hero:=ShaderMaterial.new()
var target:=ShaderMaterial.new()
var clouds:Array[MeshInstance3D]=[]
var clock:=0.
var speed:=1.
var paused:=false
var cinematic:=true
var moments:Vector4
@onready var a:Skeleton3D=$Tempest.find_children("*","Skeleton3D")[0]
@onready var b:Skeleton3D=$Briar.find_children("*","Skeleton3D")[0]

func _ready() -> void:
	add_child(camera)
	warp.mesh=QuadMesh.new()
	warp.mesh.size=Vector2(2.,2.)
	warp.extra_cull_margin=100.
	warp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warp_mat:=ShaderMaterial.new()
	warp_mat.shader=preload("res://addons/sparkwright/forms/storm/refraction.gdshader")
	warp_mat.render_priority=110
	warp.material_override=warp_mat
	add_child(warp)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("080815")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("939be9")
	env.ambient_light_energy=.42
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.glow_enabled=true
	env.glow_intensity=.83
	env.glow_bloom=.014
	camera.environment=env
	get_viewport().msaa_3d=Viewport.MSAA_2X
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-51,-34,0)
	sun.shadow_enabled=true
	sun.light_color=Color("ffebd9")
	sun.light_energy=.79
	add_child(light)
	add_child(violet)
	violet.light_color=Color("9172ff")
	violet.omni_range=5.
	light.omni_range=6.
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(60,60)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://addons/sparkwright/forms/storm/tiles.gdshader")
	ground.material_override=mat
	add_child(ground)
	for i in 8:
		var puff:=MeshInstance3D.new()
		puff.mesh=QuadMesh.new()
		var m:=ShaderMaterial.new()
		m.shader=preload("res://addons/sparkwright/forms/storm/haze.gdshader")
		m.set_shader_parameter("hot",float(i>=4))
		puff.material_override=m
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clouds.append(puff)
		add_child(puff)
	for actor in [$Tempest,$Briar]:
		var ap:AnimationPlayer=actor.get_node("AnimationPlayer")
		ap.play(ap.get_animation_list()[0])
		ap.pause()
		var shell:MeshInstance3D=actor.find_children("*","MeshInstance3D")[0]
		var material:=hero if actor==$Tempest else target
		material.shader=preload("res://addons/sparkwright/forms/storm/shell.gdshader")
		shell.material_override=material
	$Storm.play()
	$Storm.set_process(false)
	$Storm/AnimationPlayer.pause()
	moments=$Storm/scar.material_override.get_shader_parameter("onset")
	add_child(arcs)
	add_child(ashes)
	add_child(rubble)
	pose(moments.w-.035)
	b.force_update_all_bone_transforms()
	var body:MeshInstance3D=$Briar.find_children("*","MeshInstance3D")[0]
	ashes.build(body,1300,false)
	rubble.build(body,61,true)
	sample(0.)
	var out:=OS.get_environment("STORM_FRAMES")
	if out!="":
		set_process(false)
		for frame in 330:
			if OS.has_environment("STORM_TEST") and frame not in [20,57,70,74,91,133,184,225,235,243,260,277,295,314,329]:
				continue
			sample(frame/60.)
			await RenderingServer.frame_post_draw
			if get_viewport().get_texture().get_image().save_png(out+"/%03d.png"%frame)!=OK:
				get_tree().quit(1)
				return
		get_tree().quit()

func _unhandled_key_input(event:InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		match event.keycode:
			KEY_SPACE: paused=not paused
			KEY_R: clock=0.; paused=false
			KEY_C: cinematic=not cinematic
			KEY_S: speed=.25 if speed==1. else 1.
			KEY_RIGHT: paused=true; clock+=1./60.
			KEY_LEFT: paused=true; clock-=1./60.

func _process(delta:float) -> void:
	clock=fposmod(clock+(0. if paused else delta*speed),$Storm.duration)
	sample(clock)

func bone(s:Skeleton3D,key:String) -> Vector3:
	return s.to_global(s.get_bone_global_pose(s.find_bone(key)).origin)

func pose(t:float) -> void:
	# Three frames of pose hold. Energy, lighting and camera keep moving.
	var age:=t-moments.y
	if age>0.:
		t-=minf(age,.05)*(1.-smoothstep(.05,.34,age))
	# Coil against the travel direction, hang, then accelerate into contact.
	var coil:=smoothstep(.02,.68,t)
	var drive:=clampf((t-.81)/(moments.y-.81),0.,1.)
	var drop:=drive*drive*(.38+.62*drive)
	var follow:=smoothstep(moments.w+.045,moments.w+.50,t)
	var apex:=sin(PI*follow)
	var retreat:=smoothstep(moments.w+.01,moments.w+.41,t)
	var px:=-2.03-.48*coil+1.68*drive*drive-1.06*retreat
	var py:=(2.95+.35*coil)*(1.-drop)+.31*apex
	$Tempest.position=Vector3(px,py,-.23-.31*sin(drive*PI)+.18*apex)
	$Tempest.rotation=Vector3(0.,1.10+.58*coil*(1.-drive)-.15*follow,-.47*sin(drive*PI))
	$Briar.position=Vector3(.56,0.,.18)
	$Briar.rotation.y=-1.08
	$Briar.scale=Vector3.ONE*.88
	for actor in [$Tempest,$Briar]:
		actor.get_node("AnimationPlayer").seek(t,true)
	a.force_update_all_bone_transforms()
	b.force_update_all_bone_transforms()

func sample(t:float) -> void:
	pose(t)
	$Storm/AnimationPlayer.seek(t,true)
	var hit:=t-moments.y
	var end:=t-moments.w
	var heat:=smoothstep(moments.z,moments.w,t)
	var white:=exp(-abs(end-.07)*19.)
	var shock:=exp(-maxf(0.,hit)*5.) if hit>=0 else 0.
	var power:=1.-smoothstep(.0,.55,end)
	var wide:=1.-smoothstep(.92,1.32,t)
	var zoom:=smoothstep(1.65,3.90,t)-smoothstep(4.,4.46,t)
	var shake:=.055*shock+.16*white
	var yaw:=.21-.104*t
	var look:=Vector3(-.13-.28*wide-.44*smoothstep(4.04,4.54,t),1.0+1.52*wide,.0)
	camera.fov=32.-9.*zoom+3.5*wide
	camera.position=look+Vector3(sin(yaw)*8.,4.36-wide*1.6,cos(yaw)*8.)*(1.+wide*.36)
	if not cinematic:
		camera.position=Vector3(5,7.3,10.5)
		camera.fov=41.
		look=Vector3(0,2.12,0)
	camera.look_at(look+Vector3(sin(t*190.),cos(t*211.),0)*shake)
	camera.environment.tonemap_exposure=1.+white*3.5+shock*.22
	hero.set_shader_parameter("energy",.032+power*.111+shock*.16)
	hero.set_shader_parameter("tick",t)
	target.set_shader_parameter("heat",heat)
	target.set_shader_parameter("erosion",smoothstep(-.03,.23,end))
	$Briar.visible=end<.23
	ashes.sample(end)
	rubble.sample(end)
	light.position=Vector3(.38,.86,.25)
	light.light_color=Color("a58cff").lerp(Color("ff5722"),heat)
	light.light_energy=.5+shock*7.+heat*1.45*(1.-smoothstep(.0,1.5,end))+white*42.
	violet.position=bone(a,"Chest")+Vector3(-.45,.73,.65)
	violet.light_energy=.76*power+.28
	var wave:=end if end>=0 else hit
	warp.visible=wave>=0. and wave<.38
	if warp.visible:
		var center:=camera.unproject_position(Vector3(.25,.7,.0))/get_viewport().get_visible_rect().size
		warp.material_override.set_shader_parameter("origin",center)
		warp.material_override.set_shader_parameter("radius",.015+wave*1.24)
		warp.material_override.set_shader_parameter("amplitude",.036*exp(-wave*6.))
	arcs.begin(camera,int(t*22.))
	var hand:=bone(a,"PalmR")
	var focus:=bone(b,"Chest").lerp(bone(b,"Crown"),.59)+Vector3(-.13,.0,.05)
	var tip:=hand.lerp(focus,smoothstep(-.35,0.,hit))
	tip.y+=.79*(1.-smoothstep(-.35,0.,hit))
	if end<.30:
		arcs.bolt(hand,tip,.074,power,.035,2)
		arcs.bolt(bone(a,"Crown")+Vector3(-1.7,4.8,-.45),hand,.043+.08*white,.19+.52*shock+.21*heat,.21,5)
		for key in ["PalmL","Crown","ShinR","ShinL"]:
			arcs.bolt(bone(a,"Chest"),bone(a,key),.031,.31*power,.078,1)
	if hit>=0. and end<.3:
		for key in ["PalmL","Crown","ShinR","ShinL","PalmR"]:
			arcs.bolt(focus,bone(b,key),.047,.48+heat*.28,.067,1)
		arcs.bolt(focus,Vector3(.47,.03,.17),.081,.76,.07,2)
		var radius:=(.12+2.78*(1.-exp(-6.*hit/1.05)))*(1.-.94*heat)
		for i in 12:
			var ang:=i*TAU/12.+t*.38
			var p:=Vector3(cos(ang),.0,sin(ang))*radius+Vector3.UP*.075
			var q:=Vector3(cos(ang+.51),.0,sin(ang+.51))*radius+Vector3.UP*.075
			arcs.bolt(p,q,.033,(.38+.28*sin(31.*t+i))*power,.085)
			if i%3==0:
				arcs.bolt(focus,p,.054,shock+.24*heat,.123,2)
	if end>=0. and end<.56:
		arcs.bolt(Vector3(-1.7,6.,-.2),Vector3(.3,.08,.1),.33,exp(-end*5.),.19,7)
	if hit<0.:
		var center:=bone(a,"Chest")
		for i in 36:
			var angle:=float(i)*TAU/36.+t*3.
			var next:=angle+TAU/36.
			var offset:=Vector3(cos(angle),.26*sin(angle+2.*t),sin(angle))
			var other:=Vector3(cos(next),.26*sin(next+2.*t),sin(next))
			var radius:=1.11-.74*smoothstep(-.55,.0,hit)
			arcs.bolt(center+offset*radius,center+other*radius,.056,.45+.34*sin(angle-t*12.),.031)
	for age in [hit,end]:
		if age>0. and age<.93:
			for j in 73:
				var angle:=j*2.39996
				var v:=1.2+3.3*fposmod(j*.617,1.)
				var dir:=Vector3(cos(angle),.24+fposmod(j*.312,1.)*.59,sin(angle))
				var head:Vector3=dir*v*age+Vector3.UP*(.3-age*age*2.2)
				if head.y>0.:
					arcs.bolt(head,head-dir*.105*(1.-age),.019,.86*(1.-age),.001)
	arcs.finish()
	for i in clouds.size():
		var puff:=clouds[i]
		var age:=(hit/1.36 if i<4 else end/1.62)-.025*float(i%4)
		puff.visible=age>0. and age<1.
		if puff.visible:
			var r:=(1.-exp(-age*4.))*(2.18 if i<4 else 1.53)
			puff.position=Vector3(cos(i*1.63)*r,.32+age*.74,sin(i*1.63)*r)
			puff.mesh.size=Vector2(3.8,2.25)*(.68+age)
			puff.material_override.set_shader_parameter("age",age)
