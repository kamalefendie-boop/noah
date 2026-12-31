extends SkeletonModifier3D
## Активный рэгдолл. Частицы соединены нерастяжимыми звеньями, шаг фиксирован.
## Динамика живёт только в скелете. Загрузка повторяет тот же удар до покоя.
const Pose = preload("res://scenes/cast_pose.gd")
const Limb = preload("res://scenes/fall_limb.gd")
var _limbs: Array[Limb] = []
const STEP: float = 1.0 / 60.0
const STEPS: int = 78
## Время физики отсчитываем от потери опоры, а не от начала реакции.
var duration: float
var support_until: float
const JOINTS: Array[String] = [
	"Hips", "UpperChest", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
	"LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"
]
const RADII: Array[float] = [0.135, 0.15, 0.172, 0.094, 0.067, 0.049, 0.094, 0.067, 0.049,
		0.094, 0.076, 0.054, 0.094, 0.076, 0.054]
const INVERSE_MASS: Array[float] = [0.24, 0.21, 0.52, 0.43, 0.78, 1.0, 0.43, 0.78, 1.0,
		0.38, 0.60, 0.85, 0.38, 0.60, 0.85]
# Таз и плечевой пояс держат форму. Локти и колени свободны в пределах сгиба.
const BARS: Array[Vector2i] = [
	Vector2i(0,1), Vector2i(1,2), Vector2i(0,9), Vector2i(0,12), Vector2i(9,12),
	Vector2i(1,3), Vector2i(1,6), Vector2i(3,6), Vector2i(0,3), Vector2i(0,6),
	Vector2i(3,9), Vector2i(6,12), Vector2i(9,1), Vector2i(12,1),
	Vector2i(3,4), Vector2i(4,5), Vector2i(6,7), Vector2i(7,8),
	Vector2i(9,10), Vector2i(10,11), Vector2i(12,13), Vector2i(13,14)
]
const SEPARATE: Array[Vector2i] = [
	Vector2i(0,2), Vector2i(2,3), Vector2i(2,6), Vector2i(10,13), Vector2i(11,14),
	Vector2i(9,11), Vector2i(12,14), Vector2i(3,5), Vector2i(6,8), Vector2i(2,10),
	Vector2i(2,13), Vector2i(1,10), Vector2i(1,13), Vector2i(1,5), Vector2i(1,8)
]
const Contact = preload("res://scenes/fall_contact.gd")
var contact: Contact = Contact.new()
var player: AnimationPlayer
var clip: StringName
var bounds: Rect2
var axes: Basis
var frame: int = 0
var _point: Array[Vector3] = []
var _old: Array[Vector3] = []
var _length: Array[float] = []
var _radius: Array[float] = []
var _id: Array[int] = []
var _push: Vector3
var _roll: Vector3
var _tight: bool
var _spread := .18
var _takeover := .44
var _slide: Vector3
var _floor: float
var _key: Array = []
var _last: Dictionary[int, Quaternion] = {}
var _kneel: bool
var _lift: float = 0.0
## Насколько можно опустить повисшее тело (м).
const HANG_MAX: float = 0.35
var _root: Vector3
var _pick: MeshInstance3D
var _previous: Dictionary[int, Quaternion] = {}
var _was_live: bool = false
# Dead Bodies — проекции звеньев на землю относительно оси таза и груди.
# Слева и справа по два звена руки, затем по два звена ноги.
static var _poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anim/fall_targets.json"))
var rest_pose: String = ""
var _guide: Array[Vector2] = []


func _exit_tree() -> void:
	contact.restore()


