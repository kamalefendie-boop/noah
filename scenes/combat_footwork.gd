extends SkeletonModifier3D
## Два шага со сменой опоры. Координаты опоры фиксируем до того, как
## CombatMotion начнёт сдвигать и поворачивать узел бойца к цели.
const Pose = preload("res://scenes/cast_pose.gd")

class Leg:
	var thigh: int
	var shin: int
	var foot: int
	var toe: int
	var base: Transform3D
	var landing: Transform3D
	var recovery: Transform3D
	var arrival: Transform3D
	var target: Transform3D
	var toe_rotation: Quaternion
	var guard_toe: Quaternion
	var pole: Vector3
	var upper: float
	var lower: float

	func _init(sk: Skeleton3D, side: String) -> void:
		thigh = sk.find_bone(side + "UpperLeg")
		shin = sk.find_bone(side + "LowerLeg")
		foot = sk.find_bone(side + "Foot")
		toe = sk.find_bone(side + "Toes")
		# Силуэты для воспоминаний собираются вне дерева сцены.
		var frame := sk.global_transform if sk.is_inside_tree() else Transform3D.IDENTITY
		base = frame * sk.get_bone_global_pose(foot)
		arrival = base
		landing = base
		recovery = base
		toe_rotation = sk.get_bone_pose_rotation(toe)
		var a: Vector3 = sk.get_bone_global_pose(thigh).origin
		var b: Vector3 = sk.get_bone_global_pose(shin).origin
		var c: Vector3 = sk.get_bone_global_pose(foot).origin
		upper = a.distance_to(b)
		lower = b.distance_to(c)
		var forward: Vector3 = sk.get_bone_global_pose(toe).origin - c
		forward.y = 0.0
		pole = frame.basis * forward.normalized()

	func step(sk: Skeleton3D, progress: float, release: float) -> void:
		var t: float = smoothstep(.075, .925, progress)
		target = base.interpolate_with(landing, t)
		var lift: float = minf(0.096, base.origin.distance_to(landing.origin) * 0.38)
		target.origin.y += lift * pow(sin(PI * clampf(progress, 0., 1.)), 2.)
		target = sk.global_transform.affine_inverse() * target
		if release > 0.0:
			target = target.interpolate_with(sk.get_bone_global_pose(foot), release)
		sk.set_bone_pose_rotation(toe, toe_rotation.slerp(sk.get_bone_pose_rotation(toe), release))

	func solve(sk: Skeleton3D) -> void:
		var a: Vector3 = sk.get_bone_global_pose(thigh).origin
		var axis: Vector3 = a.direction_to(target.origin)
		var d: float = maxf(0.001, a.distance_to(target.origin))
		var along: float = (upper * upper + d * d - lower * lower) / (2.0 * d)
		var bend: float = sqrt(maxf(0.0, upper * upper - along * along))
		var knee: Vector3 = a + axis * along + (sk.global_basis.inverse() * pole).slide(axis).normalized() * bend
		var old: Vector3 = sk.get_bone_global_pose(shin).origin
		Pose.turn(sk, thigh, Quaternion(a.direction_to(old), a.direction_to(knee)))
		var b: Vector3 = sk.get_bone_global_pose(shin).origin
		var c: Vector3 = sk.get_bone_global_pose(foot).origin
		Pose.turn(sk, shin, Quaternion(b.direction_to(c), b.direction_to(target.origin)))
		var local: Basis = sk.get_bone_global_pose(shin).basis.inverse() * target.basis
		sk.set_bone_pose_rotation(foot, local.get_rotation_quaternion())


var legs: Array[Leg] = []
var player: AnimationPlayer
var action: String
var first: int
var hips: int
var home: Vector3
var pivot: Vector3
var phase: float
var planned: bool
var withdrawing: bool
var pole_offset: Vector3
var pole_advance: float
var pole_action: bool
var far: bool
var pole_turn: float
var from_walk: bool
var displayed: Array[Transform3D] = []
var pivoting := false
var rotation_steps := 0
var rest_height := 0.
var start_height := 0.
var last_height := 0.


## Мягкие края записанного удара. Входим из текущей фазы стойки, а
## возвращаться начинаем ещё до конца клипа. Попадание остаётся исходным.
var _bones: Array[int] = []
var _entry: Array[Quaternion] = []
var _rest: Array[Quaternion] = []
var _from: Vector3
var _to: Vector3
var _lead := 0.
var _tail := 0.
var _rate := 1.
var _knife_return := false


