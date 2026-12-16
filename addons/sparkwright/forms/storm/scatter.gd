extends MultiMeshInstance3D
## Snapshot a posed mesh. Distribute the instances by triangle area.
var shader_mat:=ShaderMaterial.new()
func build(source:MeshInstance3D, count:int, rocks:bool) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=5731
	var points:=PackedVector3Array()
	var areas:=PackedFloat32Array()
	if not rocks:
		var posed:=source.bake_mesh_from_current_skeleton_pose()
		points=posed.get_faces()
		var total:=0.
		for j in range(0,points.size(),3):
			total+=(points[j+1]-points[j]).cross(points[j+2]-points[j]).length()
			areas.append(total)
		assert(total>0.)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=BoxMesh.new()
	mm.instance_count=count
	for i in count:
		var p:=Vector3(rng.randf_range(-1.,1.),.02,rng.randf_range(-.32,.32))
		if not rocks:
			var k:=3*mini(areas.size()-1,areas.bsearch(rng.randf()*areas[-1]))
			var u:=sqrt(rng.randf())
			p=source.to_global(points[k].lerp(points[k+1].lerp(points[k+2],rng.randf()),u))
		var size:=rng.randf_range(.05,.20) if rocks else rng.randf_range(.007,.031)
		var basis:=Basis.from_euler(Vector3(rng.randf(),rng.randf(),rng.randf())*TAU)
		mm.set_instance_transform(i,Transform3D(basis.scaled(Vector3(1.,.72,.63)*size),p))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1))
	multimesh=mm
	custom_aabb=AABB(Vector3(-7,-4,-7),Vector3(14,12,14))
	shader_mat.shader=preload("ash.gdshader")
	shader_mat.set_shader_parameter("stone",rocks)
	material_override=shader_mat
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sample(t:float) -> void:
	visible=t>=0.
	shader_mat.set_shader_parameter("age",t)
