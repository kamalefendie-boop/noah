extends SkeletonModifier3D
## При переносе веса стопа остаётся в точке касания в мире. Пока она
## в воздухе, высоту подъёма и разворот задаёт запись движения.
const Feet = preload("res://scenes/combat_footwork.gd")
const GAITS := ["walk", "run", "sneak", "carry"]
const STOP_TIME := .36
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


func move(clip: String, speed: float, stride: float, delta_pos: Vector3) -> void:
	var sk := get_skeleton()
	var anim := player.get_animation(clip)
	if gait != clip or player.current_animation != clip:
		var continuing := player.current_animation in GAITS and gait != ""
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
			if previous.is_empty():
				for leg: Feet.Leg in legs:
					var pose := sk.global_transform * sk.get_bone_global_pose(leg.foot)
					pose.origin -= delta_pos
					previous.append(pose)
			planted = [false, false]
			# Из широкой стойки сначала подбираем отстающую ногу.
			var left := sk.to_local(previous[0].origin).z
			var right := sk.to_local(previous[1].origin).z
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


func _walk(sk: Skeleton3D) -> void:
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
				leg.base = previous[i] if started else sk.global_transform * _at(i, time, span)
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
	flat.origin.z += cycle * (span * .5 - time)
	return flat


func _stop(sk: Skeleton3D, key: String) -> void:
	if stopping != key:
		stopping = key
		double_support = false
		first = 1 if planted[0] else 0
		var anim := player.get_animation(key)
		for i: int in 2:
			var leg := legs[i]
			leg.base = previous[i]
			leg.landing = sk.global_transform * NoahFigure.bone_pose_at(anim, sk, leg.foot, STOP_TIME)
	var progress := player.current_animation_position / STOP_TIME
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
	elif (key == "idle" or key.ends_with("idle") or key.ends_with("idle_01")) and player.current_animation_position < STOP_TIME*1.25:
		_stop(sk, key)
	else:
		reset()
		return
	if key == gait:
		_soft_land(sk)
	else:
		Feet.support(sk, pelvis, legs)
	for i: int in 2:
		previous[i] = sk.global_transform * sk.get_bone_global_pose(legs[i].foot)


func _soft_land(sk: Skeleton3D) -> void:
	# Нога в воздухе не тянет таз вниз. До смены опоры плавно
	# закладываем запас для полного шага, не дожидаясь выпрямления колена.
	var drop := 0.
	var phase := player.current_animation_position / player.current_animation_length
	for i: int in 2:
		var leg := legs[i]
		var hip := sk.get_bone_global_pose(leg.thigh).origin
		var d := hip - leg.target.origin
		var reach := leg.upper + leg.lower - .002
		if gait != "run":
			var turn := cos(TAU * (phase - lead))
			var span := cycle * (.18 + .073 * turn * turn)
			var limit := sqrt(maxf(0., reach*reach - span*span))
			drop = maxf(drop, hip.y - contacts[i].origin.y - limit)
		if planted[i] or double_support:
			var height := sqrt(maxf(0., reach*reach - d.x*d.x - d.z*d.z))
			drop = maxf(drop, d.y - height)
	if drop > 0.:
		var root := sk.get_bone_global_pose(pelvis)
		root.origin.y -= minf(drop, .15)
		sk.set_bone_global_pose(pelvis, root)
	for leg: Feet.Leg in legs:
		leg.solve(sk)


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
	reset()
