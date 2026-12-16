extends Node3D
## Orthographic guard drill. Automatic preview or hold Space in manual mode.
const BLUE := "22caff"
const RED := "ff452c"
const DARK := "142133"
const WHITE := "c2d9e6"
const CYCLE := 8.5
var stride := 0.
var fired := -8.
var launched := 0
var misses := 0
var tip := Vector3.ZERO
var start := Vector3.ZERO
var velocity := Vector3.ZERO
var active := false
const OPEN := .42
var clock := 0.0
var auto := true
var guard := 0.0
var strikes := 0
var damage := 0
var recent := -8.0
var hurt := -8.0

var camera := Camera3D.new()
var player: Node3D
var enemy: Node3D
var beam := Node3D.new()
var muzzle := OmniLight3D.new()
var glow := OmniLight3D.new()
var hud := Label.new()
var hearts: Array[ColorRect] = []
var charge: Array[ColorRect] = []
var output := OS.get_environment("GUARD_FRAMES")
@onready var ward: SwEffect = $Shield
@onready var anim: AnimationPlayer = $Shield/AnimationPlayer

func part(parent: Node3D, at: Vector3, size: Vector3, color: String, emission:=0.0, shape:="box") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if shape=="box":
		node.mesh=BoxMesh.new()
	elif shape=="ball":
		node.mesh=SphereMesh.new()
	else:
		var cyl:=CylinderMesh.new()
		cyl.radial_segments=8 if shape=="oct" else 48
		cyl.height=1.
		cyl.top_radius=.5
		cyl.bottom_radius=.5
		node.mesh=cyl
	node.scale=size
	node.position=at
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.metallic=.38
	mat.roughness=.38
	if emission>0:
		mat.emission_enabled=true
		mat.emission=Color(color)
		mat.emission_energy_multiplier=emission
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=mat
	parent.add_child(node)
	return node