func attack_blend(sk: Skeleton3D, rate: float, impact: float, seconds: float, shot: bool) -> bool:
	var guard: String = player.get_meta(&"guard_key","")
	if guard.is_empty() or not player.has_animation(guard):
		return false
	var idle := player.get_animation(guard)
	_bones.clear()
	_entry.clear()
	_rest.clear()
	var joints := ["Hips","Spine","Chest","UpperChest","Neck","Head",
			"LeftShoulder","LeftUpperArm","LeftLowerArm","LeftHand",
			"RightShoulder","RightUpperArm","RightLowerArm","RightHand"]
	# У прямого укола входом управляет только этот модификатор. Опора
	# фиксирует стопы, но не поворот бедра вокруг собственной оси.
	if action.get_file() == "stabbing":
		joints.append_array(["LeftUpperLeg","RightUpperLeg"])
	for name_id: String in joints:
		var idx := sk.find_bone(name_id)
		var track := idle.find_track(NodePath("%GeneralSkeleton:" + name_id), Animation.TYPE_ROTATION_3D)
		if idx < 0 or track < 0:
			continue
		_bones.append(idx)
		_entry.append(sk.get_bone_pose_rotation(idx))
		_rest.append(idle.rotation_track_interpolate(track,0.).normalized())
	_from = sk.get_bone_pose_position(hips)
	_to = NoahFigure.bone_pose_at(idle, sk, hips, 0.).origin
	_rate = rate
	_lead = minf(impact * .72, .52 if shot else .40)
	_knife_return = action.get_file() in ["knife_cut", "knife_thrust"]
	_tail = minf((seconds - impact)*.68, .40 if _knife_return else .32)
	return _lead > 0.


func _blend_pose(sk: Skeleton3D, key: String) -> void:
	if _lead <= 0. or (key != "" and key != action and key != player.get_meta(&"guard_key","")):
		return
	var t := player.current_animation_position
	var entering := key == action and t < _lead * _rate
	# Кисти после укола проходят длинную дугу. Завершаем её до смены
	# клипа и отпускаем фиксацию, когда AnimationPlayer уже в стойке.
	var recovery := .96 if _knife_return else .86
	var finish := .0 if _knife_return else -.05
	var amount: float
	if entering:
		amount = 1. - smoothstep(0., _lead, t/_rate)
	elif key == action or key.is_empty():
		var left := (player.current_animation_length - t)/_rate if key == action else 0.
		amount = recovery * (1.-smoothstep(finish, _tail, left))
	else:
		# Остаток перехода уже смешивает AnimationPlayer.
		amount = recovery * (1.-smoothstep(finish, _tail, 0.)) * (1.-smoothstep(.0,.32 if _knife_return else .24,t))
	if amount <= .0001:
		return
	var angles := _entry if entering else _rest
	for i: int in _bones.size():
		var bone := _bones[i]
		var current := sk.get_bone_pose_rotation(bone)
		sk.set_bone_pose_rotation(bone, current.slerp(angles[i],amount))
	sk.set_bone_pose_position(hips,sk.get_bone_pose_position(hips).lerp(_from if entering else _to, amount))


func plant(sk: Skeleton3D, mixer: AnimationPlayer, key: String, origin: Vector3) -> void:
	_lead = 0.
	hips = sk.find_bone("Hips")
	start_height = last_height if active and last_height > .0 and home.distance_to(sk.global_position)<.02 else sk.get_bone_global_pose(hips).origin.y
	legs = [Leg.new(sk, "Left"), Leg.new(sk, "Right")]
	# Во время ответа на удар AnimationPlayer хранит позу реакции
	# без поправки стоп. Берём последнюю видимую опору, иначе ноги
	# на первом кадре контратаки перескакивают в позу из записи.
	if active and not planned and not pole_action and displayed.size() == 2 and home.distance_to(sk.global_position) < .02:
		for i: int in 2:
			var leg := legs[i]
			leg.base = displayed[i]
			leg.landing = leg.base
			leg.arrival = leg.base
			leg.recovery = leg.base
	displayed.clear()
	player = mixer
	pivoting = false
	var guard: String = mixer.get_meta(&"guard_key", "")
	rest_height = NoahFigure.bone_pose_at(mixer.get_animation(guard), sk, hips, 0.).origin.y if guard != "" else 0.
	if key.begins_with("draw/"):
		var idle := mixer.get_animation(guard)
		for leg: Leg in legs:
			leg.landing = sk.global_transform * NoahFigure.bone_pose_at(idle, sk, leg.foot, 0.)
			var toe := NoahFigure.bone_pose_at(idle, sk, leg.toe, 0.)
			leg.guard_toe = (leg.landing.basis.inverse() * sk.global_basis * toe.basis).get_rotation_quaternion()
	action = key
	home = sk.global_position
	pivot = origin
	pole_action = false
	from_walk = false
	planned = false
	withdrawing = false
	phase = 0.0
	first = 0
	active = true


