extends Node3D
## Размеры в метрах. У стоячих предметов последняя пара — габарит
## проекции при наклоне камеры 50°, у лежачих — след на земле.
const FLOOR: Dictionary = {
	"bed1": [.66,1.79,-1.23,-1.18,89.],
	"bed2": [.65,1.80,.72,-1.17,-92.],
	"bed3": [.65,1.77,-1.24,1.17,87.],
	"bed4": [.65,1.78,.74,1.19,-89.],
	"bed5": [.63,1.60,-1.74,-.01,2.],
	"cloak": [.70,.64,-.97,.41,18.],
	"boots": [.34,.28,.96,.58,11.],
	"bowl": [.23,.23,.70,-.60,0.],
	"cup": [.145,.12,.98,-.55,18.]
}
const STANDING: Dictionary = {
	"sack": [.51,.57,1.87,.94],
	"bag": [.38,.38,1.83,-1.38],
	"shield": [.66,.51,-1.32,-.54],
	"spear": [.47,1.28,-2.16,.22]
}
const STRAW: Array[Vector4] = [
	Vector4(-1.,-.92,1.62,4.),Vector4(.75,-.98,1.55,-4.),
	Vector4(-1.12,.97,1.65,-7.),Vector4(.96,1.,1.93,6.),
	Vector4(-1.51,-.08,1.49,88.),Vector4(.19,-.12,1.37,28.)
]


func furnish(tent_id: String = "", beds: int = 5, extent: Vector2 = Vector2(2.25,1.7), door: float = 1.) -> void:
	if not tent_id.is_empty():
		_arrange(tent_id,beds,extent,door)
		return
	for i: int in STRAW.size():
		var p: Vector4 = STRAW[i]
		_picture("straw%d" % (i+1),[p.z,p.z*.47,p.x,p.y,p.w],false,.019)
	for key: String in FLOOR:
		_picture(key,FLOOR[key],false,.026)
	for key: String in STANDING:
		_picture(key,STANDING[key],true,.01)
	_chest_at(Vector3(-.62,.03,-.53))


func _arrange(key: String, beds: int, extent: Vector2, door: float) -> void:
	var seed_id: int = key.hash()
	var mirror: float = -1. if seed_id%2 else 1.
	var sx: float = door*extent.x/2.25
	var sz: float = mirror*extent.y/1.7
	var kit: Array[String] = ["boots","bowl","cup","bag","sack"]
	var with_chest: bool = seed_id%3 != 0
	if beds == 1:
		_bed(2,-.91*door,-1.23,91.*door)
		kit.append_array(["cloak","shield","spear"])
		with_chest = true
	elif beds == 3:
		# Три параллельные лежанки и свободный проход вдоль входа.
		for i: int in 3:
			_bed((seed_id+i)%5,door*extent.x*(i-1)*.59,-extent.y+.99,2.*i-2.)
		for i: int in 3:
			_picture("bowl",[.23,.23,door*extent.x*(i-1)*.59,2.06-extent.y,0.],false,.026)
		_picture("cup",[.145,.12,-door*.26,extent.y-.29,7.],false,.026)
		_picture("bag",[.38,.38,door*(extent.x-.34),extent.y-.34],true,.01)
		_chest_at(Vector3(-door*(extent.x-.44),.03,extent.y-.36))
		_straw(sx,sz,3)
		return
	else:
		for i: int in beds:
			var slot: Array = FLOOR["bed%d" % (i+1)]
			var angle: float = float(slot[4])*door*mirror + float(seed_id%7)-3.
			_bed(4 if i==4 else (i+seed_id)%4,slot[2]*sx,slot[3]*sz,angle)
		if seed_id%2==0:
			kit.append_array(["cloak","shield"])
		else:
			kit.append("spear")
			kit.erase("cup")
		if seed_id%3==1:
			kit.erase("sack")
		elif seed_id%3==2:
			kit.erase("boots")
	_straw(sx,sz,6)
	for item: String in kit:
		var upright: bool = STANDING.has(item)
		var data: Array = (STANDING[item] if upright else FLOOR[item]).duplicate()
		if beds==1 and item=="spear":
			data[2] = -2.04
		if beds==1 and item=="shield":
			data[2] = -1.68
			data[3] = .42
		data[2] *= sx
		data[3] *= sz
		if not upright:
			data[4] += float(seed_id%29)-14.
		_picture(item,data,upright,.01 if upright else .026)
	if beds==1:
		_chest_at(Vector3(door*1.05,.03,-1.23))
	elif with_chest:
		_chest_at(Vector3(-.62*sx,.03,-.53*sz))


func _bed(index: int, x: float, z: float, angle: float) -> void:
	var key: String = "bed%d" % (index+1)
	var size: Array = FLOOR[key]
	_picture(key,[size[0],size[1],x,z,angle],false,.026)


func _straw(sx: float, sz: float, count: int) -> void:
	for i: int in count:
		var p: Vector4 = STRAW[i]
		var span: float = p.z*minf(1.,absf(sx))
		_picture("straw%d" % (i+1),[span,span*.47,p.x*sx,p.y*sz,p.w],false,.019)


func _picture(key: String, data: Array, standing: bool, height: float) -> void:
	var shape: QuadMesh = QuadMesh.new()
	shape.size = Vector2(data[0],data[1])
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/tent/"+key+".png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = .34
	mat.roughness = 1.
	mat.metallic_specular = 0.
	var node: MeshInstance3D = MeshInstance3D.new()
	add_child(node)
	node.name = key if not has_node(key) else key + str(get_child_count())
	node.mesh = shape
	node.material_override = mat
	node.position = Vector3(data[2],height,data[3])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if standing:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		shape.center_offset = Vector3(shape.size.x*.41 if key=="spear" else 0.,shape.size.y*.48,0.)
		node.extra_cull_margin = 2.
	else:
		shape.orientation = PlaneMesh.FACE_Y
		node.rotation.y = deg_to_rad(data[4])


func _chest_at(at: Vector3) -> void:
	var box: Node3D = Node3D.new()
	box.name = "Chest"
	add_child(box)
	box.position = at
	box.rotation.y = -.13
	var board: StandardMaterial3D = StandardMaterial3D.new()
	board.albedo_texture = preload("res://assets/tent/wood.png")
	board.uv1_scale = Vector3(.73,.41,1.)
	board.roughness = 1.
	var iron: StandardMaterial3D = StandardMaterial3D.new()
	iron.albedo_color = Color("382a20")
	iron.roughness = .78
	_block(box,Vector3(0,.15,0),Vector3(.62,.30,.39),board)
	_block(box,Vector3(0,.31,0),Vector3(.63,.026,.40),iron)
	_block(box,Vector3(0,.356,0),Vector3(.65,.073,.42),board)
	for x: float in [-.22,.22]:
		_block(box,Vector3(x,.20,0),Vector3(.043,.40,.425),iron)
	_block(box,Vector3(0,.29,.218),Vector3(.081,.122,.025),iron)


func _block(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	var block: MeshInstance3D = MeshInstance3D.new()
	parent.add_child(block)
	block.mesh = shape
	block.material_override = mat
	block.position = at
