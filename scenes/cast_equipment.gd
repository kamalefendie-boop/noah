extends SkeletonModifier3D
## Визуальный хват. Местное начало каждого предмета находится в рукояти.
## Размещать на GeneralSkeleton после коррекции ткани. В мир не пишет.

const DIRECTORY: String = "res://assets/weapons/"
const Pose = preload("res://scenes/cast_pose.gd")
const Fall = preload("res://scenes/fall_pose.gd")
const Drop = preload("res://scenes/fall_equipment.gd")
var _drop: Drop
var preserve_free_pose: bool = false
const ARROW_CLIP: StringName = &"shooting_arrow"
const RELEASE: float = 3.16
const GRIPS: String = "res://assets/characters/grips.json"
static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GRIPS))
var _poses: Dictionary = {}
var _targets: Dictionary = {}

var player: AnimationPlayer
var main: Node3D
var palm_factor: float = 1.0
var offhand: Node3D
var quiver: Node3D
var arrow: Node3D
var strings: Array[MeshInstance3D] = []
var weapon: String
var grip: float = 1.0
var item_scale: float = 1.0


## Конец непетлевого удара плавно возвращается в исходную стойку.
static func combat_pose(mixer: AnimationPlayer, sk: Skeleton3D, seconds: float) -> void:
	var length: float = mixer.current_animation_length
	var speed: float = 0.72 if mixer.current_animation.ends_with("_attack_4") else 0.81
	var stroke: float = length / speed
	var phase: float = fposmod(seconds, stroke + 0.74)
	if phase < stroke:
		mixer.seek(phase * speed, true)
		return
	mixer.seek(length - 0.001, true)
	var rotations: Array[Quaternion] = []
	for i: int in sk.get_bone_count():
		rotations.append(sk.get_bone_pose_rotation(i))
	var hip: int = sk.find_bone("Hips")
	var end_pos: Vector3 = sk.get_bone_pose_position(hip)
	mixer.seek(0.0, true)
	var factor: float = smoothstep(stroke, stroke + 0.56, phase)
	sk.set_bone_pose_position(hip, end_pos.lerp(sk.get_bone_pose_position(hip), factor))
	for i: int in sk.get_bone_count():
		sk.set_bone_pose_rotation(i, rotations[i].slerp(sk.get_bone_pose_rotation(i), factor))


func is_bow() -> bool:
	return weapon == "bow" or weapon == "shortbow"


func equip(mixer: AnimationPlayer, item: String, shield: bool = false) -> void:
	player = mixer
	weapon = item
	_drop = null
	_prepare_grips()
	for child: Node in get_children():
		child.free()
	strings.clear()
	main = _item(item)
	offhand = _item("shield") if shield and not is_bow() else null
	if is_bow():
		quiver = _item("reed_quiver" if item == "shortbow" else "quiver")
		arrow = _item("arrow")
		var cord: StandardMaterial3D = StandardMaterial3D.new()
		cord.albedo_color = Color("c2ae84")
		for i: int in 2:
			var segment: MeshInstance3D = MeshInstance3D.new()
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.height = 1.0
			cylinder.top_radius = 0.0016
			cylinder.bottom_radius = 0.0016
			cylinder.radial_segments = 6
			segment.mesh = cylinder
			segment.material_override = cord
			add_child(segment)
			strings.append(segment)


func _item(key: String) -> Node3D:
	var scene: PackedScene = load(DIRECTORY + key + ".glb") as PackedScene
	var prop: Node3D = scene.instantiate() as Node3D
	add_child(prop)
	return prop


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or main == null or not visible:
		return
	if not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		Pose.steady_head(sk)
		if not is_bow() and offhand == null and weapon != "spear":
			if weapon in ["sword", "axe", "heavy_axe", "falchion"]:
				Pose.balance(sk, "Left")
			Pose.relax(sk, "Left")
	if is_bow():
		_archery(sk)
		_fall(sk)
		return
	var right: Transform3D = _palm(sk, "Right", grip)
	if weapon == "spear":
		var left: Transform3D = _palm(sk, "Left", grip)
		# При повороте ладоней сдвигаются и центры хватов. Уточняем ось древка.
		for pass_id: int in 4:
			var line: Vector3 = (left.origin - right.origin).normalized()
			right = _align(sk, "Right", right, line)
			left = _align(sk, "Left", left, line)
		var shaft: Vector3 = (left.origin - right.origin).normalized()
		right.basis = Basis(Quaternion(right.basis.y, shaft)) * right.basis
		right.origin = right.origin.lerp(left.origin, 0.4)
	main.transform = right.scaled_local(Vector3.ONE * item_scale)
	if offhand != null:
		offhand.transform = _palm(sk, "Left", grip)
	_fall(sk)


