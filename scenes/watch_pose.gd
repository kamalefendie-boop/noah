extends SkeletonModifier3D
## После анимации и хвата. Голова начинает поворот раньше, чем плечи.
const Pose = preload("res://scenes/cast_pose.gd")
var lead: float = 0.0
var lean: float = 0.0
var scan: float = 0.0
var phase: float = 0.0


func follow(turn: float, attentive: bool, looking: bool, delta: float) -> void:
	var blend: float = 1.0 - exp(-15.0 * delta)
	lead = lerpf(lead, clampf(turn, -0.75, 0.75), blend)
	lean = lerpf(lean, 1.0 if attentive else 0.0, blend)
	phase = phase + delta if looking else 0.0
	scan = lerpf(scan, sin(phase * 4.2) * 0.33, blend)
	active = absf(lead) + absf(scan) + lean > 0.002


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or sk.find_bone("Chest") < 0 or sk.find_bone("Neck") < 0 or sk.find_bone("Head") < 0:
		return
	var yaw: float = clampf(lead + scan, -0.82, 0.82)
	var pitch: float = lean * 0.055
	Pose.turn(sk, sk.find_bone("Chest"), Quaternion(Vector3.UP, yaw * 0.08) * Quaternion(Vector3.RIGHT, pitch))
	Pose.turn(sk, sk.find_bone("Neck"), Quaternion(Vector3.UP, yaw * 0.37) * Quaternion(Vector3.RIGHT, -pitch * 0.46))
	Pose.turn(sk, sk.find_bone("Head"), Quaternion(Vector3.UP, yaw * 0.55) * Quaternion(Vector3.RIGHT, -pitch * 0.54))
