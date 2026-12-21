extends SkeletonModifier3D
## Поправки после переноса движений. Все оси берём у текущего скелета.
const DIGITS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const SETTINGS: String = "res://assets/characters/hand_pose.json"
static var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
var locomotion: AnimationPlayer
var punch_at: Vector3 = Vector3.INF


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if locomotion != null:
		if locomotion.current_animation.begins_with("fight/"):
			steady_head(sk, true)
		if locomotion.current_animation.ends_with("standing_melee_punch"):
			var clip := locomotion.get_animation(locomotion.current_animation)
			var hand := "Right" if str(clip.get_meta(&"source","")).ends_with("_right") else "Left"
			var at := clip.get_marker_time(&"contact") if clip.has_marker(&"contact") else clip.length*.266
			var w := 1.-smoothstep(.025,.25,absf(locomotion.current_animation_position-at)/clip.length)
			if punch_at.is_finite() and w > 0.0:
				# При большой разнице в росте подводим плечо наклоном корпуса.
				var target: Vector3 = sk.to_local(punch_at)
				var high: float = point(sk, hand+"UpperArm").y - target.y
				var lean: float = smoothstep(0.13, 0.39, high)
				turn(sk, sk.find_bone("Spine"), Quaternion(Vector3.RIGHT, 0.32 * lean), w)
				var shoulder: Vector3 = point(sk, hand+"UpperArm")
				var from: Vector3 = shoulder.direction_to(point(sk, hand+"Hand"))
				var toward: Vector3 = shoulder.direction_to(target)
				turn(sk, sk.find_bone(hand+"UpperArm"), Quaternion(from, toward), w)
			steady_head(sk,true)
			for side: String in ["Left","Right"]:
				fingers(sk,side,axes(sk,side),"closed",.97)
			return
		# В игре оставляем особые позы падения и переноски груза самим клипам.
		if locomotion.current_animation in ["idle", "walk", "run", "sneak"]:
			for side: String in ["Left", "Right"]:
				fingers(sk, side, axes(sk, side), "open", 0.74)
		return
	steady_head(sk)
	for side: String in ["Left", "Right"]:
		relax(sk, side)


static func point(sk: Skeleton3D, key: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(key)).origin


static func turn(sk: Skeleton3D, joint: int, delta: Quaternion, amount: float = 1.0) -> void:
	var parent: int = sk.get_bone_parent(joint)
	var parent_rotation: Quaternion = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var local: Quaternion = parent_rotation.inverse() * Quaternion.IDENTITY.slerp(delta, amount) * parent_rotation
	sk.set_bone_pose_rotation(joint, (local * sk.get_bone_pose_rotation(joint)).normalized())


static func steady_head(sk: Skeleton3D, combat: bool = false) -> void:
	var head: int = sk.find_bone("Head")
	var relative: Basis = sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
	var gaze: Vector3 = (relative * Vector3.BACK).normalized()
	var limits: Dictionary = config["limit_deg"]
	var pitch: float = rad_to_deg(asin(clampf(gaze.y, -1.0, 1.0)))
	var target: float = clampf(pitch, -float(limits["look_down"]), float(limits["look_up"]))
	if combat:
		# В наклоне держим подбородок ближе к груди. При ударе в живот
		# голова уходит вниз вместе с корпусом, не отскакивая назад.
		var chest := sk.find_bone("Chest")
		var body: Basis = sk.get_bone_global_pose(chest).basis * sk.get_bone_global_rest(chest).basis.inverse()
		var lean := rad_to_deg(asin(clampf(body.z.y, -1.0, 1.0)))
		var high := clampf(lean + 12.0, -31.0, -9.0)
		target = clampf(pitch, -46.0, high)
	var lateral: Vector3 = Vector3.UP.cross(gaze).normalized()
	if lateral.length_squared() < 0.9:
		return
	var roll: float = rad_to_deg(lateral.signed_angle_to(relative.x, gaze))
	var max_roll: float = limits["tilt"]
	var tilt: float = clampf(roll, -max_roll, max_roll) - roll
	var correction: Quaternion = Quaternion(lateral, deg_to_rad(pitch - target)) * Quaternion(gaze, deg_to_rad(tilt))
	# Разделяем наклон между шеей и головой, сохраняем поворот к цели.
	turn(sk, sk.find_bone("Neck"), correction, 0.38)
	turn(sk, head, correction, 0.62)


static func support(sk: Skeleton3D, side: String, mode: String) -> void:
	var joint: int = sk.find_bone(side + "Hand")
	var wrist: Vector3 = sk.get_bone_global_pose(joint).origin
	var forearm: Vector3 = (wrist - point(sk, side + "LowerArm")).normalized()
	var hand: Vector3 = (point(sk, side + "MiddleProximal") - wrist).normalized()
	var bend: float = hand.angle_to(forearm)
	var limit: float = deg_to_rad(config["limit_deg"][mode])
	if bend > limit:
		turn(sk, joint, Quaternion(hand, forearm), 1.0 - limit / bend)


