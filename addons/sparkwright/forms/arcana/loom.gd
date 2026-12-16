extends MeshInstance3D
## Stateless world-space meshes. Each section is composited in submission order.
var surface:=ArrayMesh.new()
var material:=ShaderMaterial.new()
var pos:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var attr:=PackedVector2Array()
var colors:=PackedColorArray()
var ix:=PackedInt32Array()
var right:=Vector3.RIGHT
var up:=Vector3.UP
var eye:=Vector3.BACK
var style:=0
var physical:=MeshInstance3D.new()
var faces:=ArrayMesh.new()
var face_indices:=PackedInt32Array()
var stone:=ShaderMaterial.new()
var liquid:=ShaderMaterial.new()
var silver:=ShaderMaterial.new()
var drops:=MultiMeshInstance3D.new()
const Y:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const O:=Vector3.ZERO

func _ready():
	add_child(physical)
	# Own even unused render nodes so one-shot casts release all their RIDs.
	for part in [drops,plume,shell]:
		part.visible=false
		add_child(part)
	physical.mesh=faces
	physical.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	stone.shader=preload("matter.gdshader")
	stone.set_shader_parameter("stone_color",preload("rock/rock_face_03_diff_1k.jpg"))
	stone.set_shader_parameter("stone_normal",preload("rock/rock_face_03_nor_gl_1k.jpg"))
	stone.set_shader_parameter("stone_arm",preload("rock/rock_face_03_arm_1k.jpg"))
	liquid.shader=preload("liquid.gdshader")
	liquid.render_priority=-2
	silver.shader=preload("quicksilver.gdshader")
	mesh=surface
	material.shader=preload("ink.gdshader")
	material_override=material
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func begin(cam:Camera3D,t:float):
	var local_basis:=global_basis.inverse()*cam.global_basis
	right=local_basis.x.normalized()
	up=local_basis.y.normalized()
	eye=to_local(cam.global_position)
	material.set_shader_parameter("clock",t)
	physical.material_override=liquid if style==4 else stone
	var mat:=liquid if style==4 else stone
	mat.set_shader_parameter("clock",t)
	stone.set_shader_parameter("style",style)
	material.set_shader_parameter("style",style)

func clear_geometry():
	pos.clear()
	normals.clear()
	uv.clear()
	attr.clear()
	colors.clear()
	ix.clear()
	face_indices.clear()
	faces.clear_surfaces()
	drops.visible=false
	plume.visible=false
	shell.visible=false
	surface.clear_surfaces()

func submit():
	if pos.is_empty(): return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pos
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=attr
	data[Mesh.ARRAY_INDEX]=ix
	if not ix.is_empty():
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	if not face_indices.is_empty():
		data[Mesh.ARRAY_INDEX]=face_indices
		faces.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

func metal_drop(i:int,p:Vector3,r:float,stretch:float=1.):
	if drops.multimesh==null:
		var ball:=SphereMesh.new()
		ball.radius=1.
		ball.height=2.
		ball.radial_segments=64
		ball.rings=40
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=ball
		batch.instance_count=19
		drops.multimesh=batch
		drops.material_override=silver
	drops.visible=true
	var lateral:=1./sqrt(stretch)
	drops.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(lateral,stretch,lateral)*maxf(r,.0001)),p))

func vertex(p:Vector3,c:Color,u:float,v:float,e:float,k:float,n:Vector3=Y):
	pos.append(p)
	colors.append(c)
	uv.append(Vector2(u,v))
	attr.append(Vector2(e,k))
	normals.append(n)

func quad(b:int,dst:PackedInt32Array=ix):
	dst.append(b)
	dst.append(b+1)
	dst.append(b+2)
	dst.append(b+2)
	dst.append(b+1)
	dst.append(b+3)

func orb(p:Vector3,r:float,c:Color,e:float=1.,k:int=1,aspect:float=1.):
	if r<.002 or c.a<.005: return
	var dx:=right*r
	var dy:=up*r*aspect
	quad(pos.size())
	vertex(p-dx+dy,c,0,0,e,k)
	vertex(p+dx+dy,c,1,0,e,k)
	vertex(p-dx-dy,c,0,1,e,k)
	vertex(p+dx-dy,c,1,1,e,k)

func strip(path:PackedVector3Array,w:float,c:Color,e:float=1.,k:int=0,taper:float=.68,flat:Vector3=O):
	if path.size()<2 or w<.0005 or c.a<.004:return
	var last:=path.size()-1
	var prev:=O
	for i in path.size():
		var u:=float(i)/last
		var d:=path[mini(last,i+1)]-path[maxi(0,i-1)]
		var side:=d.cross(eye-path[i]).normalized() if flat==O else flat
		if prev.dot(side)<0.: side=-side
		prev=side
		var width:=w if taper==0. else w*pow(maxf(.0003,sin(PI*u)),taper)
		if i>0:quad(pos.size()-2)
		vertex(path[i]-side*width,c,u,0,e,k)
		vertex(path[i]+side*width,c,u,1,e,k)

