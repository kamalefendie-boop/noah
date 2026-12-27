extends SkeletonModifier3D
## Движение поверх скиннинга. Связи ткани не меняют позу бойца и состояние мира.
const Net = preload("res://scenes/fabric_net.gd")
const Space = preload("res://scenes/fall_space.gd")
const Contact = preload("res://scenes/fall_contact.gd")
const Contacts = preload("res://scenes/fabric_contacts.gd")
var contacts: Contacts = Contacts.new()
var net: Net
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _base: Material
var _rag: Space.Ragdoll
var _cell: Vector2i = Vector2i(-999, -999)
var _room: Rect2
var _grid: AStarGrid2D
var _sleeping: bool = true
var _dead: bool = false
var _bones: Dictionary[String, int] = {}
var _inverse: Dictionary[String, Transform3D] = {}


static func install(sk: Skeleton3D, key: String) -> void:
	if not Net.Pattern.CUT.has(key):
		return
	for mesh: MeshInstance3D in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.get_node_or_null(mesh.skeleton) != sk:
			continue
		var driver := new()
		driver.name = "Fabric"
		driver._mesh = mesh
		driver.net = Net.new(Net.Pattern.new(key))
		driver._rag = sk.get_node("FallRagdoll")
		driver.contacts.gear = sk.get_node_or_null("Equipment")
		driver.net.pattern.fit(mesh)
		for bone: String in ["Hips", "UpperChest", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
				"RightLowerLeg", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftMiddleProximal",
				"RightUpperArm", "RightLowerArm", "RightHand", "RightMiddleProximal", "LeftToes", "RightToes",
				"LeftFoot", "RightFoot", "Cape", "Apron", "Hem.L", "Hem.R", "Skirt.L", "Skirt.R"]:
			var id: int = sk.find_bone(bone)
			if id >= 0:
				driver._bones[bone] = id
				driver._inverse[bone] = sk.get_bone_global_rest(id).affine_inverse()
		sk.add_child(driver)
		return


func _exit_tree() -> void:
	if is_instance_valid(_mesh) and _material != null and _mesh.get_surface_override_material(0) == _material:
		_mesh.set_surface_override_material(0, _base)


## Контур гравюры должен двигаться вместе с тканью основного прохода.
func _set_cloth(param: StringName, value: Variant) -> void:
	_material.set_shader_parameter(param, value)
	if _mesh.has_meta(&"etched") and _material.next_pass is ShaderMaterial:
		(_material.next_pass as ShaderMaterial).set_shader_parameter(param, value)


func _bind() -> bool:
	var mat: Material = _mesh.get_active_material(0)
	if _material != null and mat == _material:
		return true
	if mat is StandardMaterial3D:
		_base = _mesh.get_surface_override_material(0)
		_material = Contact.material(mat)
		_mesh.set_surface_override_material(0, _material)
	elif mat is ShaderMaterial and (mat.shader == Contact.SURFACE or _mesh.has_meta(&"etched")):
		_material = mat
	else:
		# У воспоминаний собственные материалы и прозрачность.
		return false
	if net.pattern.model == "noah" and _mesh.has_meta(&"etched"):
		var hair: Variant = _material.get_shader_parameter("zones")
		if hair is Texture2D:
			_set_cloth("weather_hair", hair)
			_set_cloth("weather_locks", true)
	_set_cloth("fabric_uv", net.pattern.lookup(_mesh))
	_set_cloth("fabric_size", Vector2i(net.pattern.columns, net.pattern.rows))
	_set_cloth("closed_hem", net.pattern.loop)
	_sleeping = true
	return true


func _process_modification_with_delta(delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(_mesh) or not _mesh.is_visible_in_tree():
		_sleeping = true
		return
	var sk: Skeleton3D = get_skeleton()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pos: Vector3 = sk.global_position
	if cam != null and not cam.is_position_in_frustum(pos + Vector3.UP * 0.8):
		_sleeping = true
		return
	if not _bind():
		return
	var outdoor: Vector4 = get_viewport().get_meta(&"outdoor_air", Vector4.ZERO)
	_mesh.set_instance_shader_parameter(&"weather_drape", outdoor)
	var dead: bool = _rag.active
	var cell: Vector2i = Vector2i(floori(pos.x), floori(pos.z))
	if cell != _cell or dead != _dead or _grid != Grid.astar or _sleeping:
		_cell = cell
		_grid = Grid.astar
		_dead = dead
		_room = Rect2(-10000, -10000, 20000, 20000)
		if dead:
			_room = _rag.bounds
			_room.position += Vector2(pos.x, pos.z)
		elif Grid.is_walkable(cell):
			_room = Space._room(cell, Vector2.ZERO)
		_room = _room.grow(-0.009)
		_set_cloth("edges", Vector4(_room.position.x, _room.position.y, _room.end.x, _room.end.y))
		_set_cloth("fallen", dead)
		net.preserve_pose = not dead
		if net._quiet >= 12:
			net._quiet = 0
	var pose: Dictionary[String, Transform3D] = {}
	for key: String in _bones:
		pose[key] = sk.global_transform * sk.get_bone_global_pose(_bones[key])
	var target: PackedVector3Array = _guides(pose)
	contacts.collect(sk, pose, net.pattern.cut[3] if net.pattern.loop else 0.155)
	var wake: bool = _sleeping
	if wake:
		net.reset(target)
		_sleeping = false
	if net.advance(delta, target, contacts.capsules, _room) or wake:
		_set_cloth("fabric_delta", net._delta)
		var packed: PackedVector3Array = contacts.capsules.duplicate()
		_set_cloth("contact_count", packed.size() / 3)
		packed.resize(Contacts.CAPACITY * 3)
		_set_cloth("contacts", packed)


func _guides(pose: Dictionary[String, Transform3D]) -> PackedVector3Array:
	var pattern: Net.Pattern = net.pattern
	var result: PackedVector3Array
	result.resize(pattern.rest.size())
	var hip: Transform3D = pose.Hips * _inverse.Hips
	var left: Transform3D = pose.LeftUpperLeg * _inverse.LeftUpperLeg
	var right: Transform3D = pose.RightUpperLeg * _inverse.RightUpperLeg
	if not pattern.loop:
		var key: String = "Cape" if pattern.model == "goblin_chief" else "Apron"
		var panel: Transform3D = pose[key] * _inverse[key]
		return panel * pattern.rest
	if pattern.skirt:
		left = pose["Hem.L"] * _inverse["Hem.L"]
		right = pose["Hem.R"] * _inverse["Hem.R"]
	for i: int in result.size():
		var p: Vector3 = pattern.rest[i]
		var v: float = float(i / pattern.columns) / (pattern.rows - 1)
		var lower: Vector3 = (right * p).lerp(left * p, smoothstep(-0.09, 0.09, p.x))
		if pattern.skirt:
			var seam: String = "Skirt.L" if p.x > 0 else "Skirt.R"
			lower = lower.lerp(pose[seam] * (_inverse[seam] * p), smoothstep(0.42, 0.92, v))
		result[i] = (hip * p).lerp(lower, smoothstep(0.0, 0.83, v))
	return result
