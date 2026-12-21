extends RefCounted
## Локальные оси GeneralSkeleton. Центр хвата всё время остаётся в кулаке.
const Pose = preload("res://scenes/cast_pose.gd")
const SCALE := Vector3(0.82, 0.82, 1.0)

static func open_side(player: AnimationPlayer) -> float:
	if player == null or not player.is_playing():
		return 0.0
	if not player.current_animation.ends_with("melee_attack_horizontal"):
		return 0.0
	var t := player.current_animation_position / player.current_animation_length
	return smoothstep(0.05, 0.32, t) * (1.0 - smoothstep(0.76, 1.0, t))

## Двухзвенный захват с локтем вниз и наружу, без растяжения плеча и предплечья.
static func brace(sk: Skeleton3D, spread: float) -> void:
	var chest := Pose.point(sk, "Chest")
	var shoulder := Pose.point(sk, "LeftUpperArm")
	var arm := Pose.point(sk, "LeftLowerArm") - shoulder
	var hand := Pose.point(sk, "LeftHand") - shoulder
	var wrist := chest + Vector3(.205, .02, .345).lerp(Vector3(.52, -.115, -.13), spread)
	# В защите щит остаётся перед плечом, в замахе отходит вбок.
	wrist.z = maxf(wrist.z, shoulder.z + lerpf(0.20, -0.24, spread))
	var reach := wrist - shoulder
	var a := arm.length()
	var b := hand.distance_to(arm)
	var length := clampf(reach.length(), absf(a - b) + .008, a + b - .035)
	var axis := reach.normalized()
	var along := (a*a - b*b + length*length) / (2.0 * length)
	var pole := Vector3(1.0, -0.74, -0.18 - spread * 1.65).slide(axis).normalized()
	var elbow := axis * along + pole * sqrt(maxf(0., a*a - along*along))
	# Обе кости вращаем из устойчивой позы, а не из движения свободной
	# руки, где локоть при попадании разворачивается почти на пол-оборота.
	_point_arm(sk, "LeftUpperArm", "LeftLowerArm", elbow.normalized(), Vector3(1, -1, 0))
	_point_arm(sk, "LeftLowerArm", "LeftHand", (axis * length - elbow).normalized(), Vector3(-1, 0, 1))


static func _point_arm(sk: Skeleton3D, bone: String, end: String, direction: Vector3, neutral: Vector3) -> void:
	var id: int = sk.find_bone(bone)
	var rest: Basis = sk.get_bone_global_rest(id).basis.orthonormalized()
	var axis: Vector3 = rest * sk.get_bone_rest(sk.find_bone(end)).origin.normalized()
	var mid: Vector3 = neutral.normalized()
	var goal: Basis = Basis(Quaternion(mid, direction) * Quaternion(axis, mid)) * rest
	var parent: Basis = sk.get_bone_global_pose(sk.get_bone_parent(id)).basis
	sk.set_bone_pose_rotation(id, (parent.inverse() * goal).get_rotation_quaternion())

## Клип широкого замаха записан без щита. На выходе из удара оставляем
## руку перед щитом и возвращаем клинок вверх поворотом предплечья.
static func sword_clearance(sk: Skeleton3D, player: AnimationPlayer) -> void:
	var turn := -0.65
	var twist := 0.0
	if player != null and player.is_playing() and player.current_animation.ends_with("melee_attack_horizontal"):
		var t := player.current_animation_position / player.current_animation_length
		var arc := smoothstep(.40, .484, t) * (1.0 - smoothstep(.57, .74, t))
		turn = -1.32 * arc - .65 * (1.0 - smoothstep(.02, .19, t) + smoothstep(.64, .74, t))
		twist = 1.84 * smoothstep(.425, .556, t) * (1.0 - smoothstep(.64, .785, t))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(Vector3.UP, turn))
	if twist > 0.0:
		var axis := Pose.point(sk, "RightLowerArm").direction_to(Pose.point(sk, "RightHand"))
		Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(axis, twist))


static func face(spread: float) -> Basis:
	return Basis(Vector3.UP, .14 + spread * 1.37) * Basis(Vector3.RIGHT, -.13) * Basis(Vector3.BACK, -.09)