func _fall(sk: Skeleton3D) -> void:
	if preserve_free_pose or player == null or not Fall.SECONDS.has(player.assigned_animation):
		return
	var rag: Drop.Ragdoll = sk.get_node_or_null("FallRagdoll") as Drop.Ragdoll
	if rag == null or not rag.active or rag.clip != player.assigned_animation:
		return
	if _drop == null:
		_drop = Drop.new()
	_drop.place(main, rag, 1 if is_bow() else -1, strings)
	if is_bow():
		_drop.place(quiver, rag, 0)
	if offhand != null:
		_drop.place(offhand, rag, 1)
	if rag.frame > 6:
		for side: String in ["Right", "Left"]:
			Pose.fingers(sk, side, Pose.axes(sk, side), "open", smoothstep(6.0, 19.0, rag.frame) * 0.68)


func _align(sk: Skeleton3D, side: String, hand: Transform3D, line: Vector3) -> Transform3D:
	# При смерти ориентацию кисти уже рассчитал рэгдолл. Древко и лук
	# отпускаются независимо и больше не тянут за собой сустав.
	if player != null and Fall.SECONDS.has(player.assigned_animation):
		return hand
	var wrist: int = sk.find_bone(side + "Hand")
	var pivot: Vector3 = sk.get_bone_global_pose(wrist).origin
	var axis: Vector3 = hand.basis.y
	var turn: Quaternion = Quaternion(axis, line if axis.dot(line) >= 0.0 else -line)
	Pose.turn(sk, wrist, turn)
	return Transform3D(Basis(turn) * hand.basis, pivot + turn * (hand.origin - pivot))


## Повороты в локальных осях каждой фаланги подобраны по сетке рукояти.
## Порядок в файле — от указательного к мизинцу, затем большой палец.
func _prepare_grips() -> void:
	_targets.clear()
	var sk: Skeleton3D = get_skeleton()
	var model: Node = sk
	while model != null and model.scene_file_path.is_empty():
		model = model.get_parent()
	_poses = profiles.get(model.scene_file_path.get_base_dir().get_file(), {}) if model != null else {}
	var right: Dictionary = _poses.get("Right", {})
	item_scale = float(right.get("scale", 1.0)) if right.get("item") == weapon else 1.0
	for side: String in _poses:
		var rotations: Array = _poses[side]["rotations"]
		var joints: Dictionary[int, Quaternion] = {}
		for digit: String in Pose.DIGITS + ["Thumb"]:
			var names: Array = ["Metacarpal", "Proximal", "Distal"] if digit == "Thumb" else ["Proximal", "Intermediate", "Distal"]
			for suffix: String in names:
				var q: Array = rotations[joints.size()]
				var id: int = sk.find_bone(side + digit + suffix)
				joints[id] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
		_targets[side] = joints


