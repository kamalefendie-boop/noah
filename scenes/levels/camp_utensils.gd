extends Node3D
## Лёгкие предметы для бытовых поз. Начало локальной системы — у ног модели.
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


func _dish(parent: Node3D, radius: float, depth: float, iron: bool) -> void:
	_vessel(parent, Vector3.ZERO, radius * .68, radius, depth, IRON if iron else OAK)
	_vessel(parent, Vector3.UP * depth * .48, radius, radius * 1.04, .018, "655849" if iron else RIM)
	_vessel(parent, Vector3.UP * (depth * .48 + .011), radius * .86, radius * .86, .006, "814021")


func _slab(parent: Node3D, p: Vector3, dims: Vector3, color: String) -> void:
	var box := BoxMesh.new()
	box.size = dims
	_piece(parent,box,p,color)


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
			for edge: float in [-1.,1.]:
				var half := Node3D.new()
				bowl.add_child(half)
				half.rotation.z = .24*edge
				_slab(half,Vector3(edge*.079,0,0),Vector3(.158,.024,.205),OAK)
				_slab(half,Vector3(edge*.077,.017,0),Vector3(.15,.021,.19),"ceb58b")
				for line: int in 6:
					_slab(half,Vector3(.077*edge,.028,line*.022-.065),Vector3(.105,.002,.004),"6d513d")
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
			height = .81 * scale_factor
			bowl.position = Vector3(0, height - .14, .46 * scale_factor)
			_dish(bowl,.25,.28,true)
			for i: int in 3:
				var p := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.) * .16
				_vessel(self, p + Vector3(0,(height-.24)*.5,bowl.position.z), .028,.022,height-.24,IRON)
			_vessel(hand_tool, Vector3.UP * .26,.015,.021,.75,RIM)
			_vessel(hand_tool, Vector3.UP * .63,.037,.046,.13,OAK)
		"desk", "prepare", "remedy", "grind", "knead", "scrub":
			height = (.824 if mode=="desk" else .837)*scale_factor
			var h := height
			_box(Vector3(0,h-.039,.45), Vector3(.84,.076,.43), OAK)
			for x: float in [-.32,.32]:
				for z: float in [.32,.58]:
					_box(Vector3(x, h*.5, z), Vector3(.055,h,.055), "462619")
			if mode == "knead":
				_box(Vector3(0,h+.009,.45),Vector3(.64,.018,.405),RIM)
				var dough := SphereMesh.new()
				dough.radius = .147
				dough.height = .102
				_piece(bowl,dough,Vector3.ZERO,"d8ad71")
				_vessel(self,Vector3(-.324,h+.077,.50),.06,.078,.154,"976643")
				_vessel(self,Vector3(-.324,h+.151,.50),.068,.068,.011,"e4cba2")
				return
			if mode == "grind":
				bowl.position = Vector3(-.066,h+.059,.44)
				_dish(bowl,.108,.118,true)
				_vessel(bowl,Vector3.UP*.073,.084,.085,.011,"637243")
				_vessel(hand_tool,Vector3.UP*.014,.017,.024,.195,RIM)
				_vessel(hand_tool,Vector3.UP*.10,.024,.033,.039,OAK)
				for i: int in 3:
					_slab(self,Vector3(.18+i*.033,h+.009,.52-i*.022),Vector3(.029,.017,.108),"768352")
				return
			if mode == "scrub":
				_slab(hand_tool,Vector3.ZERO,Vector3(.16,.026,.127),"a89478")
				_slab(hand_tool,Vector3(.043,.013,0),Vector3(.048,.011,.13),"c4b197")
				return
			if mode=="remedy":
				_vessel(bowl,Vector3.ZERO,.05,.05,.11,"486153")
				_vessel(bowl,Vector3.UP*.075,.025,.02,.048,"95886b")
				var mortar := Node3D.new()
				add_child(mortar)
				mortar.position = Vector3(.105,h+.047,.335)
				_dish(mortar,.103,.08,true)
				return
			if mode=="prepare":
				_box(Vector3(0,h+.015,.45),Vector3(.49,.03,.29),RIM)
				_slab(hand_tool,Vector3(0,-.045,.108),Vector3(.014,.092,.19),"9d9480")
				_slab(hand_tool,Vector3.ZERO,Vector3(.033,.035,.15),OAK)
				_box(Vector3(-.105,h+.055,.476),Vector3(.191,.04,.109),"a2562c")
				for i: int in 5:
					_box(Vector3(.023+i*.043,h+.055,.476),Vector3(.032,.04,.109),"a2562c")
				return
			_box(Vector3(-.085,h+.006,.49), Vector3(.41,.01,.28), "d9bc8b")
			_vessel(hand_tool, Vector3.UP * .018,.011,.006,.246,IRON)
			_vessel(hand_tool, Vector3.DOWN * .12,.007,.024,.115,"efe2c7")


func aim(start: Vector3, end: Vector3) -> void:
	hand_tool.transform = Transform3D(Basis(Quaternion(Vector3.UP, (end - start).normalized())), start)