func start(anim: StringName, limits: Rect2, facing: Basis, direction: Vector3, tight: bool, impact: String = "") -> void:
	var sk: Skeleton3D = get_skeleton()
	var key: Array = [anim, limits, facing, direction, tight, impact]
	if active and key == _key:
		return
	_key = key
	active = true
	clip = anim
	axes = facing
	bounds = limits
	contact.apply(sk, limits)
	_tight = tight
	_floor = -sk.global_position.y
	_point.clear()
	_old.clear()
	_id.clear()
	_length.clear()
	_radius.clear()
	_last.clear()
	_previous.clear()
	rest_pose = ""
	_guide.clear()
	_lift = 0.0
	frame = 0
	_was_live = false
	var source: Animation = player.get_animation(anim)
	duration = source.length
	support_until = 0.0
	var lateral: Vector3 = direction.cross(Vector3.UP)
	var room: Vector2 = bounds.get_center()
	if lateral.dot(Vector3(room.x, 0, room.y)) < 0:
		lateral = -lateral
	_push = direction
	_roll = lateral
	_slide = Vector3.ZERO
	if minf(bounds.size.x, bounds.size.y) < 1.25 and maxf(bounds.size.x, bounds.size.y) >= 1.9:
		_slide = Vector3.RIGHT if bounds.size.x > bounds.size.y else Vector3.BACK
		var open: float = _slide.dot(Vector3(room.x, 0, room.y))
		if open < -0.01 or (absf(open) <= 0.01 and _slide.dot(_push) > 0):
			_slide = -_slide
	# Угол задаёт направление импульса. Удар с плеча разворачивает
	# верх тела сильнее ножа, а у стены руки и корпус уходят вдоль неё.
	var speed := 1.94
	_spread = .18
	_takeover = .44
	match impact:
		"heavy":
			speed = 2.45
			_spread = .56
		"arrow":
			speed = 1.65
			_spread = .24
		"light":
			speed = 2.12
			_spread = .38
		"knife":
			# Для прямого попадания сохраняем откалиброванную опору на колено.
			if anim in [&"falls/buckle", &"falls/pitch"]:
				speed = 1.71
				_spread = .12
	if anim == &"falls/buckle":
		_takeover = .54
	elif anim == &"falls/pitch":
		_takeover = .62
	var side := direction.dot(axes.x)
	var along_wall := 0.
	if tight:
		_takeover = .44
		# В узком тупике нет места ни для доворота плеч, ни для
		# дополнительного скольжения. Работает продольное ограничение _slide.
		if minf(bounds.size.x, bounds.size.y) < 1.25:
			side = 0.
		else:
			_spread = minf(_spread, .23)
			var free := Vector2(_roll.x, _roll.z).dot(room)
			along_wall = .52 * smoothstep(.08, .85, free)
	for i: int in JOINTS.size():
		var bone: int = sk.find_bone(JOINTS[i])
		_id.append(bone)
		var pos: Vector3 = axes * NoahFigure.bone_pose_at(source, sk, bone, 0.0).origin
		var r: float = RADII[i] * clampf(sk.motion_scale / 0.78, 0.95, 1.16)
		_radius.append(r)
		_point.append(_contact(pos, r))
		var lever: float = clampf(pos.y / sk.motion_scale - 0.42, -0.5, 1.0)
		var velocity: Vector3 = direction * (speed * lever) + lateral * ((.98 + along_wall if tight else .24) * lever)
		if i in [3, 4, 5, 6, 7, 8]:
			velocity += direction * (side * (.48 if i < 6 else -.48))
		if i == 10 or i == 13:
			velocity += axes.z * 1.4
		if i == 5 or i == 8:
			var opening := .65 if tight else .47 + _spread
			velocity += axes.x * (opening if i == 5 else -opening)
		_old.append(_point[i] - velocity * STEP)
	# Для падения на спину колени не должны уходить под тело как при
	# падении лицом вниз, иначе ноги резко перебрасывает через таз.
	_kneel = anim in [&"death_forward", &"falls/pitch"]
	_limbs.clear()
	for i: int in [3, 6, 9, 12]:
		_limbs.append(Limb.new(sk, _id[i], _id[i + 1], _id[i + 2], i < 9, _kneel))
	for pair: Vector2i in BARS:
		var a: Vector3 = sk.get_bone_global_rest(_id[pair.x]).origin
		var b: Vector3 = sk.get_bone_global_rest(_id[pair.y]).origin
		_length.append(a.distance_to(b))


func _contact(p: Vector3, r: float) -> Vector3:
	return Vector3(clampf(p.x, bounds.position.x + r, bounds.end.x - r), maxf(p.y, _floor + r),
			clampf(p.z, bounds.position.y + r, bounds.end.y - r))


