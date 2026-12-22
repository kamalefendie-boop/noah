extends SkeletonModifier3D
## Проба NO-455. Здесь только цели и моменты контакта. Суставы решает Godot.
const Gear := preload("res://scenes/cast_equipment.gd")
const SIDES := ["Right", "Left"]
## Запуск из редактора с аргументами через -- --horst-ik, для отладки добавить --ik-draw.
## У TwoBoneIK3D нет сведений о разметке контакта клипа, фазе опоры и размере рукояти.
## Поэтому цели обновляются здесь до работы модификаторов, поворот берёт CopyTransformModifier3D.
static var enabled: bool = OS.has_feature("editor") and OS.get_cmdline_user_args().has("--horst-ik")

var gear: Gear
var targets: Array[Marker3D] = []
var poles: Array[Marker3D] = []
var arms := TwoBoneIK3D.new()
var legs := TwoBoneIK3D.new()
var wrists := CopyTransformModifier3D.new()
var ankles := CopyTransformModifier3D.new()
var locks: Dictionary[int, Transform3D] = {}
var show_targets: bool = OS.get_cmdline_user_args().has("--ik-draw")


func install(sk: Skeleton3D, sword: Gear) -> void:
	name = "HorstIK"
	gear = sword
	sk.add_child(self)
	for chain: TwoBoneIK3D in [arms, legs]:
		sk.add_child(chain)
		chain.set_setting_count(2)
		var rot := wrists if chain == arms else ankles
		sk.add_child(rot)
		rot.set_setting_count(2)
		for i: int in 2:
			var side: String = SIDES[i]
			var limb := "Arm" if chain == arms else "Leg"
			var tip := side + ("Hand" if chain == arms else "Foot")
			var target := Marker3D.new()
			target.name = tip + "Goal"
			var pole := Marker3D.new()
			pole.name = tip + "Pole"
			var parent: Node3D = gear.main if chain == arms else self
			parent.add_child(target)
			parent.add_child(pole)
			targets.append(target)
			poles.append(pole)
			chain.set_root_bone_name(i, side + "Upper" + limb)
			chain.set_middle_bone_name(i, side + "Lower" + limb)
			chain.set_end_bone_name(i, tip)
			chain.set_target_node(i, chain.get_path_to(target))
			chain.set_pole_node(i, chain.get_path_to(pole))
			rot.set_apply_bone_name(i, tip)
			rot.set_reference_type(i, BoneConstraint3D.REFERENCE_TYPE_NODE)
			rot.set_reference_node(i, rot.get_path_to(target))
			rot.set_copy_position(i, false)
			rot.set_copy_scale(i, false)
			rot.set_copy_rotation(i, true)


func _process_modification() -> void:
	var sk := get_skeleton()
	var key := gear.player.assigned_animation
	var upright := not Gear.Fall.SECONDS.has(key) and not gear.preserve_free_pose
	var held := upright and gear.visible and gear.main.visible
	arms.active = held
	wrists.active = held
	legs.active = upright
	ankles.active = upright
	if not upright:
		locks.clear()
		return
	if held:
		_grip(sk, key)
	_feet(sk)
	if show_targets and Engine.has_singleton("DebugDraw3D"):
		var draw := Engine.get_singleton("DebugDraw3D")
		for i: int in range(0 if held else 2, 4):
			draw.call("draw_sphere", targets[i].global_position, .032, Color.GREEN)
			draw.call("draw_sphere", poles[i].global_position, .025, Color.MAGENTA)
			draw.call("draw_line", targets[i].global_position, poles[i].global_position, Color.YELLOW)