func _palm(sk: Skeleton3D, side: String, amount: float) -> Transform3D:
	Pose.support(sk, side, "grip")
	var frame: Basis = Pose.axes(sk, side)
	var base: Vector3 = Pose.point(sk, side + "MiddleProximal").lerp(Pose.point(sk, side + "RingProximal"), 0.5)
	var item: String = "shield" if side == "Left" and offhand != null else weapon
	var radius: float = Pose.config["handle_radius_m"][item]
	var center: Vector3 = base + frame.z * (radius + 0.009) + frame.y * 0.004
	if _poses.has(side) and _poses[side]["item"] == item:
		var offset: Array = _poses[side]["center_mm"]
		center = base + frame * Vector3(offset[0], offset[1], offset[2]) * 0.001 * palm_factor
		var joints: Dictionary = _targets[side]
		if amount >= 1.0:
			for id: int in joints:
				sk.set_bone_pose_rotation(id, joints[id])
		else:
			_close_fingers(sk, side, frame, joints, amount)
	else:
		Pose.fingers(sk, side, frame, "closed", amount, radius)
	return Transform3D(Basis(frame.x.cross(frame.y), frame.x, frame.y).orthonormalized(), center)


## Мизинец и безымянный начинают обхват. Большой обходит рукоять снаружи.
func _close_fingers(sk: Skeleton3D, side: String, frame: Basis, joints: Dictionary, amount: float) -> void:
	Pose.fingers(sk, side, frame, "open", 1.0)
	var step: int = 0
	for id: int in joints:
		var finger: int = step / 3
		var delay: float = (3 - finger) * 0.035 + (step % 3) * 0.045
		var t: float = smoothstep(delay, 0.80 + delay, amount) if finger < 4 else 1.0
		sk.set_bone_pose_rotation(id, sk.get_bone_pose_rotation(id).slerp(joints[id], t))
		step += 1
	var axis: Vector3 = frame.x if side == "Right" else -frame.x
	var open: float = 1.0 - smoothstep(0.24, 1.0, amount)
	Pose.turn(sk, sk.find_bone(side + "ThumbMetacarpal"), Quaternion(axis, 0.56 * open))


## У короткого лука кисть при натяжении проходит снаружи широкого капюшона.
## Сохраняем плоскость сгиба локтя и обе длины костей.
func _draw_clear(sk: Skeleton3D, t: float) -> void:
	var amount: float = smoothstep(1.78, 2.39, t) * (1.0 - smoothstep(3.85, 4.54, t))
	if amount <= 0.0:
		return
	var head: int = sk.find_bone("Head")
	var pose: Transform3D = sk.get_bone_global_pose(head)
	var facing: Basis = pose.basis * sk.get_bone_global_rest(head).basis.inverse()
	var offset: Array = Pose.config["shortbow_wrist_m"]
	var target: Vector3 = pose.origin + facing * Vector3(offset[0], offset[1], offset[2])
	var shoulder: Vector3 = Pose.point(sk, "RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightLowerArm") - shoulder
	var hand: Vector3 = Pose.point(sk, "RightHand") - shoulder
	var reach: Vector3 = hand.lerp(target - shoulder, amount)
	var a: float = arm.length()
	var b: float = hand.distance_to(arm)
	var length: float = clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var axis: Vector3 = reach.normalized()
	var along: float = (a * a - b * b + length * length) / (2.0 * length)
	var pole: Vector3 = arm.slide(hand.normalized()).slide(axis).normalized()
	var elbow: Vector3 = axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(arm.normalized(), elbow.normalized()))
	var current: Vector3 = Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(current.normalized(), (axis * length - elbow).normalized()))


## Точка выстрела зафиксирована в мире, пока лучник опускает лук.
var _shot_time: float = 0.0
var _shot_target: Vector3
var _shot_origin: Vector3
var _released: bool = false


func aim_shot(target: Vector3, flight: float) -> void:
	_shot_target = target
	_shot_time = flight
	_released = false


func clear_shot() -> void:
	_shot_time = 0.0
	_released = false
	arrow.hide()


