extends SkeletonModifier3D
## Опора стоп. В ударе ноги ведёт запись: стопы переставляются внутри своей клетки и к концу
## возвращаются в стойку, корень бойца стоит (#540, #480). В остальных действиях стопы стоят.
const Pose = preload("res://scenes/cast_pose.gd")
const STRIKES: Array[String] = ["stabbing", "knife_thrust", "knife_cut", "polearm_thrust",
	"boss_swing", "bayonet_stab", "pro_melee_axe_pack_standing_melee_attack_horizontal", "pro_longbow_pack_standing_melee_punch"]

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
	var guard_pole: Vector3
	var knee_pole: Vector3
	var thigh_axis: Vector3
	var shin_axis: Vector3
	var thigh_pose: Quaternion
	var shin_pose: Quaternion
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
		knee_pole = frame.basis * (b-a).slide(a.direction_to(c)).normalized()
		thigh_axis = a.direction_to(b)
		shin_axis = b.direction_to(c)
		thigh_pose = sk.get_bone_global_pose(thigh).basis.orthonormalized().get_rotation_quaternion()
		shin_pose = sk.get_bone_global_pose(shin).basis.orthonormalized().get_rotation_quaternion()
		upper = a.distance_to(b)
		lower = b.distance_to(c)
		var forward: Vector3 = sk.get_bone_global_pose(toe).origin - c
		forward.y = 0.0
		pole = frame.basis * forward.normalized()
		guard_pole = pole

	func step(sk: Skeleton3D, progress: float, release: float) -> void:
		var t: float = smoothstep(.075, .925, progress)
		target = base.interpolate_with(landing, t)
		var lift: float = minf(0.096, base.origin.distance_to(landing.origin) * 0.38)
		target.origin.y += lift * pow(sin(PI * clampf(progress, 0., 1.)), 2.)
		target = sk.global_transform.affine_inverse() * target
		if release > 0.0:
			target = target.interpolate_with(sk.get_bone_global_pose(foot), release)
		sk.set_bone_pose_rotation(toe, toe_rotation.slerp(sk.get_bone_pose_rotation(toe), release))

	## Сохраняем скручивание бедра и голени из опорной позы. Поворот
	## вокруг оси кости из другого выпада разворачивал наколенник.
	func _align(sk: Skeleton3D, joint: int, axis: Vector3, guard: Quaternion, direction: Vector3) -> void:
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(joint)).basis.orthonormalized()
		var desired := Quaternion(axis, direction) * guard
		sk.set_bone_pose_rotation(joint, (parent.get_rotation_quaternion().inverse() * desired).normalized())

	func solve(sk: Skeleton3D, planted: bool = false) -> void:
		var a: Vector3 = sk.get_bone_global_pose(thigh).origin
		var axis: Vector3 = a.direction_to(target.origin)
		var d: float = maxf(0.001, a.distance_to(target.origin))
		var along: float = (upper * upper + d * d - lower * lower) / (2.0 * d)
		var bend: float = sqrt(maxf(0.0, upper * upper - along * along))
		var guide := knee_pole if planted and not knee_pole.is_zero_approx() else pole
		var knee: Vector3 = a + axis * along + (sk.global_basis.inverse() * guide).slide(axis).normalized() * bend
		var old: Vector3 = sk.get_bone_global_pose(shin).origin
		if planted:
			_align(sk, thigh, thigh_axis, thigh_pose, a.direction_to(knee))
		else:
			Pose.turn(sk, thigh, Quaternion(a.direction_to(old), a.direction_to(knee)))
		var b: Vector3 = sk.get_bone_global_pose(shin).origin
		var c: Vector3 = sk.get_bone_global_pose(foot).origin
		if planted:
			_align(sk, shin, shin_axis, shin_pose, b.direction_to(target.origin))
		else:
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
var from_walk: bool
var displayed: Array[Transform3D] = []
var pivoting := false
var rotation_steps := 0
var rest_height := 0.
var start_height := 0.
var last_height := 0.
## Удар, в котором ноги идут по записи (#540).
var recorded := false
var front := -1
## Полный перенос стопы занимает около четверти секунды при обычной скорости.
const STRIDE_TIME := .24
const SHIFT_LIFT := .047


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
var _knife_tail := 0.
var _evade := false
var _guard := ""
var _grip_entry := 0.
var _grip_in: Dictionary[int, Quaternion] = {}
var _grip_out: Dictionary[int, Quaternion] = {}
var _reaction_pose: Dictionary[int, Quaternion] = {}
var _reaction_at := -1.
var _visible_upper: Dictionary[int, Quaternion] = {}
var _visible_origin := Vector3.ZERO
var _visible_at := -1.
var _chained := false
var _intro := ""
var _intro_time := 0.