## Перенос опоры заканчивается ещё во время доставания. В конце записи
## AnimationPlayer на один кадр очищает имя, но не позу.
func _draw_step(sk: Skeleton3D, key: String) -> void:
	var phase_draw := player.current_animation_position / player.current_animation_length if key == action else 1.
	for i: int in 2:
		var leg := legs[i]
		var t := clampf((phase_draw - .035 - i * .46) / .425, 0., 1.)
		leg.step(sk, t, 0.)
		var toe_axis := sk.get_bone_rest(leg.toe).origin
		leg.pole = (sk.global_basis * leg.target.basis * toe_axis).slide(Vector3.UP).normalized()
		sk.set_bone_pose_rotation(leg.toe, leg.toe_rotation.slerp(leg.guard_toe, smoothstep(0.,1.,t)))
	support(sk, hips, legs)
	last_height = sk.get_bone_global_pose(hips).origin.y
	displayed.clear()
	for leg: Leg in legs:
		displayed.append(sk.global_transform * sk.get_bone_global_pose(leg.foot))


func begin_pivot(sk: Skeleton3D, angle: float) -> void:
	pivoting = true
	rotation_steps = ceili(absf(angle)/(PI*.51))
	first = 0 if angle > 0. else 1
	var guard := player.get_animation(action)
	for leg: Leg in legs:
		var rest := sk.global_transform * NoahFigure.bone_pose_at(guard, sk, leg.foot, 0.)
		leg.arrival = leg.base
		var half := Basis(Vector3.UP, angle*.5)
		leg.recovery = Transform3D(half*rest.basis, pivot + half*(rest.origin-pivot))
		var end := Basis(Vector3.UP, angle)
		leg.landing = Transform3D(end*rest.basis, pivot + end*(rest.origin-pivot))


func _pivot_step(sk: Skeleton3D) -> void:
	var progress := minf(1., phase/.93)*rotation_steps
	var second := rotation_steps == 2 and progress >= 1.
	for i: int in 2:
		var leg := legs[i]
		var t := smoothstep(0., .48, progress - (1. if second else 0.) - (.52 if i != first else 0.))
		var a := leg.recovery if second else leg.arrival
		var b := leg.recovery if rotation_steps == 2 and not second else leg.landing
		var foot := a.interpolate_with(b, t)
		foot.origin.y += sin(PI*t)*minf(.065, a.origin.distance_to(b.origin)*.26)
		leg.target = sk.global_transform.affine_inverse()*foot
		var toe := sk.get_bone_rest(leg.toe).origin
		leg.pole = (foot.basis*toe).slide(Vector3.UP).normalized()
	support(sk, hips, legs)


## У Human Melee свой шаг. Для дальней цели переносим переднюю
## стопу при подъёме колена, на возврате первой отступает задняя.
func pole_step(offset: Vector3, advance: float, progress: float, extending: bool, turn: float) -> void:
	pole_action = true
	far = extending
	pole_turn = turn
	pole_offset = offset
	pole_advance = advance
	phase = progress