func joint(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var n:=Node3D.new()
	n.name=id
	n.position=at
	parent.add_child(n)
	return n

func actor(side: int) -> Node3D:
	var col:=BLUE if side==1 else RED
	var armor:=WHITE if side==1 else "c84633"
	var root:=joint(self,"Sentinel" if side==1 else "Raider",Vector3(-side*3.20,0,0))
	root.rotation.y=0 if side==1 else PI
	for i in [-1,1]:
		var leg:=joint(root,"Leg"+str(i),Vector3(0,.82,i*.17))
		leg.rotation.z=.32*i
		part(leg,Vector3(0,-.19,0),Vector3(.30,.46,.24),DARK,0,"oct")
		part(leg,Vector3(.05,-.41,0),Vector3(.32,.21,.27),armor,0,"oct")
		part(leg,Vector3(0,-.6,0),Vector3(.29,.32,.25),"354961",0,"oct")
		part(root,Vector3(.06+.23*i,.10,i*.18),Vector3(.46,.20,.30),DARK).name="Foot"+str(i)
	var body:=joint(root,"Body",Vector3(0,.80,0))
	part(body,Vector3(0,.24,0),Vector3(.48,.65,.59),DARK,0,"oct")
	part(body,Vector3(.01,.44,0),Vector3(.55,.40,.75),armor,0,"oct")
	part(body,Vector3(.276,.48,0),Vector3(.06,.13,.30),col,3.)
	part(body,Vector3(-.31,.35,0),Vector3(.22,.57,.48),"30465c")
	for i in [-1,1]:
		part(body,Vector3(-.43,.38,i*.13),Vector3(.035,.35,.065),col,2.)
		var arm:=joint(body,"Arm"+str(i),Vector3(.0,.51,i*.39))
		part(arm,Vector3(.06,0,0),Vector3(.40,.33,.34),armor,0,"oct")
		part(arm,Vector3(.28,0,0),Vector3(.43,.19,.21),DARK)
		part(arm,Vector3(.49,.02,0),Vector3(.32,.26,.25),armor)
		part(arm,Vector3(.68,.02,0),Vector3(.19,.23,.22),DARK,0,"ball")
		part(arm,Vector3(.56,.02,0),Vector3(.045,.28,.27),col,2.)
	part(body,Vector3(0,.83,0),Vector3(.56,.54,.54),armor,0,"ball")
	part(body,Vector3(.115,.84,0),Vector3(.46,.32,.55),"091323",0,"ball")
	part(body,Vector3(.17,.86,0),Vector3(.41,.093,.54),col,2.7,"ball")
	part(body,Vector3(-.06,1.08,0),Vector3(.36,.065,.105),col,1.2)
	if side==-1:
		var emitter:=joint(body,"Emitter",Vector3(.73,.58,-.24))
		part(emitter,Vector3.ZERO,Vector3(.67,.31,.34),DARK)
		part(emitter,Vector3(.07,.14,0),Vector3(.52,.09,.28),armor)
		part(emitter,Vector3(.39,0,0),Vector3(.18,.23,.23),col,3.)
		part(emitter,Vector3(.04,0,-.18),Vector3(.41,.056,.03),col,2.)
	return root

func arena() -> void:
	add_child(camera)
	get_viewport().msaa_3d=Viewport.MSAA_4X
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=6.6
	camera.position=Vector3(7.7,8.8,10.6)
	camera.look_at(Vector3(0,.77,0))
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("070f21")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("96b8ee")
	env.ambient_light_energy=.58
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.glow_enabled=true
	env.glow_intensity=.92
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-53,-38,0)
	sun.light_energy=1.55
	sun.shadow_enabled=true
	for x in range(-8,9):
		for z in range(-8,9):
			part(self,Vector3(1.2*x,-.135,1.2*z),Vector3(1.182,.25,1.182),"263953" if (x+z)%3 else "21334a")
	for side in [-1,1]:
		var col:=RED if side==1 else BLUE
		for j in range(-6,7):
			part(self,Vector3(.9*j,.005,side*1.85),Vector3(.76,.012,.028),"778ea4")
			part(self,Vector3(.9*j,.09,side*3.32),Vector3(.88,.19,.28),DARK)
			part(self,Vector3(.9*j,.195,side*3.32),Vector3(.64,.02,.045),BLUE if j<0 else RED,1.2)
		for j in [-1,1]:
			var at:=Vector3(side*4.4,0,j*2.76)
			part(self,at+Vector3.UP*.38,Vector3(1.24,.76,.92),DARK)
			part(self,at+Vector3.UP*.80,Vector3(1.31,.12,.98),"526378")
			for i in [-1,1]:
				part(self,at+Vector3(i*.45,.44,0),Vector3(.14,.90,1.02),"283c53")
			part(self,at+Vector3(0,.53,.47),Vector3(.6,.06,.045),col,2.)
		for layer in 3:
			var radius:float=[2.32,2.18,2.12][layer]
			part(self,Vector3(side*3.2,.008+layer*.014,0),Vector3(radius,.025,radius),[DARK,col,"1a293d"][layer],1.5 if layer==1 else 0.,"disc")
		for j in 12:
			var angle:=j*TAU/12
			part(self,Vector3(side*3.2+.94*cos(angle),.055,.94*sin(angle)),Vector3(.09,.012,.027),col,.8).rotation.y=-angle
	for j in range(-4,5):
		part(self,Vector3(0,.004,.39*j),Vector3(.035,.01,.18),"8ba6c0")
	player=actor(1)
	enemy=actor(-1)
	add_child(beam)
	part(beam,Vector3.ZERO,Vector3(.085,.085,1.),RED,5.,"ball")
	part(beam,Vector3.ZERO,Vector3(.044,.044,1.04),"fff4b5",6.,"ball")
	for lamp in [glow,muzzle]:
		add_child(lamp)
		lamp.omni_range=2.7
	muzzle.light_color=Color(RED)
	ward.rotation.y=PI/2
	ward.position=Vector3(-2.22,1.22,0)
	ward.scale=Vector3.ONE*1.16

