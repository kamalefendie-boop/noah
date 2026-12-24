class_name LastSightLean
extends SkeletonModifier3D
## Убийца смотрит на упавшего (LastSight, #598): шея и голова поворачиваются к target. Только показ.

const LIMIT: float = 0.95
const SHARE: Dictionary = {"Neck": 0.4, "Head": 0.6}
var target: Vector3 = Vector3.ZERO


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	for bone: String in SHARE:
		var i: int = sk.find_bone(bone)
		var head: int = sk.find_bone("Head")
		if i < 0 or head < 0:
			continue
		var look: Transform3D = sk.global_transform * sk.get_bone_global_pose(head)
		var ahead: Vector3 = look.basis.z.normalized()
		var want: Vector3 = (target - look.origin).normalized()
		var axis: Vector3 = ahead.cross(want)
		if axis.length() < 0.01:
			continue
		var angle: float = minf(ahead.angle_to(want), LIMIT) * (float(SHARE[bone]) if bone == "Neck" else 1.0)
		var turn: Basis = Basis(sk.global_basis.orthonormalized().inverse() * axis.normalized(), angle * influence)
		var pose: Transform3D = sk.get_bone_global_pose(i)
		pose.basis = turn * pose.basis
		sk.set_bone_global_pose(i, pose)
