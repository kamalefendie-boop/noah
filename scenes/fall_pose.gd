extends SkeletonModifier3D
## В конце падения плечи заваливаются набок, лицо отворачивается от камеры.
const Pose = preload("res://scenes/cast_pose.gd")
const Space = preload("res://scenes/fall_space.gd")
var space: Space
const STOCK: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const HEAVY: StringName = &"falls/heavy"
const ARROW: StringName = &"falls/arrow"
const BUCKLE: StringName = &"falls/buckle"
const PITCH: StringName = &"falls/pitch"
const FORWARD: StringName = NoahFigure.ANIM_DEATH_FORWARD
const BACK: StringName = NoahFigure.ANIM_DEATH_BACK
## Секунды показа и момент потери опоры. Например, у лучника колени
## подламываются гораздо позже, чем в коротком падении на спину.
const SECONDS: Dictionary = {BACK: 1.78, FORWARD: 1.92, HEAVY: 2.04, ARROW: 2.42, BUCKLE: 2.18, PITCH: 2.34}
const RELEASE: Dictionary = {BACK: .22, FORWARD: .29, HEAVY: .61, ARROW: 1.02, BUCKLE: .56, PITCH: .89}
static var _library: AnimationLibrary
const ROLL: Dictionary = {"Spine": 15.0, "Chest": 17.0, "UpperChest": 14.0, "Neck": 27.0, "Head": 38.0}
var player: AnimationPlayer
var clip_name: StringName = BACK
var yaw: float = 0.0
var _right: Vector3


static func clip_for(record: Dictionary) -> StringName:
	var sector := int(record.get("impact_side", 0))
	var impact := str(record.get("impact", ""))
	# Используем только сохранённые признаки. После извлечения ножа
	# и загрузки у тела должна остаться та же поза.
	if sector in [3, 4, 5]:
		if record.has("kind") and (sector != 4 or impact in ["heavy", "arrow"]):
			return PITCH
		return FORWARD
	match impact:
		"heavy": return HEAVY
		"arrow": return ARROW
		"knife", "light":
			if record.get("kind", "") == "goblin" and sector in [7, 0, 1]:
				return BUCKLE
	return BACK


func falls_forward() -> bool:
	return clip_name == FORWARD or clip_name == PITCH


## После контакта корпуса с землёй руки и ноги ещё оседают. Остальные
## бойцы уже могут действовать, но в тесноте даём телу сползти со стены.
func blocking_time() -> float:
	if not space.ragdoll.active:
		return SECONDS[clip_name]
	return float(RELEASE[clip_name]) + (.76 if space.compact else .68)


func configure(record: Dictionary) -> void:
	clip_name = clip_for(record)
	_right = Vector3.ZERO
	# Нумерация клеток идёт по часовой стрелке, положительный поворот Y — против.
	var sector: int = int(record.get("impact_side", 0))
	var axis: int = 4 if falls_forward() else 0
	yaw = -deg_to_rad(32.0) * wrapi(sector - axis, -4, 4)
	if clip_name in [HEAVY, ARROW, BUCKLE, PITCH] and not player.has_animation_library(&"falls"):
		if _library == null:
			_library = AnimationLibrary.new()
			_library.add_animation(&"heavy", STOCK.get_animation(&"pro_longbow_pack_standing_death_backward_01"))
			_library.add_animation(&"arrow", STOCK.get_animation(&"lite_sword_and_shield_pack_sword_and_shield_death"))
			_library.add_animation(&"buckle", STOCK.get_animation(&"creature_npc_pack_mutant_dying"))
			_library.add_animation(&"pitch", STOCK.get_animation(&"pro_longbow_pack_standing_death_forward_01"))
		player.add_animation_library(&"falls", _library)
	if record.has_all(["x", "y"]):
		space.plan(clip_name, falls_forward(), yaw, str(record.get("impact", "")))
		if space.ragdoll.active:
			space.ragdoll.duration = SECONDS[clip_name]
			space.ragdoll.support_until = RELEASE[clip_name]
	else:
		space.reset()


