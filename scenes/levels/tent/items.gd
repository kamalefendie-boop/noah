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


func furnish() -> void:
	for i: int in STRAW.size():
		var p: Vector4 = STRAW[i]
		_picture("straw%d" % (i+1),[p.z,p.z*.47,p.x,p.y,p.w],false,.019)
	for key: String in FLOOR:
		_picture(key,FLOOR[key],false,.026)
	for key: String in STANDING:
		_picture(key,STANDING[key],true,.01)
	_chest()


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
	node.name = key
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


func _chest() -> void:
	var box: Node3D = Node3D.new()
	box.name = "Chest"
	add_child(box)
	box.position = Vector3(-.62,.03,-.53)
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
