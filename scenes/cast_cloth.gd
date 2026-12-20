extends SkeletonModifier3D
## Вращения ткани берутся после ретаргетинга и не накапливаются между кадрами.


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var hip: Quaternion = _delta(sk, "Hips")
	if sk.find_bone("Cape") >= 0:
		_apply(sk, "Cape", hip.slerp(_delta(sk, "UpperChest"), 0.7))
	var left: Quaternion = _delta(sk, "LeftUpperLeg")
	var right: Quaternion = _delta(sk, "RightUpperLeg")
	if sk.find_bone("Apron") >= 0:
		_apply(sk, "Apron", hip.slerp(left.slerp(right, 0.5), 0.59))
	if sk.find_bone("Hem.L") < 0:
		return
	var shin_l: Quaternion = _delta(sk, "LeftLowerLeg")
	var shin_r: Quaternion = _delta(sk, "RightLowerLeg")
	for side: String in ["L", "R"]:
		var thigh: Quaternion = left if side == "L" else right
		var shin: Quaternion = shin_l if side == "L" else shin_r
		var bend: float = smoothstep(0.7, 1.9, thigh.angle_to(shin))
		var other: Quaternion = right if side == "L" else left
		var opposite: Quaternion = shin_r if side == "L" else shin_l
		_apply(sk, "Hem." + side, hip.slerp(thigh.slerp(other, 0.15), 0.66 + 0.24 * bend))
		_apply(sk, "Skirt." + side, hip.slerp(shin.slerp(opposite, 0.3), 0.66 + 0.13 * bend))


func _delta(sk: Skeleton3D, key: String) -> Quaternion:
	var bone: int = sk.find_bone(key)
	var rest: Quaternion = sk.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	return (sk.get_bone_global_pose(bone).basis.get_rotation_quaternion() * rest.inverse()).normalized()


func _apply(sk: Skeleton3D, key: String, delta: Quaternion) -> void:
	var bone: int = sk.find_bone(key)
	var parent: Quaternion = sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var rest: Quaternion = sk.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, (parent.inverse() * delta * rest).normalized())

