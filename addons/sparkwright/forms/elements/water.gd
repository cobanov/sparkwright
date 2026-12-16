extends MeshInstance3D
## Sweep irregular cross sections along a spine. The transported frame avoids
## flips at the top of each turn. UV.x stores distance, UV.y the local radius.
const SIDES:=12
var surface:=ArrayMesh.new()
var mat:=ShaderMaterial.new()
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var coords:=PackedVector2Array()
var indices:=PackedInt32Array()
var clock:=0.
var circle:=PackedVector2Array()
var topology:Dictionary[Vector2i,PackedInt32Array]={}

func _ready() -> void:
	for j in SIDES:
		circle.append(Vector2.from_angle(j*TAU/SIDES))
	mesh=surface
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.shader=preload("water.gdshader")
	mat.render_priority=-2
	material_override=mat

func begin(t:float) -> void:
	clock=t
	surface.clear_surfaces()
	vertices.clear()
	normals.clear()
	coords.clear()
	indices.clear()

func tube(path:PackedVector3Array,width:float,seed:float) -> void:
	if width<.003 or path.size()<3: return
	var last:=path.size()-1
	var length:=0.
	var axis:=Vector3.UP
	var key:=Vector2i(vertices.size(),last)
	if not topology.has(key):
		var triangles:=PackedInt32Array()
		for i in last:
			var k:=key.x+i*SIDES
			for j in SIDES:
				var b:=k+j
				var c:=k+(j+1)%SIDES
				triangles.append_array(PackedInt32Array([b,b+SIDES,c+SIDES,c+SIDES,c,b]))
		if topology.size()>=96: topology.clear()
		topology[key]=triangles
	indices.append_array(topology[key])
	for i in path.size():
		var tangent:=(path[mini(last,i+1)]-path[maxi(0,i-1)]).normalized()
		if i>0: length+=path[i].distance_to(path[i-1])
		if absf(axis.dot(tangent))>.998:
			axis=Vector3.RIGHT if absf(tangent.x)<.85 else Vector3.BACK
		var across:=tangent.cross(axis).normalized()
		axis=across.cross(tangent)
		var u:=float(i)/last
		var phase:=length*5.-clock*10.+seed
		var radius:=width*pow(maxf(.00001,sin(u*PI)),.47)*(.68+.55*u)
		radius*=1.+.24*sin(phase)+.12*cos(2.75*phase)+.075*sin(5.8*phase)
		var roll:=.7*sin(phase*.56)+.25*cos(phase*1.3)
		var wide:=axis*cos(roll)+across*sin(roll)
		var thin:=across*cos(roll)-axis*sin(roll)
		var uv:=Vector2(length+seed,radius)
		for j in SIDES:
			var a:=j*TAU/SIDES
			var ripple:=1.+.14*sin(3.*a+phase)+.09*cos(5.*a-phase*1.8)
			var v:=circle[j]
			var p:=wide*v.x+thin*(v.y*.47+.3*v.x*v.x)
			var radial:=(wide*v.x*.47+thin*v.y).normalized()
			vertices.append(path[i]+p*radius*ripple)
			normals.append(radial)
			coords.append(uv)

func finish() -> void:
	if vertices.is_empty(): return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=indices
	mat.set_shader_parameter("clock",clock)
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