func _link(a: int, b: int, length: float, limit: bool) -> void:
	var delta: Vector3 = _point[b] - _point[a]
	var d: float = delta.length()
	if d < 0.00001 or (limit and d >= length):
		return
	var correction: Vector3 = delta * ((d - length) / (d * (INVERSE_MASS[a] + INVERSE_MASS[b])))
	_point[a] += correction * INVERSE_MASS[a]
	_point[b] -= correction * INVERSE_MASS[b]


# При потере опоры плечи и таз могут повернуться на бок, но колени
# и ступни не должны поменяться местами за один шаг решателя.
func _lateral(left: int, right: int, axis: Vector3, minimum: float) -> void:
	var gap: float = (_point[left] - _point[right]).dot(axis)
	if gap < minimum:
		var offset: Vector3 = axis * ((minimum - gap) * 0.5)
		_point[left] += offset
		_point[right] -= offset


func _choose_pose(along: Vector3, left: Vector3) -> void:
	var face: float = left.dot(_point[3] - _point[6]) / _length[7]
	var best: float = INF
	# Сравниваем с фактическим разворотом после контакта, в том числе у стены.
	# На боку важнее свободное место, чем исходное направление удара.
	for name_key: String in _poses:
		var pose: Dictionary = _poses[name_key]
		var error: float = 1.5 * absf(face - float(pose.face))
		var offsets: Array[Vector2] = []
		for i: int in 8:
			var link: Vector2i = BARS[14 + i]
			var offset := Vector2(pose.links[2*i], pose.links[2*i+1]) * _length[14+i]
			if i % 2 == 1:
				offset += offsets.back()
			offsets.append(offset)
			var target: Vector3 = _point[link.x - i % 2] + left * offset.x + along * offset.y
			var gap: Vector3 = target - _contact(target, _radius[link.y])
			error += 8.0 * gap.slide(Vector3.UP).length_squared()
			error += (target - _point[link.y]).slide(Vector3.UP).length_squared()
			if i in [1, 3]:
				# При сильном ударе руки чаще разлетаются, при слабом остаются ближе.
				error += absf(offset.x - (_spread if i == 1 else -_spread)) * .55
		if error < best:
			best = error
			rest_pose = name_key
			_guide = offsets


func _settle_limbs() -> void:
	var along: Vector3 = (_point[1] - _point[0]).slide(Vector3.UP)
	if along.length_squared() < 0.01:
		return
	along = along.normalized()
	var left: Vector3 = along.cross(Vector3.UP)
	if _guide.is_empty():
		_choose_pose(along, left)
	# Мягкое притяжение только в плоскости земли. После него срабатывают
	# ограничения длины, контакты и шарниры. Последние шаги свободные.
	var gain: float = smoothstep(20., 32., frame) * (1. - smoothstep(38., 52., frame))
	for i: int in _guide.size():
		var link: Vector2i = BARS[14 + i]
		var offset: Vector2 = _guide[i]
		var goal: Vector3 = _point[link.x - i % 2] + left * offset.x + along * offset.y
		var correction: Vector3 = (goal - _point[link.y]).slide(Vector3.UP)
		_point[link.y] += correction.limit_length(.24) * (0.044 if i < 4 else 0.025) * gain


