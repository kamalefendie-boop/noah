extends RefCounted
## Метровая развёртка досок и кладки. Один меш на материал и режим среза.
const Cut = preload("res://scenes/levels/mill/building_cutaway.gd")
const SPAN: Dictionary = {"madder":1.6,"flax":1.6,"mat":.68,"olive":1.,"slate":1.,"bark":1.4,"iron":.49,"rubble":1.21,"oak":1.55,"pine":1.55,"shingle":1.5,"boards":1.6}
const ROOM: int = 1 << 16
const DYES: Dictionary = {
	"madder":Vector3(.294,.077,.047), "flax":Vector3(.9,.78,.57),
	"mat":Vector3(.68,.55,.35), "olive":Vector3(.27,.32,.13),
	"slate":Vector3(.17,.23,.28)
}
var owner_node: Cut
var parent: Node3D
var near: bool = true
var layer: int = 1
var river_wheel: bool = false
var paving: bool = false
var horizontal_grain: bool = false
var batches: Dictionary[String,SurfaceTool] = {}
var opaque: StandardMaterial3D = StandardMaterial3D.new()


func _init(building: Cut) -> void:
	owner_node = building
	parent = building
	opaque.cull_mode = BaseMaterial3D.CULL_DISABLED


func flush() -> void:
	for key: String in batches:
		var obj: MeshInstance3D = MeshInstance3D.new()
		obj.name = key + str(parent.get_child_count())
		obj.mesh = batches[key].commit()
		obj.layers = layer
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://shaders/mill/cut.gdshader")
		var tile: String = "rubble" if key == "iron" else key
		var path: String = "res://assets/mill/"+tile+".png"
		if key in DYES:
			path = "res://assets/tent/canvas.png"
			mat.set_shader_parameter("dye",DYES[key])
			mat.set_shader_parameter("weave",key=="mat")
		elif key=="bark":
			path = "res://assets/mill/oak.png"
			mat.set_shader_parameter("dye",Vector3(.61,.55,.45))
		mat.set_shader_parameter("paint",load(path))
		mat.set_shader_parameter("river_wheel",river_wheel)
		mat.set_shader_parameter("iron",key == "iron")
		mat.set_shader_parameter("near_wall",near)
		mat.set_shader_parameter("radius",Cut.RADIUS)
		mat.set_shader_parameter("rim",Cut.RIM)
		owner_node.surfaces.append(mat)
		obj.material_override = mat
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(obj)
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.mesh = obj.mesh
		shadow.name = "FullShadow"
		shadow.material_override = opaque
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		obj.add_child(shadow)
	batches.clear()


func batch(key: String) -> SurfaceTool:
	if not batches.has(key):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	return batches[key]


func panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,key: String,shade: float=1.,offset: Vector2=Vector2.ZERO) -> void:
	var st: SurfaceTool = batch(key)
	var n: Vector3 = (d-a).cross(b-a).normalized()
	var u: float = a.distance_to(b)/float(SPAN[key])
	var v: float = a.distance_to(d)/float(SPAN[key])
	var corners: Array[Vector3] = [a,b,c,d]
	var uv: Array[Vector2] = [Vector2.ZERO,Vector2(u,0),Vector2(u,v),Vector2(0,v)]
	for i: int in [0,1,2,0,2,3]:
		st.set_normal(n)
		st.set_uv2(Vector2(shade,float(paving)))
		var texel: Vector2 = (Vector2(uv[i].y,uv[i].x) if horizontal_grain else uv[i])+offset
		if key=="madder":
			# Исключаем грязный подол палаточной плитки из повторов на крыше.
			texel.y = .03+.69*uv[i].y/maxf(v,.001)
		st.set_uv(texel*Vector2(1.45,.9) if key=="shingle" else texel)
		st.add_vertex(corners[i])


func box(p: Vector3,size: Vector3,key: String="oak",shade: float=1.,axes: Basis=Basis.IDENTITY) -> void:
	var h: Vector3 = size*.5
	var x: Vector3 = axes.x*h.x
	var y: Vector3 = axes.y*h.y
	var z: Vector3 = axes.z*h.z
	var uv: Vector2 = Vector2(p.x*.31+p.z*.23,p.y*.41)
	for signum: float in [-1.,1.]:
		var f: Vector3 = x*signum
		var g: Vector3 = z*signum
		panel(p-f+y+g,p+f+y+g,p+f-y+g,p-f-y+g,key,shade,uv)
		panel(p+f+y+g,p+f+y-g,p+f-y-g,p+f-y+g,key,shade,uv)
		var cap: Vector3 = p+y*signum
		panel(cap-x-g,cap+x-g,cap+x+g,cap-x+g,key,shade*.92,uv)


func beam(a: Vector3,b: Vector3,w: float,key: String="oak",shade: float=1.,depth: float=0.) -> void:
	var basis: Basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	box((a+b)*.5,Vector3(w,a.distance_to(b),depth if depth>0. else w),key,shade,basis)


func round_bar(a: Vector3,b: Vector3,r: float,key: String="oak",shade: float=1.,top: float=-1.,sides: int=12) -> void:
	var axes: Basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	var st: SurfaceTool = batch(key)
	var normal: Vector3 = axes.y
	var rt: float = r if top<0. else top
	var length: float = a.distance_to(b)
	for j: int in sides:
		var x: Vector3 = axes.x.rotated(normal,TAU*j/sides)
		var y: Vector3 = axes.x.rotated(normal,TAU*(j+1)/sides)
		panel(b+x*rt,b+y*rt,a+y*r,a+x*r,key,shade,Vector2(TAU*r*j/sides,length)/float(SPAN[key]))
		for end: int in 2:
			var center: Vector3 = b if end else a
			var rad: float = rt if end else r
			for dir: Vector3 in [Vector3.ZERO,x if end==0 else y,y if end==0 else x]:
				st.set_normal(normal if end else -normal)
				st.set_uv2(Vector2(shade,0.))
				st.set_uv(Vector2(dir.dot(axes.x),dir.dot(axes.z))*rad/float(SPAN[key]))
				st.add_vertex(center+rad*dir)


func picture(cell: int,p: Vector3,width: float,flat: bool=false,angle: float=0.) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/mill/props.png")
	mat.uv1_scale = Vector3(.248,.248,1)
	mat.uv1_offset = Vector3((cell%4)*.25+.001,floorf(cell*.25)*.25+.001,0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = .46
	mat.metallic_specular = 0.
	mat.roughness = 1.
	var shape: QuadMesh = QuadMesh.new()
	shape.size = Vector2.ONE*width
	if flat:
		shape.orientation = PlaneMesh.FACE_Y
	else:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		shape.center_offset = Vector3.UP*width*.45
	var obj: MeshInstance3D = MeshInstance3D.new()
	obj.mesh = shape
	obj.layers = layer
	obj.position = p
	obj.rotation.y = angle
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.name = "Item%d_%d" % [cell,parent.get_child_count()]
	parent.add_child(obj)