## У бойцов без отдельного выхвата хват включается сразу. Компенсируем
## его постоянный доворот на первом кадре и плавно отпускаем за время входа.
func enter_guard(mixer: AnimationPlayer, key: String, rows: Array, seconds: float) -> void:
	player = mixer
	_intro = key
	_intro_time = seconds
	_grip_in.clear()
	for row: Array in rows:
		var joint := get_skeleton().find_bone(row[0])
		var v := Vector3(row[5], row[6], row[7])
		if joint >= 0 and row[2] <= 0. and row[3] > seconds and not v.is_zero_approx():
			_grip_in[joint] = Quaternion(v.normalized(), -v.length())
	active = true


func action_blend(sk: Skeleton3D, rate: float, impact: float, seconds: float, shot: bool, evade: bool = false) -> bool:
	var guard: String = player.get_meta(&"guard_key","")
	if guard.is_empty() or not player.has_animation(guard):
		return false
	_guard = guard
	var recoil := impact < 0.
	_evade = evade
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
	if _evade:
		joints.append_array(["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
				"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"])
	for name_id: String in joints:
		var idx := sk.find_bone(name_id)
		var track := idle.find_track(NodePath("%GeneralSkeleton:" + name_id), Animation.TYPE_ROTATION_3D)
		if idx < 0 or track < 0:
			continue
		_bones.append(idx)
		var current := sk.get_bone_pose_rotation(idx)
		if _chained and _visible_upper.has(idx):
			current = _visible_upper[idx]
		_entry.append(current)
		_rest.append(idle.rotation_track_interpolate(track,0.).normalized())
		if recoil and (name_id.ends_with("Arm") or name_id.ends_with("Shoulder")):
			_reaction_pose[idx] = current
	_visible_upper.clear()
	_from = _visible_origin if _chained else sk.get_bone_pose_position(hips)
	_to = NoahFigure.bone_pose_at(idle, sk, hips, 0.).origin
	_rate = rate
	_lead = minf(impact * .72, .52 if shot else .40)
	if recoil:
		_lead = minf(.16, seconds * .28) if _chained else 0.
	_knife_tail = seconds - impact if action.get_file() in ["knife_cut", "knife_thrust", "stabbing"] else 0.
	# Отдача и блок сохраняют первый импульс. Возврат идёт ещё внутри
	# записи, пока проигрыватель не остановился на её последней позе.
	_tail = seconds * .60 if recoil else minf((seconds - impact) * .78, .62)
	return _tail > 0.