func _step() -> void:
	for i: int in _point.size():
		var p: Vector3 = _point[i]
		var velocity: Vector3 = (p - _old[i]) * (0.988 if frame < 42 else 0.91)
		if p.y <= _floor + _radius[i] + 0.002:
			velocity *= 0.63
		var force: Vector3 = Vector3.DOWN * 9.81
		# При опоре спиной плечи теряют опору вбок, ноги выскальзывают вперёд.
		if frame < 28:
			if i in [1,2,3,6]:
				force += (_roll * 5.2 if _tight else _push * 2.1)
			elif i in [10,11,13,14]:
				force -= _push * 4.0
		if _tight and frame >= 24 and frame < 55 and i in [1,2,3,6] and _point[1].y > _floor + 0.29:
			force += _roll * 5.2
		if frame >= 16 and frame < 48 and i in [0,9,10,11,12,13,14]:
			force += _slide * 7.5
		_old[i] = p
		_point[i] = p + velocity + force * STEP * STEP
	# В тесном проходе руки и ноги укладывает только физика столкновений.
	if frame >= 20 and frame < 52 and minf(bounds.size.x, bounds.size.y) >= 1.25:
		_settle_limbs()
	for pass_id: int in 6:
		for j: int in BARS.size():
			var pair: Vector2i = BARS[j]
			_link(pair.x, pair.y, _length[j], false)
		for pair: Vector2i in SEPARATE:
			var minimum: float = _radius[pair.x] + _radius[pair.y]
			if pair.x == 2 and pair.y in [3,6]:
				minimum = _radius[2] * 1.08
			if pair.x == 9 or pair.x == 12:
				# Ограничение сгиба колена, чтобы голень не складывалась на бедро.
				var leg: int = 18 if pair.x == 9 else 20
				minimum = (_length[leg] + _length[leg + 1]) * (0.63 if _tight else 0.82)
			if pair.x == 0:
				minimum = 0.90 * (_length[0] + _length[1])
			_link(pair.x, pair.y, minimum, true)
		# При разгибании бёдер ступни уходят от груди под весом корпуса.
		var reach: float = _length[0] + _length[18] + _length[19]
		_link(1, 11, reach * (0.62 if _tight else 0.79), true)
		_link(1, 14, reach * (0.62 if _tight else 0.79), true)
		if not _slide.is_zero_approx() and frame > 16:
			# В узком проходе таз соскальзывает вдоль стены в свободную часть.
			var slide: float = smoothstep(16.0, 60.0, frame)
			_lateral(0, 1, _slide, _length[0] * slide * 0.96)
			_lateral(1, 2, _slide, _length[1] * slide * 0.80)
			_lateral(11, 0, _slide, _length[18] * slide * 1.45)
			_lateral(14, 0, _slide, _length[20] * slide * 1.30)
		_lateral(9, 12, axes.x, 0.055)
		_lateral(3, 6, axes.x, 0.10)
		var side: Vector3 = (_point[9] - _point[12]).normalized()
		_lateral(10, 13, side, 0.105)
		_lateral(11, 14, side, 0.08)
		_lateral(4, 7, side, 0.15)
		for j: int in _point.size():
			_point[j] = _contact(_point[j], _radius[j])
		# В тупике две стенки иногда удерживают торс строго вертикально.
		# После удара плечи сползают, а связи распределяют сдвиг на ноги и руки.
		if frame >= 36:
			var settle: float = smoothstep(36.0, 68.0, frame)
			for j: int in [0,1,2]:
				var slack: float = 0.095 if j == 2 else 0.055
				var above: float = _point[j].y - _floor - _radius[j] - slack
				if above > 0.0:
					_point[j].y -= minf(0.0025, above * 0.14) * settle
	frame += 1


func _process_modification_with_delta(delta: float) -> void:
	if not active or player.assigned_animation != clip:
		return
	var sk: Skeleton3D = get_skeleton()
	if not _last.is_empty():
		sk.set_bone_pose_position(_id[0], _root)
		for id: int in _last:
			sk.set_bone_pose_rotation(id, _last[id])
		return
	var t: float = player.current_animation_position / player.current_animation_length
	# Один шаг симуляции за 1/60 с и до, и после касания. Берём позицию
	# проигрывателя, чтобы остановка при ударе не двигала частицы.
	var elapsed: float = maxf(0.0, t * duration - support_until)
	var goal: int = roundi(elapsed / STEP)
	if player.is_playing():
		_was_live = true
	elif not _was_live:
		goal = STEPS
	if t >= 0.999:
		goal = maxi(goal, frame + maxi(1, roundi(delta / STEP)))
	while frame < mini(goal, STEPS):
		_step()
	var weight: float = smoothstep(0.0, _takeover, elapsed)
	_apply(sk, weight, delta)
	# Частицы уже замерли, но кости догоняют их с ограниченной скоростью: позу запоминаем в конце записи.
	if frame == STEPS and (t >= 0.999 or not _was_live):
		if is_instance_valid(_pick):
			align_pick(_pick)
		_root = sk.get_bone_pose_position(_id[0])
		for id: int in _id:
			_last[id] = sk.get_bone_pose_rotation(id)
		for key: String in ["Spine", "Chest", "Neck", "LeftShoulder", "RightShoulder"]:
			var id: int = sk.find_bone(key)
			_last[id] = sk.get_bone_pose_rotation(id)


