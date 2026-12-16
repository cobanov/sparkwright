extends Node3D
const Spells=preload("res://addons/sparkwright/forms/arcana/spells.gd")
var fx:=Spells.new()
var cam:=Camera3D.new()
var stage:=ShaderMaterial.new()
var title:=Label.new()
var index:=0
var time:=0.
var speed:=1.
var hold:=false
var repeat:=false
var capture:=false
var balanced:=false
var key:=DirectionalLight3D.new()

func _ready():
	add_child(cam)
	add_child(fx)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.038,.056,.081)
	env.glow_enabled=true
	env.ssao_radius=.47
	env.ssao_intensity=1.8
	env.ssao_light_affect=.31
	env.glow_intensity=.71
	env.glow_bloom=.012
	env.glow_hdr_threshold=.92
	env.tonemap_exposure=.88
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	var hdr:=PanoramaSkyMaterial.new()
	hdr.panorama=preload("studio/studio_small_09_1k.hdr")
	hdr.energy_multiplier=.23
	env.sky=Sky.new()
	env.sky.sky_material=hdr
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy=.59
	env.sky_rotation=Vector3(0.,.72,0.)
	cam.environment=env
	key.rotation_degrees=Vector3(-48,-38,0.)
	key.light_color=Color("ffeaca")
	key.light_energy=1.27
	key.shadow_blur=1.25
	key.shadow_normal_bias=.52
	key.shadow_enabled=true
	key.directional_shadow_max_distance=17.
	add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-29,137,0.)
	rim.light_color=Color("86baff")
	rim.light_energy=1.12
	add_child(rim)
	cam.fov=33.
	set_balanced(OS.get_environment("ARCANA_BALANCED")=="1")
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(32,32)
	stage.shader=preload("res://addons/sparkwright/forms/arcana/floor.gdshader")
	stage.set_shader_parameter("slate_color",preload("studio/slate_floor_02_diff_1k.jpg"))
	stage.set_shader_parameter("slate_normal",preload("studio/slate_floor_02_nor_gl_1k.jpg"))
	stage.set_shader_parameter("slate_arm",preload("studio/slate_floor_02_arm_1k.jpg"))
	ground.material_override=stage
	add_child(ground)
	var ui:=CanvasLayer.new()
	add_child(ui)
	ui.add_child(title)
	var size:=get_viewport().get_visible_rect().size
	title.position=Vector2(.037*size.x,.048*size.y)
	title.add_theme_font_size_override("font_size",maxi(14,int(size.y*.031)))
	var out:=OS.get_environment("ARCANA_OUT")
	if out.is_empty():
		sample(0,0.)
		return
	capture=true
	var fps:=maxi(1,int(OS.get_environment("ARCANA_FPS")))
	var beats:=OS.get_environment("ARCANA_BEATS")
	var times:=beats.split_floats(",") if beats!="" else PackedFloat64Array()
	for id in Spells.NAMES.size():
		for i in (times.size() if beats!="" else fps*3):
			sample(id,times[i] if beats!="" else float(i)/fps)
			await RenderingServer.frame_post_draw
			var name:="%s/%02d-%03d.jpg"%[out,id,i]
			if get_viewport().get_texture().get_image().save_jpg(name,.965)!=OK:
				get_tree().quit(1)
				return
	get_tree().quit()

# Keep the same effect geometry, light paths and timing in both profiles.
func set_balanced(enabled:bool):
	balanced=enabled
	var viewport:=get_viewport()
	viewport.scaling_3d_scale=.80 if enabled else 1.
	viewport.msaa_3d=Viewport.MSAA_DISABLED if enabled else Viewport.MSAA_2X
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if enabled else Viewport.SCREEN_SPACE_AA_DISABLED
	cam.environment.ssao_enabled=not enabled
	key.light_angular_distance=0. if enabled else 1.6

func sample(id:int,t:float):
	var power:=fx.energy(id,fx.motion_time(id,t))
	var look:=Vector3(0.,1.19,0.)
	var yaw:=.13*sin(t*TAU/3.)
	cam.position=look+Vector3(yaw*7.6,2.84,7.65-.28*power)
	cam.look_at(look)
	fx.draw_spell(id,t,cam)
	var c:Color=fx.a
	stage.set_shader_parameter("ink",Vector3(c.r,c.g,c.b))
	stage.set_shader_parameter("power",power)
	stage.set_shader_parameter("style",id)
	stage.set_shader_parameter("time",fx.t)
	title.text="%02d    /    %s"%[id+1,Spells.NAMES[id].to_upper()]
	title.modulate=c.lightened(.57)

func _process(delta):
	if capture or hold:return
	time+=delta*speed
	if time>=3.:
		time=fposmod(time,3.)
		if not repeat:index=(index+1)%Spells.NAMES.size()
	sample(index,time)

func _unhandled_key_input(event):
	if not event.pressed or event.echo:return
	match event.keycode:
		KEY_LEFT,KEY_RIGHT:
			index=posmod(index+(1 if event.keycode==KEY_RIGHT else -1),Spells.NAMES.size())
			time=0.
			hold=false
		KEY_SPACE:hold=not hold
		KEY_R:time=0.; hold=false
		KEY_B:set_balanced(not balanced)
		KEY_L:repeat=not repeat
		KEY_S:speed=.25 if speed==1. else 1.
	sample(index,time)
