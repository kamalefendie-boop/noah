extends SkeletonModifier3D
## Видимые ножны на поясе. Число ножей приходит из инвентаря, здесь оно не меняется.

const SHEATH: String = "res://assets/weapons/sheathed_knife.glb"
var slots: Array[Node3D] = []
var scabbard: Node3D
var stowed: Node3D


func setup_draw() -> void:
	scabbard = (load("res://assets/weapons/scabbard.glb") as PackedScene).instantiate() as Node3D
	stowed = (load("res://assets/weapons/thrower.glb") as PackedScene).instantiate() as Node3D
	add_child(scabbard)
	scabbard.add_child(stowed)
	# Два запасных ножа и один рабочий в отдельных полых ножнах.
	display(2)
	slots.append(stowed)


func inventory(count: int, drawn: bool) -> void:
	display(clampi(count - 1, 0, 2))
	scabbard.visible = count > 0
	stowed.visible = count > 0 and not drawn


func display(count: int) -> void:
	var visible_count: int = clampi(count, 0, 3)
	while slots.size() < visible_count:
		var sheath: Node3D = (load(SHEATH) as PackedScene).instantiate() as Node3D
		add_child(sheath)
		slots.append(sheath)
	for i: int in slots.size():
		slots[i].visible = i < visible_count


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var hip: int = sk.find_bone("Hips")
	var pose: Transform3D = sk.get_bone_global_pose(hip)
	var hip_rotation: Basis = pose.basis * sk.get_bone_global_rest(hip).basis.inverse()
	if scabbard != null:
		var settings: Dictionary = preload("res://scenes/cast_pose.gd").config["draw"]
		var offset: Array = settings["dock_m"]
		var tilt: float = deg_to_rad(settings["tilt_deg"])
		var blade: Vector3 = Vector3(cos(tilt), -sin(tilt), 0.0)
		var dock: Basis = Basis(Vector3.FORWARD, blade, Vector3.FORWARD.cross(blade))
		scabbard.transform = Transform3D(hip_rotation * dock, pose.origin + hip_rotation * Vector3(offset[0], offset[1], offset[2]))
	for i: int in slots.size():
		if slots[i] == stowed:
			continue
		var a: float = 0.67 + 0.32 * i
		var point: Vector3 = Vector3(sin(a) * 0.178, 0.097, cos(a) * 0.148)
		var orientation: Basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI - 0.25) * Basis(Vector3.UP, PI * 0.5)
		slots[i].transform = Transform3D(hip_rotation * orientation, pose.origin + hip_rotation * point)

