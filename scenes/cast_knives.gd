extends SkeletonModifier3D
## Видимые ножны на поясе. Число ножей приходит из инвентаря, здесь оно не меняется.

const SHEATH: String = "res://assets/weapons/sheathed_knife.glb"
var slots: Array[Node3D] = []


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
	if sk == null or slots.is_empty():
		return
	var hip: int = sk.find_bone("Hips")
	var pose: Transform3D = sk.get_bone_global_pose(hip)
	var hip_rotation: Basis = pose.basis * sk.get_bone_global_rest(hip).basis.inverse()
	for i: int in slots.size():
		var a: float = 0.67 + 0.32 * i
		var point: Vector3 = Vector3(sin(a) * 0.178, 0.097, cos(a) * 0.148)
		var orientation: Basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI - 0.25) * Basis(Vector3.UP, PI * 0.5)
		slots[i].transform = Transform3D(hip_rotation * orientation, pose.origin + hip_rotation * point)

