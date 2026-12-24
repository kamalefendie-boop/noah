class_name LastSightHand
extends SkeletonModifier3D
## Последнее движение Ноя (LastSight, #598): упав, пальцы сжимаются, вздрагивают ещё раз и разжимаются
## навсегда. Только показ; t — секунда анимации падения.

const Pose = preload("res://scenes/cast_pose.gd")
const GRIP: float = 0.62
const TWITCH: float = 0.30
var t: float = 0.0


## Насколько сжата кисть (0..1): хватка сразу после удара о землю, слабый рывок, покой.
static func clench(at: float) -> float:
	var from: float = LastSight.THUD
	var grip: float = smoothstep(from + 0.02, from + 0.14, at) * (1.0 - smoothstep(from + 0.16, from + 0.32, at))
	var last: float = smoothstep(from + 0.36, from + 0.41, at) * (1.0 - smoothstep(from + 0.42, from + 0.58, at))
	return maxf(GRIP * grip, TWITCH * last)


func _process_modification() -> void:
	var amount: float = clench(t)
	var sk: Skeleton3D = get_skeleton()
	if amount <= 0.001 or sk == null or sk.find_bone("LeftLittleProximal") < 0:
		return
	for side: String in ["Left", "Right"]:
		Pose.fingers(sk, side, Pose.axes(sk, side), "closed", amount * (1.0 if side == "Left" else 0.7))
