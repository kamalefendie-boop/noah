extends Node3D
## Лёгкие предметы для бытовых поз. Начало локальной системы — у ног модели.
const Kit = preload("res://scenes/levels/prop_kit.gd")
## Простые тела остались только серой площадке для тестов систем (environment_signs.gd).
const OAK := "60371f"
const RIM := "9a7245"
const IRON := "383031"
var hand_tool: Node3D
var bowl: Node3D
var mode := ""
var height := 0.


func _piece(parent: Node3D, mesh: Mesh, p: Vector3, color: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .86
	if name in [&"Appearance", &"State"] and parent.name not in [&"Smoke", &"Flame"] and DisplayServer.get_name() != "headless":
		var coat := ShaderMaterial.new()
		coat.shader = preload("utensil_ink.gdshader")
		coat.set_shader_parameter("oak", preload("res://assets/mill/oak.png"))
		coat.set_shader_parameter("dye", mat.albedo_color)
		coat.set_shader_parameter("round_body", mesh is CylinderMesh)
		coat.set_shader_parameter("iron",color in [IRON,"655849","463933","b0a18a"])
		coat.set_shader_parameter("liquid",color == "814021")
		part.material_override = coat
	else:
		part.material_override = mat
	part.position = p
	parent.add_child(part)
	return part


func _vessel(parent: Node3D, pos: Vector3, base: float, rim: float, depth: float, color: String) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 16
	shape.rings = 1
	shape.top_radius = rim
	shape.bottom_radius = base
	shape.height = depth
	_piece(parent, shape, pos, color)


func _box(p: Vector3, size: Vector3, color: String) -> void:
	var box := BoxMesh.new()
	box.size = size
	_piece(self, box, p, color)


## Вещь из набора: место, поворот вокруг X и размер.
func _put(parent: Node3D, id: String, at: Vector3 = Vector3.ZERO, tilt: float = 0., grow: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var part := Kit.make(id)
	parent.add_child(part)
	part.position = at
	part.rotation.x = tilt
	part.scale = grow
	return part


func prepare(job: String, scale_factor: float) -> void:
	if mode == job:
		return
	mode = job
	for child: Node in get_children():
		child.queue_free()
	bowl = Node3D.new()
	hand_tool = Node3D.new()
	add_child(bowl)
	add_child(hand_tool)
	match mode:
		"sit":
			_put(self, "stool", Vector3.ZERO, 0., Vector3(1.2, 1.13, 1.2))
			_put(bowl, "book")
		"eat":
			_put(bowl, "bowl", Vector3.DOWN * .045)
			_put(hand_tool, "spoon", Vector3.UP * .15, PI)
		"serve":
			_put(bowl, "bowl", Vector3.DOWN * .045)
		"drink":
			_put(bowl, "mug", Vector3.DOWN * .08).rotation.y = PI
		"cook":
			height = .81 * scale_factor
			bowl.position = Vector3(0, height - .14, .46 * scale_factor)
			_put(bowl, "cook_pot", Vector3.DOWN * .13)
			_put(self, "pot_stand", Vector3(0, 0, bowl.position.z), 0., Vector3(1., height - .21, 1.))
			_put(hand_tool, "stirrer")
		"wash":
			# Стирают у брода: корыто с бельём стоит на земле, тряпку выжимают в руках.
			_put(self, "trough", Vector3(0, 0, .62))
			_put(bowl, "rag", Vector3.ZERO, 0., Vector3(1.1, 1.5, 1.))
		"desk", "prepare", "remedy", "grind", "knead", "scrub":
			height = (.824 if mode=="desk" else .837)*scale_factor
			var h := height
			_put(self, "table", Vector3(0, 0, .45), 0., Vector3(1., h, 1.))
			match mode:
				"knead":
					_put(self, "dough_board", Vector3(0, h, .45))
					_put(bowl, "dough")
					_put(self, "flour", Vector3(-.324, h, .50))
				"grind":
					bowl.position = Vector3(-.066, h + .059, .44)
					_put(bowl, "mortar", Vector3.DOWN * .059)
					_put(hand_tool, "pestle", Vector3.UP * .03, PI)
					_put(self, "wound_herbs", Vector3(.22, h, .50))
				"scrub":
					_put(hand_tool, "rag")
				"remedy":
					_put(bowl, "vial", Vector3.DOWN * .055)
					_put(self, "mortar", Vector3(.105, h, .335), 0., Vector3.ONE * .85)
				"prepare":
					_put(self, "board", Vector3(0, h, .45))
					_put(hand_tool, "cook_knife")
				"desk":
					_put(self, "paper", Vector3(-.085, h, .49))
					_put(self, "inkwell", Vector3(.29, h, .52))
					_put(hand_tool, "quill", Vector3.UP * .02, PI)


func aim(start: Vector3, end: Vector3) -> void:
	hand_tool.transform = Transform3D(Basis(Quaternion(Vector3.UP, (end - start).normalized())), start)