func _archery(sk: Skeleton3D) -> void:
	var t: float = 0.0
	if is_instance_valid(player) and player.current_animation.get_file() == ARROW_CLIP:
		t = player.current_animation_position
	if weapon == "shortbow" and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		_draw_clear(sk, t)
	var hand: Transform3D = _palm(sk, "Left", grip)
	Pose.support(sk, "Right", "draw")
	var frame: Basis = Pose.axes(sk, "Right")
	var hook: float = smoothstep(0.55, 1.6, t) * (1.0 - smoothstep(RELEASE, RELEASE + 0.13, t))
	Pose.fingers(sk, "Right", frame, "open", 0.65)
	Pose.fingers(sk, "Right", frame, "closed", hook * 0.72, 0.012)
	var draw: Vector3 = Pose.point(sk, "RightMiddleIntermediate").lerp(Pose.point(sk, "RightIndexIntermediate"), 0.5) + frame.z * 0.008
	var chest: int = sk.find_bone("UpperChest")
	var back: Basis = sk.get_bone_global_pose(chest).basis * sk.get_bone_global_rest(chest).basis.inverse()
	var short_bow: bool = weapon == "shortbow"
	var tilt: float = 0.89 if short_bow else 0.41
	var offset: Vector3 = Vector3(-0.05, 0.035, -0.185) if short_bow else Vector3(-0.09, 0.0, -0.22)
	quiver.transform = Transform3D(back * Basis(Vector3.BACK, tilt), sk.get_bone_global_pose(chest).origin + back * offset)
	var pulling: float = smoothstep(1.43, 1.96, t)
	var loose: float = smoothstep(RELEASE, RELEASE + 0.058, t)
	var forward: Vector3 = Vector3.BACK.slerp((hand.origin - draw).normalized(), pulling * (1.0 - smoothstep(3.76, 4.5, t)))
	var up: Vector3 = Vector3.UP.rotated(Vector3.BACK, 0.93 * (1.0 - smoothstep(1.85, 2.45, t)) + 0.89 * smoothstep(4.0, 4.8, t))
	var lateral: Vector3 = up.cross(forward).normalized()
	var bow: Basis = Basis(lateral, forward.cross(lateral), forward)
	hand = _align(sk, "Left", hand, bow.y)
	var brace: float = -0.121 if short_bow else -0.21
	var half_span: float = 0.574 if short_bow else 0.754
	var rest: Vector3 = hand.origin + bow * Vector3(0.0, 0.052, brace)
	var notch: Vector3 = rest.lerp(draw, pulling * (1.0 - loose))
	var stretch: float = smoothstep(0.21, 0.82, notch.distance_to(hand.origin))
	# При натяжении сближаем концы плеч, сохраняя толщину рукояти.
	var bent: Basis = bow.scaled_local(Vector3(1.0, 1.0 - stretch * 0.14, 1.0))
	main.transform = Transform3D(bent, hand.origin)
	for i: int in 2:
		var tip: Vector3 = main.transform * Vector3(0.0, half_span if i == 0 else -half_span, brace)
		var span: Vector3 = tip - notch
		var b: Basis = Basis(Quaternion(Vector3.UP, span.normalized()))
		b.y *= span.length()
		strings[i].transform = Transform3D(b, notch.lerp(tip, 0.5))
	arrow.visible = t > 0.61 and t < RELEASE + 0.27
	var origin: Vector3 = draw.lerp(notch, smoothstep(1.35, 1.6, t)) + forward * maxf(0.0, t - RELEASE) * 24.0
	var aim: Vector3 = (main.transform * Vector3(0.022, 0.058, 0.0) - draw).normalized()
	if _shot_time > 0.0 and t >= RELEASE:
		if not _released:
			_shot_origin = sk.to_global(draw)
			_released = true
		var u: float = clampf((t - RELEASE) / _shot_time, 0.0, 1.0)
		arrow.visible = u < 1.0
		# Начало модели у оперения, до цели должен долететь наконечник.
		var tangent: Vector3 = _shot_target - _shot_origin + Vector3.UP * (0.36 - 0.72 * u)
		aim = (sk.global_basis.inverse() * tangent).normalized()
		# Длина arrow.glb от паза до острия в локальных координатах скелета.
		var tip: Vector3 = _shot_origin.lerp(_shot_target, u) + Vector3.UP * (0.36 * u * (1.0 - u))
		origin = sk.to_local(tip) - aim * (0.875 * 1.17 * u)
	arrow.transform = Transform3D(Basis(Quaternion(Vector3.BACK, aim)).scaled_local(Vector3(1.0, 1.0, 1.17)), origin)
