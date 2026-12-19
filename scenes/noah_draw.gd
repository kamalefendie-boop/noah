extends "res://scenes/cast_equipment.gd"
## Нагрудные ножи — часть костюма. Отдельный нож виден лишь после касания.
var elapsed: float = 0.0
var settings: Dictionary = Pose.config["draw"]


func advance_draw(drawn: bool, delta: float) -> void:
	visible = drawn
	var reach: float = settings["reach_s"]
	var close: float = Pose.config["knife_grip_s"]
	elapsed = minf(reach + float(settings["guard_s"]), elapsed + delta) if drawn else 0.0
	grip = smoothstep(reach - close, reach, elapsed)
	main.visible = drawn and elapsed >= reach


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if not visible or sk == null or main == null:
		return
	var reach: float = settings["reach_s"]
	var contact: float = smoothstep(0.0, reach, elapsed)
	var lift: float = smoothstep(reach, reach + float(settings["guard_s"]), elapsed)
	var chest: Transform3D = sk.get_bone_global_pose(sk.find_bone("UpperChest"))
	var wrist: Vector3 = Pose.point(sk, "RightHand")
	var target: Vector3 = chest * _vector("chest_m").lerp(_vector("guard_m"), lift)
	# В приседе при замахе кисть должна обойти поднятое колено.
	var sweep: Vector3 = _vector("sneak_sweep_m" if player.current_animation == "sneak" else "sweep_m")
	target = wrist.lerp(target, contact) + chest.basis * sweep * sin(PI * contact)
	target += chest.basis.z * 0.058 * sin(PI * lift)
	var pole: Vector3 = chest.basis * _vector("elbow").lerp(_vector("guard_elbow"), lift)
	_place_arm(sk, target, pole, contact)
	_orient_palm(sk, chest.basis, contact, lift)
	main.transform = _palm(sk, "Right", grip).scaled_local(Vector3.ONE * item_scale)


func _vector(key: String) -> Vector3:
	var v: Array = settings[key]
	return Vector3(v[0], v[1], v[2])


## Локоть ведёт движение, длины плеча и предплечья не меняются.
func _place_arm(sk: Skeleton3D, target: Vector3, pole: Vector3, contact: float) -> void:
	var shoulder: Vector3 = Pose.point(sk, "RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightLowerArm") - shoulder
	var forearm: Vector3 = Pose.point(sk, "RightHand") - shoulder - arm
	var a: float = arm.length()
	var b: float = forearm.length()
	var reach: Vector3 = target - shoulder
	var length: float = clampf(reach.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	var axis: Vector3 = reach.normalized()
	var along: float = (a * a - b * b + length * length) / (2.0 * length)
	var side: Vector3 = arm.normalized().lerp(pole, contact).slide(axis).normalized()
	var elbow: Vector3 = axis * along + side * sqrt(maxf(0.0, a * a - along * along))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(arm.normalized(), elbow.normalized()))
	var current: Vector3 = Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")
	var direction: Vector3 = (axis * length - elbow).normalized()
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(current.normalized(), direction))


## Ладонь продолжает предплечье. Разворот от груди к противнику делаем предплечьем.
func _orient_palm(sk: Skeleton3D, chest: Basis, contact: float, lift: float) -> void:
	var forearm: Vector3 = (Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")).normalized()
	var frame: Basis = Pose.axes(sk, "Right")
	Pose.turn(sk, sk.find_bone("RightHand"), Quaternion(frame.y, forearm), contact)
	var normal: Vector3 = Pose.axes(sk, "Right").z.slide(forearm).normalized()
	var inside: Vector3 = chest * Vector3.FORWARD.slerp(Vector3.RIGHT, lift)
	var twist: float = normal.signed_angle_to(inside.slide(forearm).normalized(), forearm)
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(forearm, twist * contact))