## Векторы направлены к большому пальцу, вдоль ладони и внутрь ладони.
static func axes(sk: Skeleton3D, side: String) -> Basis:
	var along: Vector3 = (point(sk, side + "MiddleProximal") - point(sk, side + "Hand")).normalized()
	var across: Vector3 = point(sk, side + "IndexProximal") - point(sk, side + "LittleProximal")
	across = across.slide(along).normalized()
	var inside: Vector3 = along.cross(across) * (1.0 if side == "Left" else -1.0)
	return Basis(across, along, inside)


static func aim(sk: Skeleton3D, key: String, direction: Vector3, weight: float) -> void:
	var joint: int = sk.find_bone(key)
	var children: PackedInt32Array = sk.get_bone_children(joint)
	var pose: Transform3D = sk.get_bone_global_pose(joint)
	# У последней фаланги ориентиром служит концевая кость, а не ось средней.
	var local: Vector3 = sk.get_bone_rest(children[0] if not children.is_empty() else joint).origin
	var current: Vector3 = (pose.basis * local).normalized()
	turn(sk, joint, Quaternion(current, direction.normalized()), weight)


static func fingers(sk: Skeleton3D, side: String, frame: Basis, style: String, amount: float, radius: float = 0.0) -> void:
	var pattern: Array = config[style + "_deg"]
	var held: bool = style == "closed"
	var flat: bool = style == "plant"
	var palm: float = point(sk, side + "Hand").distance_to(point(sk, side + "MiddleProximal"))
	var fit: float = clampf((0.026 * palm / 0.077 - radius - 0.009) * 950.0, -9.0, 10.0)
	for i: int in DIGITS.size():
		var spread: float = config["spread"][i]
		var prefix: String = side + DIGITS[i]
		var joints: Array[String] = ["Proximal", "Intermediate", "Distal"]
		for k: int in 3:
			var degrees: float = pattern[i][k]
			if held:
				degrees += fit * (0.32 if k == 0 else 1.0)
			var angle: float = deg_to_rad(degrees)
			var direction: Vector3 = frame.y * cos(angle) + frame.z * sin(angle)
			direction += frame.x * spread * (0.2 if held else (1.75 if flat else 1.0))
			aim(sk, prefix + joints[k], direction, amount)
	# Противопоставление большого пальца. При опоре он отведён в сторону.
	var thumb: String = side + "Thumb"
	if held:
		aim(sk, thumb + "Metacarpal", frame * Vector3(0.55, 0.76, 0.64), amount)
		aim(sk, thumb + "Proximal", frame * Vector3(-0.15, 0.62, 0.82), amount)
		aim(sk, thumb + "Distal", frame * Vector3(-0.9, 0.5, 0.1), amount)
	else:
		var depth: float = -0.07 if flat else 0.37
		aim(sk, thumb + "Metacarpal", frame * Vector3(0.7, 0.8, depth), amount)
		aim(sk, thumb + "Proximal", frame * Vector3(0.46, 0.85, depth), amount)
		aim(sk, thumb + "Distal", frame * Vector3(0.15, 1.0, depth), amount)


static func relax(sk: Skeleton3D, side: String) -> void:
	# Держим ладонь снаружи бедра. Иначе при шаге свободная кисть исчезает в одежде.
	var upper: int = sk.find_bone(side + "UpperArm")
	var shoulder: Vector3 = sk.get_bone_global_pose(upper).origin
	var wrist: Vector3 = point(sk, side + "Hand")
	var hip: Vector3 = point(sk, "Hips")
	var outward: Vector3 = (point(sk, side + "UpperLeg") - hip).slide(Vector3.UP).normalized()
	var below: float = 1.0 - smoothstep(0.0, shoulder.y - hip.y, wrist.y - hip.y)
	var clearance: float = (shoulder - hip).dot(outward) * 1.12
	var offset: float = clampf(clearance - (wrist - hip).dot(outward), 0.0, 0.095) * below
	if offset > 0.0:
		var arm: Vector3 = wrist - shoulder
		turn(sk, upper, Quaternion(arm.normalized(), (arm + outward * offset).normalized()))
	support(sk, side, "free")
	fingers(sk, side, axes(sk, side), "open", 0.74)


## У свободной руки во время замаха есть вес и небольшой сгиб в локте.
static func balance(sk: Skeleton3D, side: String) -> void:
	var upper: int = sk.find_bone(side + "UpperArm")
	var lower: int = sk.find_bone(side + "LowerArm")
	var arm: Vector3 = (point(sk, side + "LowerArm") - point(sk, side + "UpperArm")).normalized()
	var high: float = smoothstep(-0.88, 0.15, arm.y)
	turn(sk, upper, Quaternion(arm, Vector3.DOWN), high * 0.29 * smoothstep(-1., -.48, -arm.y))
	var elbow: Vector3 = point(sk, side + "LowerArm")
	var forearm: Vector3 = (point(sk, side + "Hand") - elbow).normalized()
	var chest: int = sk.find_bone("UpperChest")
	var facing: Vector3 = sk.get_bone_global_pose(chest).basis * sk.get_bone_global_rest(chest).basis.inverse() * Vector3.BACK
	var guard: Vector3 = (facing + Vector3.DOWN * 0.28).normalized()
	turn(sk, lower, Quaternion(forearm, guard), (0.23 + high * 0.11)*smoothstep(-1., -.52, forearm.dot(guard)))