func interface() -> void:
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	var panel:=ColorRect.new()
	panel.color=Color("091424df")
	panel.position=Vector2(20,20)
	panel.size=Vector2(392,68)
	canvas.add_child(panel)
	canvas.add_child(hud)
	hud.position=Vector2(34,28)
	hud.add_theme_font_size_override("font_size",15)
	for row in 2:
		for i in 5:
			var bar:=ColorRect.new()
			bar.position=Vector2(35+i*73,56+row*12)
			bar.size=Vector2(69,7)
			canvas.add_child(bar)
			if row==0:
				charge.append(bar)
			else:
				hearts.append(bar)
	var help:=Label.new()
	canvas.add_child(help)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left=24
	help.offset_top=-40
	help.text="WASD   Move      M   Auto / Manual      Space   Guard      R   Restart"
	help.add_theme_color_override("font_shadow_color",Color.BLACK)
	help.add_theme_constant_override("shadow_offset_y",2)
	help.visible=output.is_empty()

func _ready() -> void:
	arena()
	interface()
	ward.play()
	ward.get_node("ward").set_instance_shader_parameter("sw_alpha",.66)
	ward.set_process(false)
	anim.pause()
	if not output.is_empty():
		set_process(false)
		for frame in int(CYCLE*60):
			step_scene(frame/60.,1./60.)
			if OS.has_environment("GUARD_TEST") and frame not in [67,89,129,148,221,285,347,406,441]:
				continue
			await RenderingServer.frame_post_draw
			if get_viewport().get_texture().get_image().save_png(output+"/%03d.png"%frame)!=OK:
				get_tree().quit(1)
				return
		print("blocked=",strikes," damage=",damage," evaded=",misses)
		get_tree().quit()

func reset() -> void:
	clock=0
	guard=0
	strikes=0
	damage=0
	launched=0
	misses=0
	active=false
	stride=0
	fired=-8.
	player.position=Vector3(-3.2,0,0)
	recent=-8.
	hurt=-8.

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		if event.keycode==KEY_M:
			auto=not auto
			reset()
		elif event.keycode==KEY_R:
			reset()

func _process(delta:float) -> void:
	var remaining:=minf(delta,.25)
	while remaining>0.000001:
		var dt:=minf(1./60.,remaining)
		clock+=dt
		if clock>=CYCLE:
			reset()
		step_scene(clock,dt)
		remaining-=dt

func move_player(t:float,dt:float) -> void:
	var before:=player.position
	if auto:
		var slide:=smoothstep(.90,1.46,t)-smoothstep(2.65,4.15,t)
		var back:=smoothstep(3.1,4.5,t)-smoothstep(5.,6.6,t)
		player.position=Vector3(-3.2+.88*slide+.52*back,0,1.26*slide-1.18*back)
	else:
		var x:=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
		var z:=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
		var side:=camera.global_basis.x
		var forward:=Vector3(-side.z,0,side.x)
		player.position+=(side*x+forward*z).normalized()*dt*3.4
		player.position.x=clampf(player.position.x,-3.88,-1.48)
		player.position.z=clampf(player.position.z,-1.48,1.48)
	var facing:=(enemy.position-player.position).normalized()
	player.rotation.y=atan2(-facing.z,facing.x)
	enemy.rotation.y=player.rotation.y+PI
	var distance:=before.distance_to(player.position)
	stride+=distance*6.
	for i in [-1,1]:
		var swing:float=sin(stride)*i*minf(1.,distance/maxf(.001,dt)*.55)
		player.get_node("Leg"+str(i)).rotation.z=.32*i+.29*swing
		player.get_node("Foot"+str(i)).position=Vector3(.06+.23*i+.21*swing,.10+.11*maxf(0.,swing),i*.18)
	if strikes<5:
		ward.position=player.position+facing*.98+Vector3.UP*1.22
		ward.rotation.y=player.rotation.y+PI/2

# Clip the segment in the moving shield's local space against its curved face.
func contact(a:Vector3,b:Vector3) -> float:
	var v:=b-a
	var qa:=.34*(v.x*v.x+v.y*v.y)
	var qb:=v.z+.68*(a.x*v.x+a.y*v.y)
	var qc:=a.z-.34+.34*(a.x*a.x+a.y*a.y)
	var disc:=qb*qb-4.*qa*qc
	if qc<0 or qb>=0 or disc<0:
		return INF
	var u:=2.*qc/(-qb+sqrt(disc))
	if u>1.:
		return INF
	var point:=a+v*u
	return u if Vector2(point.x,point.y).length()<=.98 else INF