func _aim(sk: Skeleton3D, a: int, b: int, target: Vector3, weight: float) -> void:
	var pivot: Vector3 = sk.get_bone_global_pose(a).origin
	var current: Vector3 = sk.get_bone_global_pose(b).origin - pivot
	var aim: Vector3 = target - pivot
	if aim.length_squared() > 0.00001:
		var q: Quaternion = Quaternion(current.normalized(), aim.normalized())
		Pose.turn(sk, a, q, weight)


# Переход через 180° может сменить кратчайшую дугу интерполяции между
# клипом и рэгдоллом. Ограничиваем скорость основания цепочки.
func _smooth(sk: Skeleton3D, id: int, dt: float) -> void:
	var q: Quaternion = sk.get_bone_pose_rotation(id)
	if _previous.has(id):
		var last: Quaternion = _previous[id]
		var distance: float = last.angle_to(q)
		if distance > 0.0001:
			q = last.slerp(q, minf(dt * 10.0 / distance, 1.0)).normalized()
			sk.set_bone_pose_rotation(id, q)
	_previous[id] = q


func _apply(sk: Skeleton3D, weight: float, dt: float) -> void:
	var inv: Basis = axes.inverse()
	var hip: int = _id[0]
	var before: Vector3 = sk.get_bone_pose_position(hip)
	var next: Vector3 = before.lerp(inv * _point[0], weight)
	if _previous.has(hip):
		next = _root.move_toward(next, dt * 4.8)
	_root = next
	sk.set_bone_pose_position(hip, next)
	# Убираем остаточный поворот из клипа, чтобы шея не поворачивалась дважды.
	for key: String in ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder"]:
		var joint: int = sk.find_bone(key)
		var rest: Quaternion = sk.get_bone_rest(joint).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(joint, sk.get_bone_pose_rotation(joint).slerp(rest, weight))
	var spine: int = sk.find_bone("Spine")
	var up: Vector3 = (inv * (_point[1] - _point[0])).normalized()
	var across: Vector3 = (inv * (_point[9] - _point[12])).slide(up).normalized()
	var pelvis: Basis = Basis(across, up, across.cross(up)) * sk.get_bone_global_rest(hip).basis
	sk.set_bone_pose_rotation(hip, sk.get_bone_pose_rotation(hip).slerp(pelvis.get_rotation_quaternion(), weight))
	_smooth(sk, hip, dt)
	# Пока корпус почти вертикален, бедро опирается на колено или
	# выставленную вперёд стопу. Убираем опору по мере завала корпуса.
	var upright: float = (sk.get_bone_global_pose(hip).basis * sk.get_bone_global_rest(hip).basis.inverse()).y.y
	var support: float = smoothstep(0.12, 0.95, upright)
	var height: float = sk.motion_scale * (0.66 if _kneel else 0.48)
	var supported: float = _floor + 0.115 + (height - 0.115) * support
	if _root.y < supported:
		_root.y = supported
		sk.set_bone_pose_position(hip, _root)
	_aim(sk, spine, _id[1], inv * _point[1], weight)
	Limb.limit(sk, spine, 19.0)
	Limb.limit(sk, sk.find_bone("Chest"), 14.0)
	_aim(sk, _id[1], _id[2], inv * _point[2], weight)
	Limb.limit(sk, _id[1], 23.0)
	for key: String in ["Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder"]:
		_smooth(sk, sk.find_bone(key), dt)
	var settle: float = smoothstep(36.0, 60.0, frame)
	for i: int in _limbs.size():
		var a: int = 3 + i * 3
		var limb: Limb = _limbs[i]
		if limb.arm:
			Limb.limit(sk, sk.get_bone_parent(limb.first), 25.0)
		limb.solve(sk, inv * _point[a+1], inv * _point[a+2], weight, dt, axes, bounds, _floor, settle)
	# Освобождаем кисти и не оставляем стопы вертикально после потери опоры.
	for i: int in [5,8,11,14]:
		var id: int = _id[i]
		var q: Quaternion = sk.get_bone_rest(id).basis.get_rotation_quaternion()
		var release: float = lerpf(weight * 0.7, 1.0, settle) if i < 9 else weight * 0.7
		sk.set_bone_pose_rotation(id, sk.get_bone_pose_rotation(id).slerp(q, release))
	for side: String in ["Left", "Right"]:
		var foot: int = sk.find_bone(side + "Foot")
		var toes: int = sk.find_bone(side + "Toes")
		if toes < 0:
			continue
		var toe: Vector3 = sk.get_bone_global_pose(toes).origin
		var ankle: Vector3 = sk.get_bone_global_pose(foot).origin
		var flat: Vector3 = (toe - ankle).slide(Vector3.UP)
		if flat.length() > 0.01 and ankle.y < _floor + 0.095:
			var rise: float = clampf(toe.y, _floor + 0.028, _floor + 0.098) - ankle.y
			var target: Vector3 = ankle + flat.normalized() * 0.12 + Vector3.UP * rise
			_aim(sk, foot, toes, target, weight * smoothstep(24.0, 46.0, frame))
	for limb: Limb in _limbs:
		limb.rest_tip(sk, _floor, settle)
	for id: int in [5, 8, 11, 14]:
		Limb.limit(sk, _id[id], 38.0 if id < 9 else 43.0)
	var head: int = _id[2]
	var gaze: Vector3 = (sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()).z.normalized()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = inv * (cam.global_basis.z if cam != null else Vector3(1, 1, 1).normalized())
	var away: Vector3 = -across if eye.x > 0 else across
	var face_turn: Quaternion = Quaternion(gaze, (away - Vector3.UP * 0.25 - eye * 0.32).normalized())
	var turn: float = smoothstep(0.20, 0.68, float(frame) / 58.0) * smoothstep(-0.65, 0.25, gaze.y)
	turn *= minf(1.0, deg_to_rad(72.0) / maxf(face_turn.get_angle(), 0.001))
	Pose.turn(sk, sk.find_bone("Neck"), face_turn, turn * 0.38)
	Pose.turn(sk, head, face_turn, turn * 0.62)
	Limb.limit(sk, sk.find_bone("Neck"), 28.0)
	Limb.limit(sk, head, 45.0)
	for key: String in ["Neck", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		_smooth(sk, sk.find_bone(key), dt)
	# Пока опорная нога не успела сложиться, её контакт удерживает
	# вес всего тела. Отдаём высоту постепенно, не удлиняя голень.
	# И наоборот: ноги уже подогнулись, а таз ещё держится на высоте стойки — опускаем, чтобы тело не висело (#617).
	var lift: float = -HANG_MAX
	for i: int in [4, 5, 7, 8, 10, 11, 13, 14]:
		var y: float = sk.get_bone_global_pose(_id[i]).origin.y
		lift = maxf(lift, _floor + 0.036 - y)
	for side: String in ["Left", "Right"]:
		var toe: int = sk.find_bone(side + "Toes")
		if toe >= 0:
			lift = maxf(lift, _floor + 0.006 - sk.get_bone_global_pose(toe).origin.y)
	if lift < 0.0:
		var room: float = _root.y - _floor - 0.115
		for i: int in [1, 2, 3, 6]:
			room = minf(room, sk.get_bone_global_pose(_id[i]).origin.y - _floor - 0.10)
		lift = -clampf(room, 0.0, -lift)
	_lift = maxf(lift, _lift - dt * 2.8)
	sk.set_bone_pose_position(hip, _root + Vector3.UP * _lift)


## Область наведения вдоль туловища и ног, включая боковое скольжение у стены.
func align_pick(body: MeshInstance3D) -> bool:
	_pick = body
	if frame < STEPS:
		return false
	var feet: Vector3 = _point[11].lerp(_point[14], 0.5)
	var head: Vector3 = _point[2]
	var line: Vector3 = (head - feet).slide(Vector3.UP)
	var center: Vector3 = head.lerp(feet, 0.5)
	center.y = _floor + 0.18
	body.global_position = get_skeleton().global_position + center
	if not line.is_zero_approx():
		body.global_basis = Basis(Quaternion(Vector3.UP, line.normalized()))
	var capsule: CapsuleMesh = body.mesh as CapsuleMesh
	var length: float = maxf(0.7, line.length() + 0.28)
	if not is_equal_approx(capsule.height, length):
		capsule.height = length
	return true
