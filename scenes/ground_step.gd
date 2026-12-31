extends SkeletonModifier3D
## При переносе веса стопа остаётся в точке касания в мире. Пока она
## в воздухе, высоту подъёма и разворот задаёт запись движения.
const Feet = preload("res://scenes/combat_footwork.gd")
const GAITS := ["walk", "run", "sneak", "carry"]
const STOP_TIME := .36
const KNEE_RATE := deg_to_rad(1080.)
var player: AnimationPlayer
var legs: Array[Feet.Leg] = []
var previous: Array[Transform3D] = []
var planted: Array[bool] = [false, false]
var pelvis: int
var gait := ""
var last_root: Vector3
var stopping := ""
var first := 0
var cycle := 0.
var lead := 0.
var started := false
var contacts: Array[Transform3D] = []
var samples: Dictionary = {}
var lift_at: Array[float] = [0., 0.]
var last_phase := 0.
var double_support := false
var _transfer: Transform3D
var _transfer_phase := 0.
var _swing := -1
var _knee_angle: Array[float] = [-1., -1.]
var _step_seconds := 0.
var _hip_height := -1.
var _stop_at := 0.
var _hip_delta := 0.
var _landing_yaw := 0.
var _course := Vector3.BACK
var _corner := 0.
var _arm_delta := 0.
var _arm_time := 0.
var _swing_pose: Dictionary[int, Quaternion] = {}