func step_scene(t:float,dt:float) -> void:
	var prev:=player.position
	var prev_transform:=ward.global_transform.affine_inverse()
	move_player(t,dt)
	var raised:bool=(t>=1.56 if auto else Input.is_key_pressed(KEY_SPACE) and damage<5)
	guard=move_toward(guard,1. if raised else 0.,dt/OPEN)
	var origin:=enemy.to_global(Vector3(1.12,1.38,-.24))
	if damage<5 and launched<6 and t>=.8+launched*1.08:
		var aim:=player.position+Vector3.UP*(1.16+.22*sin(launched*2.4))
		velocity=origin.direction_to(aim)*8.3
		tip=origin
		start=origin
		fired=t
		launched+=1
		active=true
	beam.visible=false
	if active:
		var next:=tip+velocity*dt
		var local_a:=prev_transform*tip
		var local_b:=ward.to_local(next)
		var u:=contact(local_a,local_b) if guard>=.84 and strikes<5 else INF
		var body_a:=tip-prev-Vector3.UP*1.17
		var body_b:=next-player.position-Vector3.UP*1.17
		var closest:=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,body_a,body_b)
		if is_finite(u):
			var p:=local_a.lerp(local_b,u)
			ward.set_param("hit_x",p.x)
			ward.set_param("hit_y",p.y)
			recent=t
			strikes+=1
			active=false
		elif closest.length()<=.46:
			hurt=t
			damage+=1
			active=false
		elif (next-player.position).dot(velocity.normalized())>1.6:
			misses+=1
			active=false
		tip=next
		if active:
			var length:=minf(1.18,start.distance_to(tip))
			beam.visible=true
			beam.position=tip-velocity.normalized()*length*.5
			beam.look_at(tip)
			beam.scale=Vector3(1,1,length)
	var broken:=strikes>=5
	var shot:=t-fired
	var since:=t-recent
	var kick:=exp(-maxf(0,shot)*15.) if shot>=0 else 0.
	var shock:=exp(-since*8.)*sin(since*20.)
	var hit:=exp(-(t-hurt)*6.) if t>=hurt else 0.
	var brace:=guard*(1.-smoothstep(.15,.68,since) if broken else 1.)
	var body:Node3D=player.get_node("Body")
	body.rotation.z=.16*shock+.31*hit-.14*brace
	body.position.y=.82+.023*sin(4.*t)-.095*brace
	body.position.x=-.09*shock-.12*hit
	body.get_node("Arm1").rotation.z=-1.35+brace*1.27
	body.get_node("Arm-1").rotation.z=-1.1+.46*brace
	var rival:Node3D=enemy.get_node("Body")
	rival.rotation.z=.13*kick-.06
	rival.position.y=.80+.016*sin(4.*t)
	rival.get_node("Arm1").rotation.z=-.46
	rival.get_node("Arm-1").rotation.z=.08
	muzzle.position=origin
	muzzle.light_energy=kick*7.
	ward.visible=(guard>.01 and not broken) or (broken and since<2.48)
	ward.get_node("ward").set_instance_shader_parameter("hold_guard",0. if broken else 1.)
	var sample_time:=guard*2.39
	if broken:
		sample_time=minf(4.99,2.50+since)
	elif since<.86 and guard>=.84:
		sample_time=2.50+since
	anim.seek(sample_time,true)
	glow.position=ward.position
	glow.light_color=Color(BLUE)
	glow.light_energy=brace*.70+4.8*exp(-since*8.)
	hud.text=("AUTO" if auto else "MANUAL")+"    /    "+("DOWN" if damage>=5 else "SHATTERED" if broken else "GUARD" if guard>=.84 else "EXPOSED")+"   /   %d BLOCK   %d EVADE"%[strikes,misses]
	for i in 5:
		charge[i].color=Color(BLUE) if i<5-strikes else Color("273449")
		hearts[i].color=Color("65e8ad") if i<5-damage else Color("7c2933")
