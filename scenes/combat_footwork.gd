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
var from_walk: bool
var displayed: Array[Transform3D] = []
var pivoting := false
var rotation_steps := 0
var rest_height := 0.
var start_height := 0.
var last_height := 0.
## Удар, в котором ноги идут по записи (#540).
var recorded := false
var ordered := false
var lead_in := 0
var last_out := 0
## Секунды на перестановку одной стопы и высота шага.
const SHIFT := .16
const SHIFT_LIFT := .05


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
var _knife_tail := 0.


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
	_knife_return = action.get_file() in ["knife_cut", "knife_thrust", "stabbing"]
	_knife_tail = seconds - impact if _knife_return else 0.
	_tail = minf((seconds - impact)*.68, .40 if _knife_return else .32)
	return _lead > 0.


## Сначала клинок выходит из цели. Затем сводим руки со стойкой раньше,
## чем запись успеет вынести локоть за спину. Корпус завершает движение сам.
static func knife_recovery(tail: float, left: float) -> float:
	var free := minf(.065, tail * .2)
	return smoothstep(free, minf(tail, free + .36), tail - left)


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
	var arms := 0.
	if entering:
		amount = 1. - smoothstep(0., _lead, t/_rate)
	elif key == action or key.is_empty():
		var left := (player.current_animation_length - t)/_rate if key == action else 0.
		amount = recovery * (1.-smoothstep(finish, _tail, left))
		if _knife_tail > 0.:
			arms = knife_recovery(_knife_tail, left)
	else:
		# Остаток перехода уже смешивает AnimationPlayer.
		amount = recovery * (1.-smoothstep(finish, _tail, 0.)) * (1.-smoothstep(.0,.32 if _knife_return else .24,t))
	if maxf(amount, arms) <= .0001:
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


func plant(sk: Skeleton3D, mixer: AnimationPlayer, key: String, origin: Vector3) -> void:
	_lead = 0.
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
	ordered = false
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


## Насколько нога уже отдана записи: 0 — стоит, как в стойке, 1 — целиком по записи.
func _given(i: int, key: String) -> float:
	if key != action:
		return 0.
	var rate := maxf(.01, _rate)
	var t := player.current_animation_position / rate
	var left := player.current_animation_length / rate - t
	var enter := SHIFT * (0. if i == lead_in else 1.)
	var leave := SHIFT * (0. if i == last_out else 1.)
	return smoothstep(enter, enter + SHIFT, t) * smoothstep(leave, leave + SHIFT, left)


## Стопы переставляем по одной. Пока одна в воздухе, вторая должна стоять и в записи,
## поэтому первой ставим ту, на которую запись опирается дальше, а убираем её последней.
func _order_steps(sk: Skeleton3D, clip: Animation, path: PackedVector3Array) -> void:
	var span := SHIFT * maxf(.01, _rate)
	lead_in = _bearing(sk, clip, path, span, span * 2.)
	last_out = _bearing(sk, clip, path, clip.length - span * 2., clip.length - span)


## Какая стопа за этот отрезок записи проходит меньше.
func _bearing(sk: Skeleton3D, clip: Animation, path: PackedVector3Array, from: float, to: float) -> int:
	var way: Array[float] = [0., 0.]
	var last: Array[Vector3] = []
	for k: int in 9:
		var t := clampf(lerpf(from, to, k / 8.), 0., clip.length)
		var now: Array[Vector3] = []
		for leg: Leg in legs:
			now.append(NoahFigure.bone_pose_at(clip, sk, leg.foot, t).origin + travel_at(path, t))
		if k > 0:
			for i: int in 2:
				way[i] += now[i].distance_to(last[i])
		last = now
	return 0 if way[0] <= way[1] else 1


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


func _recorded_step(sk: Skeleton3D, key: String) -> void:
	var into := sk.global_transform.affine_inverse()
	var clip := player.get_animation(action)
	var t := player.current_animation_position if key == action else clip.length
	var stands: Array[Transform3D] = [into * legs[0].base, into * legs[1].base]
	var impact: float = clip.get_marker_time(&"contact") if clip.has_marker(&"contact") else clip.length * .4
	var path := root_path(clip, sk, [legs[0].foot, legs[1].foot], (stands[0].origin + stands[1].origin) * .5, impact)
	if not ordered:
		_order_steps(sk, clip, path)
		ordered = true
	var weights: Array[float] = [_given(0, key), _given(1, key)]
	var body := (weights[0] + weights[1]) * .5
	var root := sk.get_bone_global_pose(hips)
	var travel := travel_at(path, t)
	var taken := NoahFigure.bone_pose_at(clip, sk, hips, t).origin + travel
	root.origin.x = lerpf(root.origin.x, taken.x, body)
	root.origin.z = lerpf(root.origin.z, taken.z, body)
	if rest_height > .0:
		root.origin.y = lerpf(rest_height, root.origin.y, body)
	sk.set_bone_global_pose(hips, root)
	for i: int in 2:
		var leg := legs[i]
		var w := weights[i]
		var thigh := sk.get_bone_global_pose(leg.thigh).origin
		var knee := sk.get_bone_global_pose(leg.shin).origin
		var bent := (knee - thigh).slide(thigh.direction_to(sk.get_bone_global_pose(leg.foot).origin))
		var foot := NoahFigure.bone_pose_at(clip, sk, leg.foot, t)
		foot.origin += travel
		leg.target = stands[i].interpolate_with(foot, w)
		leg.target.origin.y += sin(PI * w) * minf(SHIFT_LIFT, stands[i].origin.distance_to(foot.origin) * .3)
		if bent.length_squared() > .0001:
			leg.pole = leg.guard_pole.slerp((sk.global_basis * bent).normalized(), w)
		sk.set_bone_pose_rotation(leg.toe, leg.toe_rotation.slerp(sk.get_bone_pose_rotation(leg.toe), w))
	support(sk, hips, legs)
	for leg: Leg in legs:
		leg.pole = leg.guard_pole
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
	support(sk, hips, legs)
	last_height = sk.get_bone_global_pose(hips).origin.y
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