func _process_modification() -> void:
	# При восстановлении тела проигрыватель уже стоит на паузе.
	if player.assigned_animation != clip_name or space.compact:
		return
	var progress: float = player.current_animation_position / player.current_animation_length
	var sk: Skeleton3D = get_skeleton()
	var contact: float = 0.72 if clip_name == ARROW else (0.56 if clip_name == HEAVY else 0.40)
	if clip_name == PITCH:
		contact = .66
	elif clip_name == BUCKLE:
		contact = .49
	if not is_zero_approx(yaw):
		var hips: int = sk.find_bone("Hips")
		var turn: Quaternion = Quaternion(Vector3.UP, yaw * smoothstep(0.03, contact, progress))
		sk.set_bone_pose_position(hips, turn * sk.get_bone_pose_position(hips))
		sk.set_bone_pose_rotation(hips, turn * sk.get_bone_pose_rotation(hips))
	var amount: float = smoothstep(contact - 0.12, minf(contact + 0.32, 0.94), progress)
	if amount <= 0.0:
		return
	if falls_forward():
		_prone(sk, amount)
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_basis.z if cam != null else Vector3(1, 1, 1)
	# Берём сторону по конечному кадру, чтобы она не менялась во время движения.
	if _right.is_zero_approx():
		var clip: Animation = player.get_animation(clip_name)
		var chest: int = sk.find_bone("UpperChest")
		var last: Basis = NoahFigure.bone_pose_at(clip, sk, chest, clip.length).basis
		_right = (last * sk.get_bone_global_rest(chest).basis.inverse()).x.rotated(Vector3.UP, yaw)
	var side: float = -1.0 if (sk.global_basis * _right).dot(eye) > 0.0 else 1.0
	var torso: int = sk.find_bone("UpperChest")
	var before: Quaternion = sk.get_bone_global_pose(torso).basis.get_rotation_quaternion()
	for key: String in ROLL:
		var joint: int = sk.find_bone(key)
		if key in ["Neck", "Head"]:
			# Убираем собственный разворот головы в клипе перед поворотом на бок.
			var rest: Quaternion = sk.get_bone_rest(joint).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(joint, sk.get_bone_pose_rotation(joint).slerp(rest, amount))
		var axes: Basis = sk.get_bone_global_pose(joint).basis * sk.get_bone_global_rest(joint).basis.inverse()
		Pose.turn(sk, joint, Quaternion(axes.y.normalized(), deg_to_rad(ROLL[key]) * side), amount)
	# Руки сохраняют опору из исходного падения, иначе локоть проходит сквозь пол.
	var undo: Quaternion = before * sk.get_bone_global_pose(torso).basis.get_rotation_quaternion().inverse()
	for arm: String in ["Left", "Right"]:
		Pose.turn(sk, sk.find_bone(arm + "Shoulder"), undo, 0.75)
		Pose.turn(sk, sk.find_bone(arm + "UpperArm"), undo, 0.25)
	# В исходной позе левая рука вытянута в сторону, правая лежит на груди.
	var settle: float = smoothstep(contact + 0.08, minf(contact + 0.43, 0.98), progress)
	if settle > 0.0:
		_rest_on_floor(sk, "LeftUpperArm", "LeftLowerArm", 0.065, settle)
		_rest_on_floor(sk, "LeftLowerArm", "LeftHand", 0.05, settle)
		if clip_name in [HEAVY, ARROW]:
			_rest_on_floor(sk, "RightUpperArm", "RightLowerArm", 0.065, settle)
			_rest_on_floor(sk, "RightLowerArm", "RightHand", 0.05, settle)
		if clip_name == ARROW:
			_rest_on_floor(sk, "RightLowerLeg", "RightFoot", 0.075, settle)


func _prone(sk: Skeleton3D, amount: float) -> void:
	# При падении вперёд голова уже повёрнута на бок. Опускаем взгляд к земле.
	var head: int = sk.find_bone("Head")
	var axes: Basis = sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
	var tilt: Quaternion = Quaternion(axes.z.normalized(), Vector3.DOWN)
	Pose.turn(sk, head, tilt, 0.59 * amount)
	_rest_on_floor(sk, "LeftUpperLeg", "LeftLowerLeg", 0.07, amount)
	_rest_on_floor(sk, "LeftLowerLeg", "LeftFoot", 0.075, amount)
	_rest_on_floor(sk, "LeftUpperArm", "LeftLowerArm", 0.055, amount)
	_rest_on_floor(sk, "LeftLowerArm", "LeftHand", 0.045, amount)


func _rest_on_floor(sk: Skeleton3D, parent: String, child: String, height: float, amount: float) -> void:
	var origin: Vector3 = Pose.point(sk, parent)
	var segment: Vector3 = Pose.point(sk, child) - origin
	var flat: Vector3 = segment.slide(Vector3.UP).normalized()
	if flat.is_zero_approx():
		return
	var tilt: float = asin(clampf((height - origin.y) / segment.length(), -0.98, 0.98))
	var target: Vector3 = flat * cos(tilt) + Vector3.UP * sin(tilt)
	# У почти вертикальной руки проекция меняет направление от малейшего
	# движения локтя. Не разворачиваем её по этой оси до выхода из вертикали.
	if parent.ends_with("Arm"):
		var horizontal := segment.slide(Vector3.UP).length() / segment.length()
		amount *= maxf(smoothstep(.05, .62, horizontal), smoothstep(.48, .94, amount))
	Pose.turn(sk, sk.find_bone(parent), Quaternion(segment.normalized(), target), amount)
