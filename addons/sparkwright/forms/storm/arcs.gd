extends MeshInstance3D
## World-space ribbon batch. Call begin once per frame, then bolt, then finish.
var batch:=ImmediateMesh.new()
var mat:=ShaderMaterial.new()
var eye:=Vector3.ZERO
var rng:=RandomNumberGenerator.new()
var started:=false

func _ready() -> void:
	mesh=batch
	mat.shader=preload("arc.gdshader")
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func begin(camera:Camera3D, tick:int) -> void:
	batch.clear_surfaces()
	eye=camera.global_position
	rng.seed=8129+tick
	started=false

func bolt(a:Vector3,b:Vector3,width:float,amount:float,noise:float,branches:=0) -> void:
	if amount<.004 or a.distance_squared_to(b)<.0001:
		return
	if not started:
		batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
		started=true
	var axis:=(b-a).normalized()
	var across:=axis.cross(eye-a).normalized()
	var depth:=axis.cross(across)
	var previous:=a
	var prev_w:=width*.60
	var steps:=clampi(int(a.distance_to(b)*8.),5,44)
	for j in range(1,steps+1):
		var f:=float(j)/steps
		var mid:=a.lerp(b,f)
		if j<steps:
			mid+=(across*rng.randf_range(-1.,1.)+depth*rng.randf_range(-.6,.6))*noise
		var w:=width*(.4+.72*sin(PI*f))
		var side:=across*w
		var prior:=across*prev_w
		batch.surface_set_color(Color(.48,.29,1.,clampf(amount,0.,1.)))
		for k in [0,1,2,2,1,3]:
			var v:=float(k%2)
			batch.surface_set_uv(Vector2(f,v))
			batch.surface_add_vertex((previous if k<2 else mid)+(prior if k<2 else side)*(v*2.-1.))
		if branches>0 and j%maxi(3,steps/(branches+1))==0 and j<steps:
			bolt(mid,mid+axis*.33+across*rng.randf_range(-.64,.64)+depth*.17,width*.42,amount*.64,noise*.65)
		previous=mid
		prev_w=w

func finish() -> void:
	if started:
		batch.surface_end()