## У стойки может быть собственный доворот плеча из clearance.json.
## На границах реакции переносим только те поправки, которых ещё нет
## в самом клипе. Оружие затем привязывается к уже исправленной руке.
func blend_grip(sk: Skeleton3D, profile: Dictionary, entry_seconds: float) -> void:
	_grip_entry = _lead if _chained else entry_seconds
	for row: Array in profile.get(_guard, []):
		if row[2] > 0. or row[3] < 0.:
			continue
		var idx := sk.find_bone(row[0])
		var v := Vector3(row[5], row[6], row[7])
		if idx < 0 or v.is_zero_approx():
			continue
		var offset := Quaternion(v.normalized(), v.length())
		if player.current_animation == _guard:
			_grip_in[idx] = offset
		_grip_out[idx] = offset
		for own: Array in profile.get(action, []):
			if own[0] != row[0]:
				continue
			if own[1] <= 0.:
				_grip_in.erase(idx)
				# На прерывании поза уже снята с предыдущей реакции.
				# Компенсируем повторное наложение хвата новой записи.
				if _chained and own[2] <= 0. and own[3] >= 0.:
					_grip_in[idx] = offset.inverse()
			if own[4] >= player.get_animation(action).length:
				_grip_out.erase(idx)
	if _chained:
		# На момент снимка позы снаряжение ещё не обработано.
		# Учитываем остаток поправки предплечья прерванного клипа.
		var at := player.current_animation_position
		for prev: Array in profile.get(player.current_animation, []):
			var joint := sk.find_bone(prev[0])
			var weight := smoothstep(prev[1], prev[2], at) * (1. - smoothstep(prev[3], prev[4], at))
			var delta := Vector3(prev[5], prev[6], prev[7])
			if joint >= 0 and weight > 0. and not delta.is_zero_approx():
				var base: Quaternion = _grip_in.get(joint, Quaternion.IDENTITY)
				_grip_in[joint] = base * Quaternion(delta.normalized(), delta.length() * weight)


func finished_in_guard(key: String) -> bool:
	return active and not pivoting and _guard == key and action == player.assigned_animation \
			and not player.is_playing() and _tail > 0.


## При переходе на боковую реакцию у некоторых записей меняется
## направление вращения плеча. Ограничение действует только на входе,
## до возврата в стойку. Пауза и перемотка не накапливают движение.
func _reaction_entry(sk: Skeleton3D, at: float) -> void:
	var dt := at - maxf(0., _reaction_at)
	if at >= .30 or dt < 0. or dt > .10:
		_reaction_pose.clear()
		return
	var limit := dt * deg_to_rad(lerpf(510., 1440., smoothstep(.12, .30, at)))
	for joint: int in _reaction_pose:
		var prev := _reaction_pose[joint]
		var q := sk.get_bone_pose_rotation(joint)
		var angle := prev.angle_to(q)
		if angle > maxf(.0001, limit):
			q = prev.slerp(q, limit / angle).normalized()
			sk.set_bone_pose_rotation(joint, q)
		_reaction_pose[joint] = q
	_reaction_at = at


## Сначала клинок выходит из цели. Затем сводим руки со стойкой раньше,
## чем запись успеет вынести локоть за спину. Корпус завершает движение сам.
static func knife_recovery(tail: float, left: float) -> float:
	var free := minf(.065, tail * .2)
	return smoothstep(free, minf(tail, free + .36), tail - left)


func _blend_pose(sk: Skeleton3D, key: String) -> void:
	if _tail <= 0. or (key != action and not (key.is_empty() and action == player.assigned_animation)):
		return
	var t := player.current_animation_position if not key.is_empty() else player.get_animation(action).length
	var entering := key == action and t < _lead * _rate
	# Кисти после укола проходят длинную дугу. Завершаем её до смены
	# клипа и отпускаем фиксацию, когда AnimationPlayer уже в стойке.
	var amount: float
	var arms := 0.
	if not _reaction_pose.is_empty():
		_reaction_entry(sk, t / _rate)
	if entering:
		amount = 1. - smoothstep(0., _lead, t/_rate)
	else:
		var left := (player.current_animation_length - t)/_rate if key == action else 0.
		amount = 1. - smoothstep(0., _tail, left)
		if _knife_tail > 0.:
			arms = knife_recovery(_knife_tail, left)
	var fit := not _grip_in.is_empty() and _grip_entry > 0. and t < _grip_entry * _rate
	if maxf(amount, arms) <= .0001 and not fit:
		return
	var angles := _entry if entering else _rest
	for i: int in _bones.size():
		var bone := _bones[i]
		var current := sk.get_bone_pose_rotation(bone)
		var weight := amount
		if arms > amount:
			var joint := String(sk.get_bone_name(bone))
			if joint.ends_with("Shoulder") or joint.ends_with("Arm") or joint.ends_with("Hand"):
				weight = arms
		sk.set_bone_pose_rotation(bone, current.slerp(angles[i],weight))
	sk.set_bone_pose_position(hips,sk.get_bone_pose_position(hips).lerp(_from if entering else _to, amount))
	if fit:
		for idx: int in _grip_in:
			Pose.turn(sk, idx, _grip_in[idx], 1. - smoothstep(0., _grip_entry, t / _rate))
	if not entering:
		for idx: int in _grip_out:
			Pose.turn(sk, idx, _grip_out[idx], amount)