func _extend_step(sk: Skeleton3D) -> void:
	# В переносе Human Melee пятка тянется вперёд ещё до приземления
	# передней стопы. Передаём вес только после её касания земли.
	var planted := smoothstep(.30, .365, phase) * (1. - smoothstep(.55, .61, phase))
	var shift := smoothstep(.28, .365, phase) * (1. - smoothstep(.47, .605, phase))
	var inverse := sk.global_transform.affine_inverse()
	if not planned:
		# Заранее берём точки из клипа. Последний кадр перед касанием
		# при 30 и 60 Гц бывает разным, поэтому он не годится как опора.
		var clip := player.get_animation(action)
		var guard := player.get_animation("fight/" + WorldView.Motion.POLE_GUARD)
		# В начале замаха корпус ещё разворачивается к противнику.
		var start := Transform3D(Basis(Vector3.UP, pole_turn) * sk.global_basis, home)
		for leg: Leg in legs:
			leg.recovery = start * NoahFigure.bone_pose_at(guard, sk, leg.foot, 0.)
		if far:
			var front := legs[0]
			front.landing = start * NoahFigure.bone_pose_at(clip, sk, front.foot, clip.length * .30)
			front.landing.origin += pole_offset * .55
			front.landing.origin.y = front.recovery.origin.y
		planned = true
	if far:
		# При атаке с правой ноги не уводим таз за уже вынесенную
		# опору при подготовке выпада. К моменту укола поправка снята.
		var offset := (legs[1].base.origin - home).dot(sk.global_basis.z)
		var preload_step := smoothstep(.075, .17, phase) * (1. - smoothstep(.19, .26, phase))
		var drive := minf(.115, pole_offset.length() * .25) * preload_step
		if from_walk:
			var weight := smoothstep(.015, .11, phase) * (1. - smoothstep(.15, .29, phase))
			drive = maxf(drive, clampf(offset + .05, 0., .32) * weight)
		var root := sk.get_bone_global_pose(hips)
		root.origin.z += drive
		sk.set_bone_global_pose(hips, root)
		planted = smoothstep(.247, .35, phase) * (1. - smoothstep(.55, .61, phase))
		shift = 1. - smoothstep(.47, .605, phase)
	for i: int in 2:
		var leg := legs[i]
		leg.target = sk.get_bone_global_pose(leg.foot)
		var local := sk.global_basis.inverse() * pole_offset
		if i == 0:
			var land := smoothstep(.156, .274, phase)
			var back := smoothstep(.60, .85, phase)
			if far:
				# Передняя стопа встречает вес до выпрямления заднего
				# колена. Возвращаемся в стойку, даже начав удар с ходу.
				land = smoothstep(.095, .24, phase)
				back = smoothstep(.625, .835, phase)
				var step := leg.arrival.interpolate_with(leg.landing, land)
				step.origin.y += .16 * sin(PI * land)
				step = step.interpolate_with(leg.recovery, back)
				step.origin.y += .07 * sin(PI * back)
				leg.target = inverse * step
				continue
			leg.target.origin += local * (land - back - pole_advance)
			leg.target.origin.y += .052 * sin(PI * back)
			if phase < .18:
				var start := sk.global_transform.affine_inverse() * leg.arrival
				var height := lerpf(start.origin.y, leg.target.origin.y, smoothstep(0., .18, phase))
				leg.target = start.interpolate_with(leg.target, smoothstep(.042, .18, phase))
				leg.target.origin.y = height
			leg.target = leg.target.interpolate_with(inverse * leg.recovery, back)
			# В исходнике пятка ещё в воздухе в момент фиксации.
			# Опускаем её до высоты стойки до отрыва второй ноги.
			var grounded := smoothstep(.15,.295,phase) * (1.-smoothstep(.63,.85,phase))
			leg.target.origin.y = lerpf(leg.target.origin.y, (inverse * leg.recovery).origin.y, grounded)
			leg.target.origin.y = minf(leg.target.origin.y, (inverse * leg.recovery).origin.y + .105)
			if phase < .30 or phase > .625:
				leg.landing = sk.global_transform * leg.target
			else:
				leg.target = sk.global_transform.affine_inverse() * leg.landing
		else:
			leg.target.origin += local * (shift - pole_advance)
			leg.target.origin.y += minf(.07, pole_offset.length() * .18) * sin(PI * shift)
			var rest := sk.global_transform.affine_inverse() * leg.base
			# Задняя нога приходит в стойку, пока передняя ещё нагружена.
			rest = rest.interpolate_with(inverse * leg.recovery, smoothstep(.38, .56, phase))
			leg.target = rest.interpolate_with(leg.target, planted)
			leg.target.origin.y = minf(leg.target.origin.y, rest.origin.y + .095)
			if far:
				# На возврате задняя стопа встречает вес на полушаге.
				# Последний подшаг делаем, когда передняя нога уже на месте.
				var half := smoothstep(.47, .605, phase) * (1. - smoothstep(.85, .99, phase))
				leg.target.origin += local * .50 * half
				if phase > .85:
					leg.target.origin.y += minf(.065, local.length()*.18) * sin(PI*half)
	support(sk, hips, legs)


func stride(offset: Vector3, turn: float, progress: float) -> void:
	if progress < phase and not withdrawing:
		withdraw()
	phase = progress
	if planned:
		return
	planned = true
	var yaw: Basis = Basis(Vector3.UP, turn)
	# Первой подбираем отстающую ногу. Во время выпада переносим вес
	# на неё и только потом выносим вторую. На отходе порядок обратный.
	var span: Vector3 = yaw * (legs[0].base.origin - legs[1].base.origin)
	first = 0 if span.dot(offset) < 0.0 else 1
	for i: int in 2:
		var leg: Leg = legs[i]
		var advance: Vector3 = offset
		if i != first and absf(turn) < 0.08:
			advance *= smoothstep(0.20, 0.50, offset.length())
		leg.landing.origin = pivot + yaw * (leg.base.origin - pivot) + advance
		leg.landing.basis = yaw * leg.base.basis
		leg.recovery = leg.landing
		leg.recovery.origin -= advance