func install(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	name = "GroundStep"
	player = mixer
	pelvis = sk.find_bone("Hips")
	legs = [Feet.Leg.new(sk, "Left"), Feet.Leg.new(sk, "Right")]
	sk.add_child(self)
	reset()


func reset() -> void:
	active = false
	previous.clear()
	_swing = -1
	gait = ""
	stopping = ""
	planted = [false, false]
	_knee_angle.fill(-1.)
	_hip_height = -1.
	_hip_delta = 0.
	_landing_yaw = 0.
	_corner = 0.
	_swing_pose.clear()


func move(clip: String, speed: float, stride: float, delta_pos: Vector3) -> void:
	var sk := get_skeleton()
	_step_seconds = clampf(delta_pos.length() / maxf(speed, .001), 0., .10)
	# При смене курса корпус ещё доворачивается. Ставим свободную
	# стопу по ходу пути, иначе к концу шага её уносит далеко вбок.
	var heading := sk.global_basis.inverse() * delta_pos
	var along := Vector3.BACK
	if clip == "walk":
		if not heading.slide(Vector3.UP).is_zero_approx():
			along = heading.slide(Vector3.UP).normalized()
		_corner = maxf(_corner - _step_seconds * 4., 1. - smoothstep(.05, .97, along.z))
		# Точка приземления не должна перескакивать через тело за кадр.
		var goal := along * (1. - .6 * _corner)
		_course = _course.move_toward(goal, 13. * _step_seconds) if gait == clip else goal
	else:
		_corner = 0.
	var turn := clampf(atan2(heading.x, heading.z), -.95, .95)
	_landing_yaw = move_toward(_landing_yaw, turn, 14. * _step_seconds)
	var anim := player.get_animation(clip)
	if gait != clip or player.current_animation != clip:
		var continuing := player.current_animation in GAITS and gait != ""
		_swing_pose.clear()
		if continuing and clip in ["walk", "run"] and gait in ["walk", "run"]:
			# Переносим фазу по стопе. Мах руки у двух записей может
			# оказаться в другой фазе, особенно у короткорукого бойца.
			for side: String in ["Left", "Right"]:
				for part: String in ["UpperArm", "LowerArm"]:
					var joint := sk.find_bone(side + part)
					if joint >= 0:
						_swing_pose[joint] = sk.get_bone_global_pose(joint).basis.get_rotation_quaternion()
			_arm_time = 0.
		var phase := player.current_animation_position / player.current_animation_length if continuing else 0.
		_swing = -1
		if continuing and previous.size() == 2:
			# Сопоставляем опору по стопе, а не по проценту длины разных клипов.
			var progress := fposmod(phase - lead, 1.)
			var side := .5 if progress >= .5 else 0.
			var next_lead := .30 if clip == "run" else .23
			var from_span := .26 if gait == "run" else .5
			var to_span := .26 if clip == "run" else .5
			var at := (progress - side) / from_span
			phase = fposmod(next_lead + side + minf(at * to_span, .49), 1.)
			_transfer_phase = phase
			_swing = 1 if side == 0. else 0
			var prior := previous[_swing]
			prior.origin += delta_pos
			_transfer = sk.global_transform.affine_inverse() * prior
		if not continuing:
			if _hip_height < 0.:
				_hip_height = sk.get_bone_global_pose(pelvis).origin.y
			if previous.is_empty():
				for leg: Feet.Leg in legs:
					var pose := sk.global_transform * sk.get_bone_global_pose(leg.foot)
					pose.origin -= delta_pos
					previous.append(pose)
			planted = [false, false]
			# Из широкой стойки сначала подбираем отстающую ногу.
			var left := sk.to_local(previous[0].origin).dot(along)
			var right := sk.to_local(previous[1].origin).dot(along)
			phase = (.23 if left >= right else .73) + clampf(.23 - maxf(left, right) * .5, .07, .23)
			started = true
		gait = clip
		last_phase = phase
		stopping = ""
		last_root = sk.global_position
		active = true
		cycle = stride * anim.length
		lead = .30 if clip == "run" else .23
		if started:
			for i: int in 2:
				lift_at[i] = fposmod(phase - lead + .5*i, 1.)
		if not samples.has(clip):
			var flat: Array[Transform3D] = []
			for i: int in 2:
				var at := fposmod(lead + (.12 if clip == "run" else .25) + .5*i, 1.)
				var foot := NoahFigure.bone_pose_at(anim, sk, legs[i].foot, at*anim.length)
				# У разных записей середина переноса веса сдвинута по фазе.
				# Центрируем след под тазом, иначе ногу тянет вперёд до упора.
				var hip := NoahFigure.bone_pose_at(anim, sk, pelvis, at*anim.length)
				foot.origin.z = hip.origin.z
				foot.origin.x = clampf(foot.origin.x, -.14, .14)
				flat.append(foot)
			samples[clip] = flat
		contacts = samples[clip]
		# speed_scale ускоряет и смешивание, поэтому отсчитываем вход
		# в походку в секундах реального времени.
		player.play(clip, .14 * clampf(speed / maxf(.01, stride), 1., 5.))
		if phase > 0.:
			player.seek(phase * anim.length)
	player.speed_scale = 1. if stride <= 0. else clampf(speed / stride, 0., NoahFigure.ANIM_MAX_SPEED)
	if _corner > 0. and not started:
		# На крутом повороте делаем шаг короче. Как только старая
		# опора остаётся сзади, свободная нога должна прийти раньше.
		for i: int in 2:
			if planted[i]:
				var behind := -sk.to_local(legs[i].base.origin).dot(along)
				var boost := _corner * smoothstep(-.27, .12, behind)
				player.speed_scale = minf(NoahFigure.ANIM_MAX_SPEED, player.speed_scale * (1. + 1.7 * boost))
	# seek и очередной advance могут оба вызвать модификатор за шаг.
	_arm_delta = _step_seconds
	_hip_delta = _step_seconds


func _carry_swing(sk: Skeleton3D) -> void:
	if _swing_pose.is_empty():
		return
	var elapsed := _arm_delta
	_arm_delta = 0.
	_arm_time += elapsed
	if _arm_time >= .16:
		_swing_pose.clear()
		return
	var limit := elapsed * deg_to_rad(lerpf(390., 1080., smoothstep(.04, .16, _arm_time)))
	for joint: int in _swing_pose:
		var prev := _swing_pose[joint]
		# Учитываем суммарный поворот корпуса, плеча и локтя в скелете.
		var pose := sk.get_bone_global_pose(joint).basis.get_rotation_quaternion()
		var angle := prev.angle_to(pose)
		if angle > maxf(.0001, limit):
			var goal := prev.slerp(pose, limit / angle).normalized()
			Feet.Pose.turn(sk, joint, goal * pose.inverse())
			pose = goal
		_swing_pose[joint] = pose


func _walk(sk: Skeleton3D) -> void:
	_carry_swing(sk)
	var phase := player.current_animation_position / player.current_animation_length
	var running := gait == "run"
	var span := .26 if running else .5
	# Ближайший к касанию кадр принадлежит обеим ногам. Иначе при
	# 30 Гц одна уже уходит, пока другая ещё заканчивает шаг.
	var half_frame := 0. if running else clampf(wrapf(phase-last_phase, -.5, .5), 0., .18) * .5
	last_phase = phase
	double_support = false
	# seek() округляет время. Отрицательная погрешность в начале
	# перехода не должна считаться уже пройденным полным циклом.
	var mix := smoothstep(0., .35, wrapf(phase - _transfer_phase, -.25, .75))
	if mix >= 1.:
		_swing = -1
	for i: int in 2:
		var leg := legs[i]
		var time := fposmod(phase - lead + .5*i + half_frame, 1.) - half_frame
		var raw := sk.get_bone_global_pose(leg.foot)
		var inverse := sk.global_transform.affine_inverse()
		if time < span:
			if not planted[i]:
				leg.base = previous[i] if started else sk.global_transform * _landing(sk, i, time, span)
			planted[i] = true
			leg.target = inverse * leg.base
		else:
			if started or planted[i]:
				if not started:
					lift_at[i] = time if not running else span
					double_support = not running
				leg.base = previous[i]
			planted[i] = false
			# Дуга переноса от фактического отрыва до расчётной точки
			# следующего шага. Сохраняем подъём и перекат из записи.
			var t := smoothstep(lift_at[i], 1., time)
			var target := (inverse * leg.base).interpolate_with(_at(i, time - 1., span), t)
			var weight := sin(PI * t)
			if running:
				# После отрыва бегун обгоняет последнюю опору. Не тянем
				# стопу к старому следу всю фазу полёта. Середина — из клипа.
				var leaving := smoothstep(lift_at[i], lift_at[i] + .21, time)
				var approaching := smoothstep(.78, 1., time)
				target.origin = target.origin.lerp(raw.origin, leaving * (1. - approaching))
			leg.target = target.interpolate_with(raw, .26 * weight)
			leg.target.origin.y = lerpf(target.origin.y, maxf(raw.origin.y, target.origin.y + .065), weight)
			leg.target.basis = target.basis.slerp(raw.basis, weight)
			if i == _swing:
				# Не тянем поднятую стопу обратно к месту отрыва прошлого шага.
				leg.target = _transfer.interpolate_with(leg.target, maxf(mix, smoothstep(.88,1.,time)))
		leg.pole = sk.global_basis * Vector3(leg.target.origin.x * .6, 0., 1.)
	started = false


func _at(index: int, time: float, span: float) -> Transform3D:
	var flat := contacts[index]
	# На бегу есть фаза полёта, обе стопы следуют повороту корпуса.
	if gait != "walk":
		flat.origin.z += cycle * (span * .5 - time)
		return flat.rotated(Vector3.UP, _landing_yaw)
	flat = flat.rotated(Vector3.UP, _landing_yaw)
	flat.origin += _course * cycle * (span * .5 - time)
	return flat


## На редком кадре касание округляется до ближайшей фазы, иногда
## ещё до нуля. Не выносим стопу дальше, чем достанет нога.
## Поправляем только новый след, стоящая нога остаётся на месте.
func _landing(sk: Skeleton3D, i: int, time: float, span: float) -> Transform3D:
	var goal := _at(i, maxf(0., time), span)
	var leg := legs[i]
	var hip := sk.get_bone_global_pose(leg.thigh).origin
	var height := hip.y - sk.get_bone_global_pose(pelvis).origin.y + _hip_height
	var rise := maxf(0., height - goal.origin.y - _hip_delta)
	var reach := leg.upper + leg.lower - .002
	var radius := sqrt(maxf(.01, reach * reach - rise * rise))
	var across := (goal.origin - hip).slide(Vector3.UP)
	goal.origin += across.limit_length(radius) - across
	return goal


func _stop(sk: Skeleton3D, key: String) -> void:
	if stopping != key:
		stopping = key
		_stop_at = 0.
		double_support = false
		first = 1 if planted[0] else 0
		var anim := player.get_animation(key)
		for i: int in 2:
			var leg := legs[i]
			leg.base = previous[i]
			leg.landing = sk.global_transform * NoahFigure.bone_pose_at(anim, sk, leg.foot, STOP_TIME)
	var at := player.current_animation_position
	_hip_delta = maxf(0., at - _stop_at) / maxf(.01, absf(player.get_playing_speed()))
	_stop_at = at
	var progress := at / STOP_TIME
	if progress >= .5 and not double_support:
		progress = .5
		double_support = true
	for i: int in 2:
		var leg := legs[i]
		var t := smoothstep(0., .5, progress - (0. if i == first else .5))
		var goal := leg.base.interpolate_with(leg.landing, t)
		goal.origin.y += minf(.085, leg.base.origin.distance_to(leg.landing.origin)*.25) * sin(PI*t)
		leg.target = sk.global_transform.affine_inverse() * goal
		var foot := sk.get_bone_global_pose(leg.foot)
		leg.target = leg.target.interpolate_with(foot, smoothstep(1., 1.25, progress))
		var axis := sk.get_bone_global_pose(leg.thigh).origin.direction_to(foot.origin)
		var bend := sk.get_bone_global_pose(leg.shin).origin - sk.get_bone_global_pose(leg.thigh).origin
		leg.pole = sk.global_basis * Vector3.BACK.lerp(bend.slide(axis).normalized(), smoothstep(0., 1.2, progress))


func _process_modification() -> void:
	var sk := get_skeleton()
	var key := player.current_animation
	if previous.is_empty() or sk.global_position.distance_to(last_root) > .55:
		reset()
		return
	last_root = sk.global_position
	if key == gait:
		_walk(sk)
	elif (key == "idle" or key.ends_with("idle") or key.ends_with("idle_01") \
			or key == player.get_meta(&"guard_key", "")) and player.current_animation_position < STOP_TIME*1.25:
		_stop(sk, key)
	else:
		reset()
		return
	if key == gait:
		_soft_land(sk)
	else:
		# На торможении обе стопы переходят в стойку по очереди.
		# Возвращаем рост до решения ног, иначе за тазом потянутся пятки.
		var root := sk.get_bone_global_pose(pelvis)
		root.origin.y = _height(root.origin.y - Feet.support_drop(sk, legs))
		sk.set_bone_global_pose(pelvis, root)
		for leg: Feet.Leg in legs:
			leg.solve(sk)
	for i: int in 2:
		previous[i] = sk.global_transform * sk.get_bone_global_pose(legs[i].foot)


## При переходе между походками и стойкой помним последнюю видимую
## высоту. Повторный вызов модификатора в тот же момент не добавляет ход.
func _height(goal: float) -> float:
	if _hip_height < 0.:
		_hip_height = goal
	var rate := 1.35 if gait == "run" and stopping.is_empty() else 1.05
	_hip_height = move_toward(_hip_height, goal, rate * _hip_delta)
	_hip_delta = 0.
	return _hip_height


func _soft_land(sk: Skeleton3D) -> void:
	# Нога в воздухе не тянет таз вниз. До смены опоры плавно
	# закладываем запас для полного шага, не дожидаясь выпрямления колена.
	var drop := 0.
	var root := sk.get_bone_global_pose(pelvis)
	var support_limit := INF
	var stride := gait == "walk" or gait == "run"
	var phase := player.current_animation_position / player.current_animation_length
	for i: int in 2:
		var leg := legs[i]
		var hip := sk.get_bone_global_pose(leg.thigh).origin
		# На резком повороте задняя нога до отрыва может не достать
		# до следа всей подошвой. Разрешаем перекат вокруг того же носка.
		if planted[i] and _corner > 0. \
				and fposmod(phase - lead + .5*i, 1.) > .25:
			var lowest := _hip_height - 1.05 * _hip_delta
			var pivot := hip + Vector3.UP * (lowest - root.origin.y)
			var flat := leg.target
			_roll_heel(sk, leg, pivot)
			if pivot.distance_squared_to(leg.target.origin) > pivot.distance_squared_to(flat.origin):
				leg.target = flat
		var d := hip - leg.target.origin
		var reach := leg.upper + leg.lower - .002
		if stride and _knee_angle[i] > 0. and _step_seconds > 0. and planted[i]:
			reach = minf(reach, _span(leg, _knee_angle[i] - KNEE_RATE * _step_seconds))
		if gait == "run":
			# Смягчаем вход и выход из фазы опоры, включая полёт.
			# Прежний скачок таза в момент отрыва распрямлял оба колена.
			var u := wrapf(phase - lead + .5*i - .13, -.5, .5)
			var span := cycle * minf(.14, absf(u))
			var height := sqrt(maxf(0., reach*reach - span*span - d.x*d.x))
			var bias := 1. - smoothstep(.13, .34, absf(u))
			drop = maxf(drop, (hip.y - contacts[i].origin.y - height + .012) * bias)
		else:
			var turn := cos(TAU * (phase - lead))
			var span := cycle * (.18 + .073 * turn * turn)
			var limit := sqrt(maxf(0., reach*reach - span*span))
			drop = maxf(drop, hip.y - contacts[i].origin.y - limit)
		if planted[i] or double_support:
			var height := sqrt(maxf(0., reach*reach - d.x*d.x - d.z*d.z))
			drop = maxf(drop, d.y - height)
		if planted[i]:
			# Нельзя сглаживать ценой отрыва опорной стопы. Длину
			# проверяем по костям, без запаса на мягкий сгиб колена.
			var length := leg.upper + leg.lower - .001
			var available := sqrt(maxf(0., length * length - d.x*d.x - d.z*d.z))
			support_limit = minf(support_limit, root.origin.y - d.y + available)
	var floor_height := root.origin.y - .15
	root.origin.y = _height(root.origin.y - minf(drop, .15))
	root.origin.y = minf(root.origin.y, maxf(floor_height, support_limit))
	_hip_height = root.origin.y
	sk.set_bone_global_pose(pelvis, root)
	for i: int in 2:
		var leg := legs[i]
		var hip := sk.get_bone_global_pose(leg.thigh).origin
		if double_support and not planted[i]:
			# Новая стопа уже несёт вес. Если прежняя нога полностью
			# выпрямилась, пятка может оторваться с опорой на носок.
			_roll_heel(sk, leg, hip)
		elif stride and not planted[i]:
			# Мягкий предел досягаемости только для свободной ноги.
			var axis := leg.target.origin - hip
			var reach := leg.upper + leg.lower
			var soft := reach * .080
			var extra := axis.length() - (reach - soft)
			if extra > 0.:
				axis = axis.normalized() * (reach - soft * exp(-extra / soft))
			if _knee_angle[i] > 0. and _step_seconds > 0.:
				var limit := KNEE_RATE * _step_seconds
				var longest := _span(leg, _knee_angle[i] - limit)
				var shortest := _span(leg, _knee_angle[i] + limit)
				var length := clampf(axis.length(), shortest, longest)
				axis = axis.normalized() * length
				# На отрыве пятка не должна уйти под землю.
				axis.y = maxf(axis.y, minf(contacts[i].origin.y, leg.target.origin.y) - hip.y)
			leg.target.origin = hip + axis
		leg.solve(sk)
		var knee := sk.get_bone_global_pose(leg.shin).origin
		_knee_angle[i] = (knee - hip).angle_to(sk.get_bone_global_pose(leg.foot).origin - knee)


func _roll_heel(sk: Skeleton3D, leg: Feet.Leg, hip: Vector3) -> void:
	var arm := leg.target.basis * sk.get_bone_rest(leg.toe).origin
	var axis := Vector3.UP.cross(arm).normalized()
	var reach := leg.upper + leg.lower - .001
	if axis.is_zero_approx() or hip.distance_to(leg.target.origin) <= reach:
		return
	var toe := leg.target.origin + arm
	var low := 0.
	var high := .65
	for i: int in 6:
		var angle := (low + high) * .5
		if hip.distance_to(toe - arm.rotated(axis, angle)) > reach:
			low = angle
		else:
			high = angle
	leg.target.origin = toe - arm.rotated(axis, high)
	leg.target.basis = Basis(axis, high) * leg.target.basis


## Переводим допустимый сгиб в расстояние до щиколотки.
## На опоре меняем высоту таза, в полёте — только вынос свободной ноги.
func _span(leg: Feet.Leg, bend: float) -> float:
	var angle := clampf(bend, 0., PI)
	return sqrt(leg.upper * leg.upper + leg.lower * leg.lower + 2. * leg.upper * leg.lower * cos(angle))


## Когда удар идёт сразу после шага, AnimationPlayer ещё не видел
## поправку от модификатора скелета. Отдаём реальную опору бойца.
func hand_over(stance: Feet) -> void:
	if previous.is_empty():
		return
	for i: int in 2:
		var leg := stance.legs[i]
		leg.base = previous[i]
		leg.recovery = leg.base
		leg.landing = leg.base
		leg.pole = get_skeleton().global_basis * Vector3.BACK
		leg.arrival = leg.base
		var floor_pose := get_skeleton().global_transform * contacts[i]
		if leg.base.origin.y > floor_pose.origin.y + .025:
			leg.base.origin.y = floor_pose.origin.y
			leg.base.basis = floor_pose.basis
			leg.landing = leg.base
			leg.recovery = leg.base
	stance.from_walk = true
	if _hip_height >= 0.:
		stance.start_height = _hip_height
	reset()