func plant(sk: Skeleton3D, mixer: AnimationPlayer, key: String, origin: Vector3) -> void:
	_intro = ""
	# AnimationPlayer хранит сырые дорожки. При новом ударе посреди
	# реакции стартуем с позы, которую игрок видел в предыдущем кадре.
	_chained = active and not pivoting and _visible_at >= 0. and mixer.current_animation == action \
			and home.distance_to(sk.global_position) < .02 \
			and absf(mixer.current_animation_position - _visible_at) < .001
	_visible_at = -1.
	_lead = 0.
	_tail = 0.
	_evade = false
	_guard = ""
	_grip_in.clear()
	_grip_out.clear()
	_reaction_pose.clear()
	_reaction_at = -1.
	hips = sk.find_bone("Hips")
	start_height = last_height if active and last_height > .0 and home.distance_to(sk.global_position)<.02 else sk.get_bone_global_pose(hips).origin.y
	legs = [Leg.new(sk, "Left"), Leg.new(sk, "Right")]
	# Во время ответа на удар AnimationPlayer хранит позу реакции
	# без поправки стоп. Берём последнюю видимую опору, иначе ноги
	# на первом кадре контратаки перескакивают в позу из записи.
	if active and displayed.size() == 2 and home.distance_to(sk.global_position) < .02:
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
	from_walk = false
	phase = 0.0
	first = 0
	recorded = key.begins_with("fight/") and key.get_file().trim_prefix("alt_").trim_prefix("close_") in STRIKES
	front = -1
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


static func travel_at(path: PackedVector3Array, t: float) -> Vector3:
	var at := clampf(t * PATH_RATE, 0., path.size() - 1.)
	return path[floori(at)].lerp(path[ceili(at)], fmod(at, 1.))


## Путь корня удара. В записях он вычтен, поэтому стоящая стопа едет назад под тазом. Возвращаем путь
## по той стопе, на которую боец опирается, и сдвигаем весь удар так, чтобы в миг попадания
## середина между стопами пришлась туда же, где она в стойке: боец бьёт из своей клетки.
static var _paths: Dictionary = {}
const PATH_RATE := 60.


static func root_path(clip: Animation, sk: Skeleton3D, feet: Array[int], center: Vector3, impact: float) -> PackedVector3Array:
	var key := "%d:%d:%s" % [clip.get_instance_id(), sk.get_instance_id(), center.snappedf(.001)]
	if _paths.has(key):
		return _paths[key]
	var path := PackedVector3Array([Vector3.ZERO])
	var last: Array[Vector3] = []
	var middle := Vector3.ZERO
	for f: int in ceili(clip.length * PATH_RATE) + 1:
		var t := minf(f / PATH_RATE, clip.length)
		var now: Array[Vector3] = []
		for foot: int in feet:
			now.append(NoahFigure.bone_pose_at(clip, sk, foot, t).origin)
		if f > 0:
			var weight := 1. / (1. + exp((now[0].y - now[1].y) / .012))
			var moved := (now[0] - last[0]).lerp(now[1] - last[1], 1. - weight)
			path.append(path[-1] - Vector3(moved.x, 0., moved.z))
		last = now
		if t <= impact:
			middle = (now[0] + now[1]) * .5 + path[-1]
	var shift := center - middle
	shift.y = 0.
	for i: int in path.size():
		path[i] += shift
	_paths[key] = path
	return path


