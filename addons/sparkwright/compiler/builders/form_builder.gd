@tool
extends RefCounted

const SHAPES := {
	"storm_floor": preload("res://addons/sparkwright/forms/storm/floor.gdshader"),
	"shield": preload("res://addons/sparkwright/forms/shield.gdshader"),
	"petals": preload("res://addons/sparkwright/forms/petals.gdshader"),
	"pollen": preload("res://addons/sparkwright/forms/pollen.gdshader"),
}

static func build(layer: Dictionary, ctx: SwBuildContext) -> Node:
	var node := MeshInstance3D.new()
	node.name = layer.id
	SwBuilderUtil.apply_transform(node, layer)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var mat := ShaderMaterial.new()
	mat.shader = SHAPES[layer.shape]
	if layer.shape == "storm_floor":
		patch(surface,0,1,1,Vector2.ZERO)
	elif layer.shape == "shield":
		build_shield(surface)
	elif layer.shape == "petals":
		var rings := int(layer.get("rings",6))
		var segments := int(layer.get("segments",22))
		for ring in rings:
			var count := 11 - ring
			for j in count:
				var data := Vector2(float(ring)/maxi(1,rings-1), TAU*j/count + ring*2.4)
				base = patch(surface,base,segments,segments+8,data)
		mat.set_shader_parameter("curl",layer.get("curl",0.48))
		mat.set_shader_parameter("taper",layer.get("taper",0.56))
	else:
		var count := int(layer.get("count",360))
		for i in count:
			base = patch(surface,base,1,1,Vector2(i,float(i)/count))
	var onset := Vector4.ZERO
	var span := Vector4.ZERO
	for i in 4:
		var key: String = ["grow","open","pulse","release"][i]
		var phase: Vector2 = ctx.phases[layer.motion[key]]
		onset[i] = phase.x
		span[i] = phase.y
	mat.set_shader_parameter("onset",onset)
	mat.set_shader_parameter("span",span)
	mat.set_shader_parameter("strength",float(layer.get("strength",1.0)))
	mat.set_shader_parameter("gravity",float(layer.get("gravity",5.2)))
	node.mesh = surface.commit()
	node.custom_aabb = AABB(Vector3(-8,-24,-8),Vector3(16,36,16))
	node.material_override = mat
	if layer.shape == "shield":
		for key in ["hit_x","hit_y"]:
			var value = layer.get(key,0.0)
			node.set_instance_shader_parameter(key,SwValues.number(value,ctx.params,0.0))
			if SwValues.is_param(value):
				ctx.bind(SwValues.param_name(value),node,"instance_uniform",key)
	return node


static func timeline(_layer: Dictionary, node: Node, ctx: SwBuildContext) -> void:
	ctx.track(node,"instance_shader_parameters/sw_clock",[[0.0,0.0],[ctx.duration,ctx.duration]])

static func patch(st: SurfaceTool, start: int, w: int, h: int, data: Vector2) -> int:
	for y in h+1:
		for x in w+1:
			var uv := Vector2(float(x)/w,float(y)/h)
			st.set_uv(uv)
			st.set_uv2(data)
			st.add_vertex(Vector3(uv.x,uv.y,0))
			if x<w and y<h:
				var a := start+y*(w+1)+x
				for k in [a,a+1,a+w+1,a+1,a+w+2,a+w+1]:
					st.add_index(k)
	return start+(w+1)*(h+1)

## One fan per plate. UV is plate-local, UV2 is its stable center.
static func build_shield(st: SurfaceTool) -> void:
	var base := 0
	for q in range(-5,6):
		for r in range(-5,6):
			if absi(q+r)>5:
				continue
			var center := Vector2(1.5*q,sqrt(3.0)*(r+q*0.5))/9.4
			for j in 7:
				var corner := Vector2.ZERO if j == 0 else Vector2.from_angle((j-1)*TAU/6.0)
				st.set_uv(corner)
				st.set_uv2(center)
				st.add_vertex(Vector3(corner.x,corner.y,0.0))
			for j in 6:
				st.add_index(base)
				st.add_index(base+1+j)
				st.add_index(base+1+(j+1)%6)
			base += 7
	# Reserved UV2 range for the contact sparks.
	for i in 144:
		base = patch(st,base,1,1,Vector2(i,10.0))
