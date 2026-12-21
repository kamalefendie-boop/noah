extends RefCounted
## Мировые капсулы позы и уже размещённого снаряжения.
const Gear = preload("res://scenes/cast_equipment.gd")
const CAPACITY: int = 32
var gear: Gear
var capsules: PackedVector3Array


func _add(a: Vector3, b: Vector3, radius: float) -> void:
	if capsules.size() >= 3 * CAPACITY:
		return
	var axis: Vector3 = b - a
	capsules.append(a)
	capsules.append(axis)
	capsules.append(Vector3(radius, 1.0 / maxf(axis.length_squared(), 0.000001), 0.0))


func collect(sk: Skeleton3D, pose: Dictionary[String, Transform3D], radius: float) -> void:
	capsules.clear()
	var scale: float = sk.global_basis.x.length()
	_add(pose.Hips.origin, pose.UpperChest.origin, clampf(radius * 0.91, 0.119, 0.185) * scale)
	_add(pose.UpperChest.origin, pose.Head.origin, 0.092 * scale)
	for side: String in ["Left", "Right"]:
		var knee: Vector3 = pose[side + "LowerLeg"].origin
		_add(pose[side + "UpperLeg"].origin, knee, clampf(radius * 0.59, 0.077, 0.103) * scale)
		_add(knee, pose[side + "Foot"].origin, 0.066 * scale)
		_add(pose[side + "Foot"].origin, pose[side + "Toes"].origin, 0.053 * scale)
		var elbow: Vector3 = pose[side + "LowerArm"].origin
		var wrist: Vector3 = pose[side + "Hand"].origin
		_add(pose[side + "UpperArm"].origin, elbow, 0.063 * scale)
		_add(elbow, wrist, 0.051 * scale)
		_add(wrist, pose[side + "MiddleProximal"].origin, 0.047 * scale)
	if is_instance_valid(gear) and gear.is_visible_in_tree():
		_item(gear.main, gear.weapon)
		_item(gear.offhand, "shield")
		_item(gear.quiver, "quiver")
		_item(gear.arrow, "arrow")
		for line: MeshInstance3D in gear.strings:
			if line.is_visible_in_tree():
				_add(line.global_transform * (Vector3.DOWN * 0.5),
						line.global_transform * (Vector3.UP * 0.5), 0.009)
	# У застрявшего ножа свободна только рукоять. Точка раны остаётся на кости.
	for socket: Node in sk.get_children():
		if socket is BoneAttachment3D and socket.bone_idx >= 0:
			for blade: Node in socket.get_children():
				if blade is MeshInstance3D and blade.has_meta("pinned_handle") and blade.is_visible_in_tree():
					var xf: Transform3D = sk.global_transform * sk.get_bone_global_pose(socket.bone_idx) * blade.transform
					_add(xf * Vector3(0, blade.mesh.get_aabb().position.y, 0), xf.origin, 0.021)


func _item(item: Node3D, kind: String) -> void:
	if not is_instance_valid(item) or not item.is_visible_in_tree():
		return
	var mesh: MeshInstance3D = item.find_children("*", "MeshInstance3D", true, false)[0]
	var xf: Transform3D = mesh.global_transform
	var box: AABB = mesh.get_aabb()
	var scale: float = xf.basis.x.length()
	var lo: float = box.position.y
	var hi: float = box.end.y
	if kind in ["sword","falchion"] and gear._drawing_blade:
		hi = minf(hi,gear._blade_extent)
	match kind:
		"arrow":
			_add(xf.origin, xf * Vector3(0, 0, box.end.z), 0.013 * scale)
		"shield":
			for i: int in range(-3, 4):
				var x: float = box.get_center().x + i * box.size.x * 0.14
				var inset: float = 0.06 + 0.013 * i * i
				_add(xf * Vector3(x, lo + inset, 0.073), xf * Vector3(x, hi - inset, 0.073), 0.08 * scale)
		"bow", "shortbow":
			for sign_y: float in [-1.0, 1.0]:
				var end: Vector3 = Vector3(0, sign_y * box.size.y * 0.49, box.position.z)
				var mid: Vector3 = Vector3(0, end.y * 0.55, end.z * 0.28)
				_add(xf.origin, xf * mid, 0.032 * scale)
				_add(xf * mid, xf * end, 0.026 * scale)
		"quiver":
			_add(xf * Vector3(0, lo + 0.06, 0), xf * Vector3(0, hi - 0.13, 0), 0.086 * scale)
		_:
			var radius := .041 if kind == "heavy_axe" else .028
			_add(xf * Vector3(0, lo, 0), xf * Vector3(0, hi, 0), radius * scale)
			if kind in ["axe", "heavy_axe", "falchion", "sword"]:
				var y: float = hi - 0.092 if kind.ends_with("axe") else 0.08
				_add(xf * Vector3(0, y, box.position.z), xf * Vector3(0, y, box.end.z), (0.083 if kind.ends_with("axe") else 0.033) * scale)
