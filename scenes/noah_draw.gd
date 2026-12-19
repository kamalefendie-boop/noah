extends "res://scenes/cast_equipment.gd"
## Нож Ноя. Координаты ниже заданы в пространстве скелета.
const Belt = preload("res://scenes/cast_knives.gd")
var belt: Belt
var elapsed: float = 0.0
var settings: Dictionary = Pose.config["draw"]


func advance_draw(drawn: bool, delta: float) -> void:
	visible = drawn
	var reach: float = settings["reach_s"]
	var close: float = Pose.config["knife_grip_s"]
	var duration: float = reach + close + float(settings["pull_s"]) + float(settings["guard_s"])
	elapsed = minf(duration, elapsed + delta) if drawn else 0.0
	grip = smoothstep(reach, reach + close, elapsed)


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or main == null:
		return
	if belt.scabbard.visible and player.current_animation == "walk":
		_clear_sheath(sk)
	if not visible:
		return
	var reach: float = settings["reach_s"]
	var start: float = reach + float(Pose.config["knife_grip_s"])
	var clear: float = start + float(settings["pull_s"])
	var contact: float = smoothstep(0.0, reach, elapsed)
	var pull: float = smoothstep(start, clear, elapsed)
	var lift: float = smoothstep(clear, clear + float(settings["guard_s"]), elapsed)
	var dock: Transform3D = belt.scabbard.transform
	var knife: Transform3D = dock
	knife.origin -= dock.basis.y * float(settings["pull_m"]) * pull
	# Поворачивать клинок можно только после выхода острия из ножен.
	var hips: Vector3 = Pose.point(sk, "Hips")
	var axis: Vector3 = _vector("guard_axis").normalized()
	var along: Vector3 = Vector3.RIGHT.cross(axis).normalized()
	var guard: Basis = Basis(axis.cross(along), axis, along)
	knife.basis = dock.basis.slerp(guard, lift)
	knife.origin = knife.origin.lerp(hips + _vector("guard_m"), lift)
	main.transform = knife

	var joint: int = sk.find_bone("RightHand")
	var hand: Transform3D = sk.get_bone_global_pose(joint)
	var palm: Transform3D = _palm(sk, "Right", grip)
	var relative: Transform3D = sk.get_bone_global_pose(joint).affine_inverse() * palm
	var target: Transform3D = knife * relative.affine_inverse()
	target.origin -= dock.basis.x * float(settings["approach_m"]) * sin(PI * contact)
	# На замахе при ходьбе кисть может находиться за бедром. Обойти торец
	# рукояти снаружи до того, как пальцы окажутся на уровне ножен.
	var start_hand: Vector3 = hand.origin.lerp(dock * _vector("entry_m"), smoothstep(0.0, 0.46, contact))
	target.origin = start_hand.lerp(target.origin, smoothstep(0.0, 0.86, contact))
	target.origin += _vector("sweep_m") * sin(PI * smoothstep(0.0, 0.8, contact))
	target.basis = hand.basis.slerp(target.basis, smoothstep(0.0, 0.85, contact))
	_place_arm(sk, target, contact, lift)


func _vector(key: String) -> Vector3:
	var v: Array = settings[key]
	return Vector3(v[0], v[1], v[2])


## При шаге предплечье проходит снаружи, мимо навершия ножа на поясе.
func _clear_sheath(sk: Skeleton3D) -> void:
	var upper: int = sk.find_bone("RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightHand") - sk.get_bone_global_pose(upper).origin
	var outside: Vector3 = -belt.scabbard.basis.y.slide(Vector3.UP).normalized()
	var distance: float = (Pose.point(sk, "RightHand") - belt.scabbard.position).dot(outside)
	var offset: float = clampf(float(settings["clearance_m"]) - distance, 0.0, 0.15)
	if offset > 0.0:
		Pose.turn(sk, upper, Quaternion(arm.normalized(), (arm + outside * offset).normalized()))


## Решение для двух звеньев без растяжения плеча и предплечья.
func _place_arm(sk: Skeleton3D, target: Transform3D, contact: float, lift: float) -> void:
	var shoulder: Vector3 = Pose.point(sk, "RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightLowerArm") - shoulder
	var forearm: Vector3 = Pose.point(sk, "RightHand") - shoulder - arm
	var a: float = arm.length()
	var b: float = forearm.length()
	var reach: Vector3 = target.origin - shoulder
	var length: float = clampf(reach.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	var axis: Vector3 = reach.normalized()
	var along: float = (a * a - b * b + length * length) / (2.0 * length)
	var wrist: Basis = sk.get_bone_global_pose(sk.find_bone("RightHand")).basis
	var along_palm: Vector3 = target.basis * wrist.inverse() * Pose.axes(sk, "Right").y
	var outside: Vector3 = _vector("elbow")
	var direction: Vector3 = (-along_palm).lerp(outside, 0.16 + 0.54 * lift)
	var pole: Vector3 = arm.normalized().lerp(direction, contact).slide(axis).normalized()
	var elbow: Vector3 = axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(arm.normalized(), elbow.normalized()))
	var current: Vector3 = Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(current.normalized(), (axis * length - elbow).normalized()))
	var hand: int = sk.find_bone("RightHand")
	var parent: Basis = sk.get_bone_global_pose(sk.get_bone_parent(hand)).basis
	sk.set_bone_pose_rotation(hand, (parent.inverse() * target.basis).get_rotation_quaternion())
