extends RefCounted
## Двуручный топор: правая рука идёт по записи, левая держит то же древко ниже (#661).
## Записи Great Sword сняты с мечом в двух руках, поэтому линия древка — от левой ладони к правой.
const Pose = preload("res://scenes/cast_pose.gd")
## За сколько секунд левая берётся за древко или отпускает его.
const BLEND := .24
## Насколько выше обычного места хвата держит правая: ниже неё должно хватить древка на левую.
const RAISE := .06
## На сколько древко провёрнуто в ладонях, градусы: у меча две кромки, у топора одна, и в миг удара она
## должна идти вперёд. Перехват — на замахе, обратно — после удара.
const ROLL: Dictionary = {"great_chop": -43., "great_heave": -43.}


## Записи из набора Great Sword: топор в обеих руках от начала до конца.
static func held(player: AnimationPlayer) -> bool:
	return player.get_animation(player.assigned_animation).resource_name.begins_with("great_")


## Доля двуручного хвата. В стойке, ударах и реакциях 1; в уклоне и захвате левая отпускает древко — 0.
## Между клипами доля меняется плавно, вместе со смешиванием поз.
static func weight(player: AnimationPlayer) -> float:
	if player == null or not player.has_animation(player.assigned_animation):
		return 0.
	var key := player.assigned_animation
	var goal := 1. if held(player) else 0.
	var t := player.current_animation_position
	var state: Dictionary = player.get_meta(&"two_hand", {"key": key, "from": goal, "at": 0., "now": goal})
	if state.key != key:
		state = {"key": key, "from": state.now, "at": t, "now": state.now}
	if t < state.at:  # стойка пошла по кругу
		state.from = goal
		state.at = 0.
	state.now = lerpf(state.from, goal, smoothstep(0., BLEND, t - state.at))
	player.set_meta(&"two_hand", state)
	return state.now


## Поза топора. grip — правая ладонь и древко в ней, amount — доля двуручного хвата.
static func hold(gear: Node3D, sk: Skeleton3D, grip: Transform3D, amount: float) -> Transform3D:
	var player: AnimationPlayer = gear.player
	var wrists: Array[int] = [sk.find_bone("RightHand"), sk.find_bone("LeftHand")]
	var free: Array[Quaternion] = [sk.get_bone_pose_rotation(wrists[0]), sk.get_bone_pose_rotation(wrists[1])]
	var right := grip
	# Там, где в записи левая рука сама отпускает рукоять, топор остаётся в правой.
	amount *= 1. - smoothstep(.45, 1.0, Pose.point(sk, "LeftMiddleProximal").distance_to(Pose.point(sk, "RightMiddleProximal")))
	if amount <= 0.:
		return grip
	# Обе ладони в записи уже на одной линии. Поворот кисти сдвигает ладонь, поэтому линию уточняем.
	var left: Transform3D = gear._palm(sk, "Left", gear.grip * amount)
	for i: int in 3:
		var line := left.origin.direction_to(right.origin)
		right = _along(sk, wrists[0], right, line)
		left = _along(sk, wrists[1], left, line)
	var shaft := left.origin.direction_to(right.origin)
	right.basis = Basis(Quaternion(right.basis.y.normalized(), shaft)) * right.basis
	if amount < 1.:
		for i: int in 2:
			sk.set_bone_pose_rotation(wrists[i], free[i].slerp(sk.get_bone_pose_rotation(wrists[i]), amount))
		right.basis = Basis(grip.basis.get_rotation_quaternion().slerp(right.basis.get_rotation_quaternion(), amount))
		right.origin = gear._palm(sk, "Right", gear.grip, false).origin
	# На размахе левую не заламываем: ладонь отходит от оси древка на пару сантиметров.
	Pose.support(sk, "Left", "grip")
	right.basis *= Basis(Vector3.UP, _roll(player))
	return Transform3D(right.basis, right.origin - right.basis.y.normalized() * RAISE * amount)


## Кратчайший поворот кисти, при котором древко в ладони ложится на линию. Ладонь остаётся повёрнута
## так же, как в записи.
static func _along(sk: Skeleton3D, wrist: int, palm: Transform3D, line: Vector3) -> Transform3D:
	var turn := Quaternion(palm.basis.y.normalized(), line)
	var pivot := sk.get_bone_global_pose(wrist).origin
	Pose.turn(sk, wrist, turn)
	return Transform3D(Basis(turn) * palm.basis, pivot + turn * (palm.origin - pivot))


static func _roll(player: AnimationPlayer) -> float:
	var clip := player.get_animation(player.assigned_animation)
	if not ROLL.has(clip.resource_name):
		return 0.
	var hit := clip.get_marker_time(&"contact")
	var t := player.current_animation_position
	return deg_to_rad(ROLL[clip.resource_name]) * smoothstep(.04, hit * .7, t) * (1. - smoothstep(hit + .20, clip.length - .04, t))