func _grip(sk: Skeleton3D, key: String) -> void:
	# Форма пальцев и центр из grips.json, без поправок плеча и кисти из CastPose.
	var palm := gear._palm(sk, "Right", gear.grip, false)
	var support := gear._palm(sk, "Left", gear.grip, false)
	# В профиле меча описана только правая ладонь. Отступ по нормали одинаков.
	var palm_mm: Array = gear._poses.get("Right", {}).get("center_mm", [])
	if not palm_mm.is_empty():
		var local := Gear.Pose.axes(sk, "Left")
		support.origin = Gear.Pose.point(sk, "LeftMiddleProximal").lerp(
				Gear.Pose.point(sk, "LeftRingProximal"), .5) + local * Vector3(palm_mm[0], palm_mm[1], palm_mm[2]) * .001 * gear.palm_factor
	var axis := palm.basis.y
	var forearm := Gear.Pose.point(sk, "RightHand") - Gear.Pose.point(sk, "RightLowerArm")
	var edge := forearm.slide(axis).normalized()
	if edge.is_zero_approx():
		edge = palm.basis.z
	var roll := deg_to_rad(17.)
	if key.begins_with("draw/"):
		var at := gear.player.get_animation(key).get_marker_time(&"grip")
		roll = PI * .5 * (1. - smoothstep(at + .07, at + .39, gear.player.current_animation_position))
	var blade := Basis(axis.cross(edge), axis, edge) * Basis(Vector3.UP, roll)
	var goal := Transform3D(blade, palm.origin)
	# Используем разметку выноса оружия как траекторию цели, не вращаем кости.
	var t := gear.player.current_animation_position
	for row: Array in Gear._clearance["horst"].get(key, []):
		var amount := smoothstep(row[1], row[2], t) * (1. - smoothstep(row[3], row[4], t))
		var v := Vector3(row[5], row[6], row[7])
		var pivot := Gear.Pose.point(sk, row[0])
		goal = goal.translated(-pivot).rotated(v.normalized(), v.length() * amount).translated(pivot)
	# Обе ладони задают локальные смещения запястий относительно рукояти.
	var sockets: Array[Transform3D] = []
	for i: int in 2:
		var wrist := sk.get_bone_global_pose(sk.find_bone(SIDES[i] + "Hand"))
		var socket := palm if i == 0 else support
		sockets.append(socket.affine_inverse() * wrist)
	var chest := Gear.Pose.point(sk, "Chest")
	# Защищаем корпус при переводе одноручной записи на двуручный хват.
	goal.origin.x = clampf(goal.origin.x, chest.x - .21, chest.x + .21)
	goal.origin.y = clampf(goal.origin.y, chest.y - .28, chest.y + .17)
	goal.origin.z = clampf(goal.origin.z, chest.z + .40, chest.z + .53)
	if goal.basis.y.z < .25:
		var forward := Vector3(goal.basis.y.x, goal.basis.y.y, .25).normalized()
		goal.basis = Basis(Quaternion(goal.basis.y, forward)) * goal.basis
	if gear.aiming and key.ends_with("melee_attack_horizontal"):
		var take := gear.player.get_animation(key)
		var peak := take.get_marker_time(&"contact") if take.has_marker(&"contact") else take.length * .4
		var at := t - peak
		var weight := 1. - smoothstep(.065, .32, absf(at))
		var aim := sk.to_local(gear.aim_world)
		var center := chest.lerp(aim, .45)
		var sweep := Vector3.RIGHT * .34 * tanh(at * 15.)
		goal.origin = goal.origin.lerp(center + sweep * .28, weight)
		var direction := goal.origin.direction_to(aim + sweep)
		var turn := Quaternion.IDENTITY.slerp(Quaternion(goal.basis.y, direction), weight)
		goal.basis = Basis(turn) * goal.basis
		var tangent := Vector3.RIGHT.slide(goal.basis.y).normalized()
		if tangent.is_zero_approx():
			tangent = goal.basis.z
		var plane := Basis(goal.basis.y.cross(tangent), goal.basis.y, tangent)
		goal.basis = goal.basis.slerp(plane, weight)
	var elbows: Array[Vector3] = []
	for i: int in 2:
		var side: String = SIDES[i]
		var shoulder := Gear.Pose.point(sk, side + "UpperArm")
		var elbow := Gear.Pose.point(sk, side + "LowerArm")
		var outward := Vector3(-.24 if i == 0 else .24, -.25, -.14)
		var pole := shoulder + outward
		elbows.append(pole)
		# Обе ладони внутри рукояти, поддерживающая у навершия.
		var socket := goal.translated_local(Vector3.DOWN * (.118 if i == 1 else .005))
		var across := goal.basis.y
		var along := (socket.origin - pole).slide(across).normalized()
		if along.is_zero_approx():
			along = goal.basis.z
		along = along.rotated(across, -.28 if i == 0 else .28)
		socket.basis = Basis(across.cross(along), across, along)
		sockets[i] = goal.affine_inverse() * socket * sockets[i]
		var reach := shoulder.distance_to(elbow) + elbow.distance_to(Gear.Pose.point(sk, side + "Hand"))
		var offset := goal * sockets[i].origin - shoulder
		goal.origin += offset.limit_length(reach * .995) - offset
	gear.main.transform = goal.scaled_local(Vector3.ONE * gear.item_scale)
	for i: int in 2:
		targets[i].global_transform = sk.global_transform * goal * sockets[i]
		poles[i].global_position = sk.to_global(elbows[i])


func _feet(sk: Skeleton3D) -> void:
	for i: int in 2:
		var side: String = SIDES[i]
		var foot := sk.find_bone(side + "Foot")
		var pose := sk.get_bone_global_pose(foot)
		var ground := sk.get_bone_global_rest(foot).origin.y
		var goal := sk.global_transform * pose
		if locks.has(i) and (pose.origin.y > ground + .085 or locks[i].origin.distance_to(goal.origin) > .26):
			locks.erase(i)
		if not locks.has(i) and pose.origin.y < ground + .035:
			goal.origin = sk.to_global(Vector3(pose.origin.x, ground, pose.origin.z))
			locks[i] = goal
		targets[i + 2].global_transform = locks.get(i, goal)
		poles[i + 2].global_position = sk.to_global(Gear.Pose.point(sk, side + "LowerLeg") + Vector3.MODEL_FRONT * .30)