func withdraw() -> void:
	if pole_action:
		# Пока проигрыватель смешивает конец выпада со стойкой,
		# удерживаем уже поставленные стопы на точках возврата.
		pole_action = false
		from_walk = false
		phase = 0.
		for leg: Leg in legs:
			leg.landing = leg.recovery
	withdrawing = true
	for leg: Leg in legs:
		leg.base = leg.recovery


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if legs.is_empty() or not is_instance_valid(player):
		return
	if pivoting:
		_pivot_step(sk)
		return
	# В записях исходные стойки ниже и шире. Убираем разницу высот,
	# сохраняя перенос веса. Досягаемость ног проверяется в support().
	var release: float = 0.0
	var key: String = player.current_animation
	_blend_pose(sk, key)
	if rest_height > .0 and (key == action or key.is_empty() or key == player.get_meta(&"guard_key", "")):
		var root := sk.get_bone_global_pose(hips)
		var sink := rest_height-root.origin.y
		var height := rest_height - .067*tanh(sink*7.5)
		var elapsed := player.current_animation_position / maxf(.01, absf(player.get_playing_speed()))
		if key.is_empty():
			# В последний кадр AnimationPlayer уже очистил имя, но скелет
			# ещё в позе клипа. Иначе на один кадр возвращается низкий таз.
			root.origin.y = height
		elif key == action:
			root.origin.y = lerpf(start_height, height, smoothstep(0., .14, elapsed))
		else:
			root.origin.y = lerpf(height, root.origin.y, smoothstep(.1, .24, elapsed))
		sk.set_bone_global_pose(hips, root)
	if action.begins_with("draw/"):
		if key != action and key != "" and (key != player.get_meta(&"guard_key", "") or player.current_animation_position >= .48):
			active = false
			return
		_draw_step(sk, key)
		return
	if pole_action:
		if key == action:
			_extend_step(sk)
			last_height = sk.get_bone_global_pose(hips).origin.y
		else:
			active = false
		return
	if key != action:
		if key != "" and key != "idle" and not key.ends_with("idle") and not key.ends_with("idle_01"):
			active = false
			return
		phase = 0.0
		if key != "":
			release = smoothstep(0.0 if from_walk else 0.25, 0.39, player.current_animation_position)
		if release >= 1.0 or sk.global_position.distance_to(home) > 0.1:
			active = false
			return
	for i: int in 2:
		var t: float = phase if i == first else phase - 0.52
		var leg := legs[i]
		var weight := release
		if from_walk and key != action:
			weight = smoothstep(.5*i, .5*i+.5, release)
		leg.step(sk, t / 0.48, weight)
		if from_walk:
			if key == action:
				var settle := smoothstep(0., .115, player.current_animation_position)
				leg.target = (sk.global_transform.affine_inverse() * leg.arrival).interpolate_with(leg.target, settle)
			else:
				leg.target.origin.y += .065 * sin(PI * weight)
	support(sk, hips, legs)
	last_height = sk.get_bone_global_pose(hips).origin.y
	if not planned:
		displayed.clear()
		for leg: Leg in legs:
			displayed.append(sk.global_transform * sk.get_bone_global_pose(leg.foot))


static func support(sk: Skeleton3D, pelvis: int, pair: Array[Leg]) -> void:
	# При широком шаге чуть опускаем таз до пересечения сфер досягаемости.
	# Длины костей и масштаб скелета остаются авторскими.
	var drop: float = 0.0
	for leg: Leg in pair:
		var delta: Vector3 = sk.get_bone_global_pose(leg.thigh).origin - leg.target.origin
		var reach: float = leg.upper + leg.lower - 0.001
		var height: float = sqrt(maxf(0.0, reach * reach - delta.x * delta.x - delta.z * delta.z))
		drop = maxf(drop, delta.y - height)
	if drop > 0.0:
		var pose: Transform3D = sk.get_bone_global_pose(pelvis)
		pose.origin.y -= minf(drop, 0.17)
		sk.set_bone_global_pose(pelvis, pose)
	for leg: Leg in pair:
		leg.solve(sk)
