extends MeshInstance3D
## Batch tapered ribbons along world-space paths. Path order is tail to head.
var mesh_data:=ImmediateMesh.new()
var material:=ShaderMaterial.new()
var eye:=Vector3.ZERO
var drawing:=false

func _ready() -> void:
	mesh=mesh_data
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader=preload("silk.gdshader")

func begin(kind:int,t:float,camera:Camera3D) -> void:
	mesh_data.clear_surfaces()
	material.set_shader_parameter("kind",kind)
	material.set_shader_parameter("clock",t)
	eye=camera.global_position
	drawing=false

func trace(path:PackedVector3Array,width:float,opacity:float) -> void:
	if path.size()<3 or opacity<.012 or width<=.001:
		return
	if not drawing:
		mesh_data.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
		drawing=true
	var normal:=Vector3.ZERO
	var left:=Vector3.ZERO
	var right:=Vector3.ZERO
	var end:=path.size()-1
	var du:=1./end
	mesh_data.surface_set_color(Color(1,1,1,clampf(opacity,0.,1.)))
	for i in path.size():
		var u:=float(i)/end
		var axis:=path[mini(i+1,end)]-path[maxi(i-1,0)]
		var cross:=axis.cross(eye-path[i]).normalized()
		if cross.dot(normal)<0.:
			cross=-cross
		normal=cross
		var size:=width*pow(maxf(0.,sin(PI*u)),.56)*(.42+.96*u)
		var a:=path[i]-normal*size
		var b:=path[i]+normal*size
		if i>0:
			for k in [0,1,2,2,1,3]:
				mesh_data.surface_set_uv(Vector2(u-du if k<2 else u,k%2))
				mesh_data.surface_add_vertex(left if k==0 else right if k==1 else a if k==2 else b)
		left=a
		right=b

func finish() -> void:
	if drawing:
		mesh_data.surface_end()
