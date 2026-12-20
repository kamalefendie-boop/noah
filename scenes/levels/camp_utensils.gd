extends Node3D
## Лёгкие предметы для бытовых поз. Начало локальной системы — у ног модели.
const OAK := "60371f"
const RIM := "9a7245"
const IRON := "383031"
var hand_tool: Node3D
var bowl: Node3D
var mode := ""


func _piece(parent: Node3D, mesh: Mesh, p: Vector3, color: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .86
	part.material_override = mat
	part.position = p
	parent.add_child(part)
	return part


func _vessel(parent: Node3D, pos: Vector3, base: float, rim: float, height: float, color: String) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 16
	shape.rings = 1
	shape.top_radius = rim
	shape.bottom_radius = base
	shape.height = height
	_piece(parent, shape, pos, color)


func _box(p: Vector3, size: Vector3, color: String) -> void:
	var box := BoxMesh.new()
	box.size = size
	_piece(self, box, p, color)


func _dish(parent: Node3D, radius: float, height: float, iron: bool) -> void:
	_vessel(parent, Vector3.ZERO, radius * .68, radius, height, IRON if iron else OAK)
	_vessel(parent, Vector3.UP * height * .48, radius, radius * 1.04, .018, "655849" if iron else RIM)
	_vessel(parent, Vector3.UP * (height * .48 + .011), radius * .86, radius * .86, .006, "814021")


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
			_vessel(self, Vector3.UP * .24, .21, .19, .48, OAK)
			_vessel(self, Vector3.UP * .49, .24, .24, .06, RIM)
		"eat", "serve", "drink":
			if mode == "drink":
				_vessel(bowl, Vector3.ZERO, .056, .073, .16, OAK)
				_vessel(bowl, Vector3.UP * .08, .073, .073, .013, RIM)
			else:
				_dish(bowl,.137,.09,false)
				if mode == "eat":
					_vessel(hand_tool, Vector3.UP * .054, .009, .008, .19, RIM)
					_vessel(hand_tool, Vector3.UP * .15, .026, .032, .025, OAK)
		"cook":
			var height := .77 * scale_factor
			bowl.position = Vector3(0, height - .14, .49 * scale_factor)
			_dish(bowl,.25,.28,true)
			for i: int in 3:
				var p := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.) * .16
				_vessel(self, p + Vector3(0,(height-.24)*.5,bowl.position.z), .028,.022,height-.24,IRON)
			_vessel(hand_tool, Vector3.UP * .15,.015,.021,.54,RIM)
			_vessel(hand_tool, Vector3.UP * .39,.037,.046,.13,OAK)
		"desk":
			var h := .87 * scale_factor
			_box(Vector3(0,h-.039,.45), Vector3(.84,.076,.43), OAK)
			for x: float in [-.32,.32]:
				for z: float in [.32,.58]:
					_box(Vector3(x, h*.5, z), Vector3(.055,h,.055), "462619")
			_box(Vector3(0,h+.006,.43), Vector3(.41,.01,.28), "d9bc8b")
			_vessel(hand_tool, Vector3.UP * .018,.011,.006,.246,IRON)
			_vessel(hand_tool, Vector3.DOWN * .12,.007,.024,.115,"efe2c7")


func aim(start: Vector3, end: Vector3) -> void:
	hand_tool.transform = Transform3D(Basis(Quaternion(Vector3.UP, (end - start).normalized())), start)