## Подгоняем длину шага записи к текущей стойке. Если в клипе впереди
## другая нога, берём размах, но не меняем местами уже стоящие стопы.
func _strike_landing(sk: Skeleton3D, clip: Animation, at: float, stands: Array[Transform3D]) -> void:
	front = 0 if stands[0].origin.z >= stands[1].origin.z else 1
	var span := stands[front].origin - stands[1-front].origin
	var a := NoahFigure.bone_pose_at(clip, sk, legs[0].foot, at).origin
	var b := NoahFigure.bone_pose_at(clip, sk, legs[1].foot, at).origin
	var step := Vector3.ZERO
	var reach := .18 if action.get_file().trim_prefix("alt_") == "polearm_thrust" else .115
	var length := absf(a.z-b.z) - span.z
	step.z = reach * tanh(maxf(0.,length) / reach)
	step.x = signf(span.x) * .045 * tanh((absf(a.x-b.x) - absf(span.x)) / .20)
	# В коротком ударе из своей стойки обе подошвы остаются на земле.
	if step.length() >= .025:
		legs[front].landing.origin += sk.global_basis * step


## После замаха в длинных записях боец иногда делает ещё один шаг.
## При закреплённой ноге останавливаем таз до полного разгибания колена.
func _balance(sk: Skeleton3D, weight: float) -> void:
	var back := legs[1-front]
	var delta := sk.get_bone_global_pose(back.thigh).origin - back.target.origin
	var reach := back.upper + back.lower - .012
	var radius := sqrt(maxf(.01, reach * reach - pow(maxf(0., delta.y - .018), 2.)))
	var across := delta.slide(Vector3.UP)
	var edge := radius - .065
	if across.length() > edge:
		var limit := edge + .065 * tanh((across.length() - edge) / .065)
		var root := sk.get_bone_global_pose(hips)
		root.origin -= across.normalized() * (across.length() - limit) * weight
		sk.set_bone_global_pose(hips, root)