func shard(p:Vector3,d:Vector3,r:float,c:Color,e:float=1.,spin:float=0.,bulge:float=.27):
	if r<.001 or d.length_squared()<.00001:return
	var axis:=d.normalized()
	var side:=axis.cross(X if absf(axis.x)<.87 else Z).normalized()
	var other:=axis.cross(side)
	if style==3 or style==22:
		plate(p,d,r,c,e,spin,side,other)
		return
	var a:=p+d*bulge
	var tip:=p+d
	for j in 5:
		var angle:=j*TAU/5.+spin
		var v:=a+(side*cos(angle)+other*sin(angle))*r
		angle+=TAU/5.
		var w:=a+(side*cos(angle)+other*sin(angle))*r
		var n:=(w-v).cross(tip-v).normalized()
		quad(pos.size(),face_indices)
		vertex(p,c,.5,0,e,3,n)
		vertex(v,c,0,.48,e,3,n)
		vertex(w,c,1,.48,e,3,n)
		vertex(tip,c,.5,1,e,3,n)

func plate(p:Vector3,d:Vector3,r:float,c:Color,e:float,spin:float,x:Vector3,z:Vector3):
	# A cleaved cap, five tapered sides and three distinct strata.
	var low:=PackedVector3Array()
	var high:=PackedVector3Array()
	for j in 6:
		var q:=(j%5)*TAU/5.+spin
		var dir:=x*cos(q)+z*sin(q)
		low.append(p+dir*r*.78)
		high.append(p+d*(.82+.145*sin(q+spin))+dir*r*(.54+.19*sin(q*3.+spin)))
	for j in 5:
		var q:=j*TAU/5.+spin
		var n:=x*cos(q)+z*sin(q)
		var u:=.52*j+spin
		var v:=.52*(j+1)+spin
		var l:=low[j]
		var h:=high[j]
		var ln:=low[j+1]
		var hn:=high[j+1]
		var mid:=p+d*.43+(l-p)*1.34
		var next:=p+d*.43+(ln-p)*1.34
		quad(pos.size(),face_indices)
		vertex(l,c,u,0.,e,3,n)
		vertex(ln,c,v,0.,e,3,n)
		vertex(mid,c,u,.43,e,3,n)
		vertex(next,c,v,.43,e,3,n)
		quad(pos.size(),face_indices)
		vertex(mid,c,u,.43,e,3,n)
		vertex(next,c,v,.43,e,3,n)
		vertex(h,c,u,1.,e,3,n)
		vertex(hn,c,v,1.,e,3,n)
		var k:=pos.size()
		face_indices.append_array(PackedInt32Array([k,k+1,k+2]))
		vertex(h,c,u,.91,e,3,n)
		vertex(hn,c,v,.91,e,3,n)
		vertex(p+d*.85,c,u+.26,.79,e,3,n)

# A shared repeatable 3D lattice. Filtering and advection run on the GPU.
static var field:ImageTexture3D
var plume:=MeshInstance3D.new()
var fire:=ShaderMaterial.new()
@export var volumetric_fire:=true

func smoke(t:float):
	if not volumetric_fire or t<=.74 or t>=2.85:return
	if field==null:
		var slices:Array[Image]=[]
		var rng:=RandomNumberGenerator.new()
		rng.seed=17492
		for i in 48:
			var bytes:=PackedByteArray()
			bytes.resize(48*48)
			for j in 576:bytes.encode_u32(j*4,rng.randi())
			slices.append(Image.create_from_data(48,48,false,Image.FORMAT_R8,bytes))
		field=ImageTexture3D.new()
		field.create(Image.FORMAT_R8,48,48,48,false,slices)
	if plume.mesh==null:
		plume.mesh=BoxMesh.new()
		plume.mesh.size=Vector3(4.24,3.76,4.24)
		plume.position=Y*1.88
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.shader=preload("plume.gdshader")
		fire.set_shader_parameter("field",field)
		fire.render_priority=-3
		plume.material_override=fire
	plume.visible=true
	fire.set_shader_parameter("style",style)
	fire.set_shader_parameter("clock",t)

var shell:=MeshInstance3D.new()
var membrane:=ShaderMaterial.new()
func shield(p:Vector3,r:float,c:Color,t:float,impact:Vector3=Y,elapsed:float=4.):
	if r<.005:return
	if shell.mesh==null:
		var sphere:=SphereMesh.new()
		sphere.radius=1.
		sphere.height=2.
		shell.mesh=sphere
		membrane.shader=preload("membrane.gdshader")
		membrane.render_priority=-1
		shell.material_override=membrane
		shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.visible=true
	shell.position=p
	shell.scale=Vector3.ONE*r
	membrane.set_shader_parameter("clock",t)
	membrane.set_shader_parameter("style",style)
	membrane.set_shader_parameter("tone",Vector3(c.r,c.g,c.b))
	membrane.set_shader_parameter("strike",impact)
	membrane.set_shader_parameter("elapsed",elapsed)

# Curved, independently opening petals. The side edges rise and the lip folds back.
func petal(center:Vector3,q:float,layer:int,s:float,c:Color):
	if s<.003:return
	for j in 8:
		for i in 15:
			var u:=i/14.
			if i>0:quad(pos.size()-2,face_indices)
			for side in 2:
				var v:=(j+side)*.25-1.
				var l:=u*(1.-.18*v*v+.038*cos(7.*v+layer))
				var r:=.12+pow(l,1.36)*(1.67-.386*layer)*(.42+.58*s)
				var width:=pow(maxf(.0,sin(PI*u)),.41)*(.47-.061*layer)
				var angle:=q+.14*u*u
				var h:=(1.34+.13*layer)*l-(.68-.19*layer)*pow(l,3.)+.17*v*v*sin(PI*u)
				var bend:=Vector3(cos(angle),0.,sin(angle))*r+Vector3(-sin(angle),0.,cos(angle))*width*v+Y*h
				vertex(center+bend*s,c,u,(v+1.)*.5,1.,3,Y)
