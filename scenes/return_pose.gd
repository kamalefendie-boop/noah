extends SkeletonModifier3D
## Дыхание и защитное движение после возврата. Все цели в локальных осях скелета (+Z вперёд).
var progress: float = -1.0
var elapsed: float = 0.0
var fall: float = 0.0
var stress: float = 0.0
var way: String = ""
var cfg: Dictionary


## Метки живого звука идут в секундах даже в сокращённой сцене.
static func breath_at(seconds: float, keys: Array) -> float:
	for i: int in range(1, keys.size()):
		var b: Array = keys[i]
		if seconds <= float(b[0]):
			var a: Array = keys[i - 1]
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), seconds))
	return 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or cfg.is_empty():
		return
	if fall > 0.0:
		_tremor(sk, fall, sin(PI * smoothstep(0.58, 0.99, fall)))
		return
	var t: float = progress
	if t < 0.0 or t >= 1.0:
		return
	var hold: float = 1.0 - smoothstep(0.60, 1.0, t)
	var inhale: float = breath_at(elapsed, cfg.breath)
	for side: String in ["LeftShoulder", "RightShoulder"]:
		var id: int = sk.find_bone(side)
		if id >= 0:
			var up: Vector3 = sk.get_bone_global_pose(sk.get_bone_parent(id)).basis.inverse() * Vector3.UP
			sk.set_bone_pose_position(id, sk.get_bone_pose_position(id) + up * float(cfg.shoulder_lift) * inhale * hold)
	var bend: float = (0.32 + 0.48 * smoothstep(0.08, 0.26, t) - 0.26 * inhale) * hold
	_rotate(sk, "Spine", Vector3.RIGHT, bend * 0.53)
	_rotate(sk, "Chest", Vector3.RIGHT, bend * 0.47)
	_rotate(sk, "Neck", Vector3.RIGHT, bend * 0.33)
	_rotate(sk, "Head", Vector3.RIGHT, (0.24 - inhale * 0.43 + 0.19 * smoothstep(0.25, 0.53, t)) * hold)
	_rotate(sk, "Head", Vector3.UP, 0.24 * sin(PI * smoothstep(0.29, 0.88, t)))
	_tremor(sk, t, hold)
	var reach: float = smoothstep(0.015, 0.24, t) * (1.0 - smoothstep(0.6, 0.95, t))
	var look: float = smoothstep(0.32, 0.54, t) * (1.0 - smoothstep(0.68, 0.94, t))
	var chest: int = sk.find_bone(&"Chest")
	if chest < 0:
		return
	var origin: Vector3 = sk.get_bone_global_pose(chest).origin
	var zones: Dictionary = cfg.zones
	var zone: Array = zones.get(way, zones.default)
	var offset: Vector3 = Vector3(float(zone[0]), float(zone[1]), float(zone[2]))
	_arm(sk, "Right", origin + offset, reach, -1.0)
	_arm(sk, "Left", origin + Vector3(0.14, 0.105, 0.34), look, 1.0)
	_rotate(sk, "LeftHand", Vector3.RIGHT, -0.28 * look)


func _tremor(sk: Skeleton3D, t: float, intensity: float) -> void:
	var strength: float = float(cfg.shake) * intensity * (1.0 + stress)
	for side: String in ["Left", "Right"]:
		var shift: float = 0.0 if side == "Left" else 1.7
		_rotate(sk, side + "Hand", Vector3.FORWARD, sin(t * 173.0 + shift) * strength)
		for digit: String in ["Index", "Middle", "Ring", "Little"]:
			shift += 0.8
			_rotate(sk, side + digit + "Proximal", Vector3.FORWARD, sin(t * 121.0 + shift) * strength * 2.2)


func _rotate(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	var id: int = sk.find_bone(bone)
	if id >= 0:
		sk.set_bone_pose_rotation(id, sk.get_bone_pose_rotation(id) * Quaternion(axis, angle))


## Два звена фиксированной длины. Локоть отводится наружу, кисть не растягиваем.
func _arm(sk: Skeleton3D, side: String, goal: Vector3, blend: float, sign_x: float) -> void:
	if blend <= 0.0:
		return
	var upper: int = sk.find_bone(side + "UpperArm")
	var lower: int = sk.find_bone(side + "LowerArm")
	var hand: int = sk.find_bone(side + "Hand")
	if mini(upper, mini(lower, hand)) < 0:
		return
	var shoulder: Vector3 = sk.get_bone_global_pose(upper).origin
	var elbow: Vector3 = sk.get_bone_global_pose(lower).origin
	var wrist: Vector3 = sk.get_bone_global_pose(hand).origin
	var a: float = shoulder.distance_to(elbow)
	var b: float = elbow.distance_to(wrist)
	var target: Vector3 = wrist.lerp(goal, blend) - shoulder
	var d: float = clampf(target.length(), absf(a - b) + 0.001, a + b - 0.001)
	var axis: Vector3 = target.normalized()
	var pole: Vector3 = Vector3(sign_x * 0.58, -1.0, -0.25).slide(axis).normalized()
	var along: float = (a * a + d * d - b * b) / (2.0 * d)
	var mid: Vector3 = axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	_aim(sk, upper, elbow - shoulder, mid, smoothstep(0.0, 0.16, blend))
	var now: Vector3 = sk.get_bone_global_pose(lower).origin
	_aim(sk, lower, sk.get_bone_global_pose(hand).origin - now, shoulder + axis * d - now, smoothstep(0.0, 0.16, blend))


func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3, weight: float) -> void:
	var rot: Quaternion = Quaternion(from.normalized(), to.normalized())
	var parent: Quaternion = sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var delta_q: Quaternion = parent.inverse() * Quaternion.IDENTITY.slerp(rot, weight) * parent
	sk.set_bone_pose_rotation(bone, (delta_q * sk.get_bone_pose_rotation(bone)).normalized())