func _recorded_step(sk: Skeleton3D, key: String) -> void:
	var into := sk.global_transform.affine_inverse()
	var clip := player.get_animation(action)
	var t := player.current_animation_position if key == action else clip.length
	var stands: Array[Transform3D] = [into * legs[0].base, into * legs[1].base]
	var impact := clip.get_marker_time(&"contact") if clip.has_marker(&"contact") else clip.length * .4
	if front < 0:
		_strike_landing(sk, clip, impact, stands)
	var center := (stands[0].origin + stands[1].origin) * .5
	var path := root_path(clip, sk, [legs[0].foot, legs[1].foot], center, impact)
	var scale_time := maxf(.01, _rate)
	var lead := minf(STRIDE_TIME * scale_time, impact * .78)
	var tail := minf(STRIDE_TIME * scale_time, (clip.length - impact) * .78)
	var land := impact - minf(.075 * scale_time, .14 * impact)
	var step := smoothstep(land - lead, land, t) * smoothstep(0., tail, clip.length-t)
	var body := smoothstep(0., lead, t) * smoothstep(0., tail, clip.length-t)
	# Путь записи нужен для переноса веса. Обрезаем только выход таза
	# за опору и сглаживаем смену ведущей ноги в исходном клипе.
	var window := minf(.065 * scale_time, clip.length * .08)
	var travel := travel_at(path, t) * .5 + .25 * (travel_at(path, t-window) + travel_at(path, t+window))
	var taken := NoahFigure.bone_pose_at(clip, sk, hips, t).origin + travel
	var root := sk.get_bone_global_pose(hips)
	var bias := taken - _from
	var stride := .26 if bias.z > 0. else .095
	root.origin.x = lerpf(root.origin.x, _from.x + .125 * tanh(bias.x / .125), body)
	root.origin.z = lerpf(root.origin.z, _from.z + stride * tanh(bias.z / stride), body)
	if rest_height > 0.:
		var base_y := lerpf(start_height, rest_height, smoothstep(0., lead, t))
		root.origin.y = base_y + .115 * tanh((root.origin.y - rest_height) / .115) * body
	sk.set_bone_global_pose(hips, root)
	for i: int in 2:
		var leg := legs[i]
		var weight := step if i == front else 0.
		var target := leg.base.interpolate_with(leg.landing, weight)
		target.origin.y += sin(PI*weight) * minf(SHIFT_LIFT, leg.base.origin.distance_to(leg.landing.origin)*.39)
		leg.target = into * target
		leg.pole = leg.guard_pole
		sk.set_bone_pose_rotation(leg.toe, leg.toe_rotation)
	_balance(sk, body)
	support(sk, hips, legs, true)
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
	if from_walk:
		var root := sk.get_bone_global_pose(hips)
		root.origin.y = lerpf(start_height, root.origin.y, smoothstep(0., .65, phase))
		sk.set_bone_global_pose(hips, root)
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


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if not _intro.is_empty() and is_instance_valid(player):
		var at := player.current_animation_position / maxf(.001, absf(player.get_playing_speed()))
		if player.current_animation == _intro and at < _intro_time:
			for idx: int in _grip_in:
				Pose.turn(sk, idx, _grip_in[idx], 1. - smoothstep(0., _intro_time, at))
		else:
			_intro = ""
			active = false
		return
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
	_visible_at = -1.
	if key == action and _tail > 0.:
		_visible_at = player.current_animation_position
		_visible_origin = sk.get_bone_pose_position(hips)
		for bone: int in _bones:
			_visible_upper[bone] = sk.get_bone_pose_rotation(bone)
	if _evade:
		# Уклонение само переставляет ноги. Обе стопы переходят в стойку
		# вместе с клипом, без фиксации в начальной точке.
		if not key.is_empty() and key != action:
			active = false
		return
	if recorded and (key == action or key.is_empty()):
		_recorded_step(sk, key)
		return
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
	# Удар без оружия хранится в arms. Стопы там уже стоят, а бёдра
	# иначе продолжают вращаться вокруг своей оси вместе с записью.
	var punch := action.begins_with("arms/") and action.ends_with("melee_punch")
	support(sk, hips, legs, recorded or punch)
	last_height = sk.get_bone_global_pose(hips).origin.y
	displayed.clear()
	for leg: Leg in legs:
		displayed.append(sk.global_transform * sk.get_bone_global_pose(leg.foot))


static func support_drop(sk: Skeleton3D, pair: Array[Leg], planted: bool = false) -> float:
	# При широком шаге чуть опускаем таз до пересечения сфер досягаемости.
	# Длины костей и масштаб скелета остаются авторскими.
	var drop: float = 0.0
	for leg: Leg in pair:
		var delta: Vector3 = sk.get_bone_global_pose(leg.thigh).origin - leg.target.origin
		# Небольшой запас сгиба не даёт колену резко запираться
		# при переносе веса с опорной ноги на переднюю.
		var reach: float = (leg.upper + leg.lower) * .979 if planted else leg.upper + leg.lower - .001
		var height: float = sqrt(maxf(0.0, reach * reach - delta.x * delta.x - delta.z * delta.z))
		drop = maxf(drop, delta.y - height)
	return minf(drop, .17)


static func support(sk: Skeleton3D, pelvis: int, pair: Array[Leg], planted: bool = false) -> void:
	var drop := support_drop(sk, pair, planted)
	if drop > 0.0:
		var pose: Transform3D = sk.get_bone_global_pose(pelvis)
		pose.origin.y -= drop
		sk.set_bone_global_pose(pelvis, pose)
	for leg: Leg in pair:
		leg.solve(sk, planted)
