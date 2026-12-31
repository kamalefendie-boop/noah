extends RefCounted
const Pose = preload("res://scenes/cast_pose.gd")
## Ограничения в системе координат исходной модели. Оси импортированных
## костей у разных моделей не совпадают даже у парных рук и ног.
const LEG_MIN: Vector4 = Vector4(-0.47, -0.25, -0.69, 0.035)
const LEG_MAX: Vector4 = Vector4(2.07, 0.94, 0.69, deg_to_rad(136.0))
const ARM_MIN: Vector4 = Vector4(-0.97, -0.38, -1.32, 0.035)
const ARM_MAX: Vector4 = Vector4(2.56, 1.66, 1.32, deg_to_rad(143.0))
var _low: Vector4
var _high: Vector4
var first: int
var joint: int
var tip: int
var arm: bool
var _a: float
var _b: float
var _base: Basis
var _end: Basis
var _side: float
var _last: Vector4
var _visible: Vector4
var _kneel: bool
var _started: bool = false
var _planted: Vector3
var _sole: Vector3
var _edge: int


func _init(sk: Skeleton3D, upper: int, lower: int, distal: int, is_arm: bool, kneel: bool) -> void:
	first = upper
	joint = lower
	tip = distal
	arm = is_arm
	_kneel = kneel
	_low = ARM_MIN if arm else LEG_MIN
	_high = ARM_MAX if arm else LEG_MAX
	_side = 1.0 if String(sk.get_bone_name(first)).begins_with("Left") else -1.0
	var root: Transform3D = sk.get_bone_global_rest(first)
	var middle: Transform3D = sk.get_bone_global_rest(joint)
	var end: Transform3D = sk.get_bone_global_rest(tip)
	_a = root.origin.distance_to(middle.origin)
	_b = middle.origin.distance_to(end.origin)
	_base = _down(middle.origin - root.origin) * root.basis
	_end = _down(end.origin - middle.origin) * middle.basis
	var side: String = "Left" if _side > 0 else "Right"
	_edge = sk.find_bone(side + ("MiddleProximal" if arm else "Toes"))
	if _edge >= 0:
		_sole = _down(end.origin - middle.origin) * (sk.get_bone_global_rest(_edge).origin - end.origin)


## Приводим оба звена к опущенной прямой конечности. Направление носа +Z.
static func _down(segment: Vector3) -> Basis:
	var up: Vector3 = -segment.normalized()
	var right: Vector3 = up.cross(Vector3.BACK).normalized()
	return Basis(right, up, right.cross(up)).transposed()


## Исправляем локальный поворот относительно позы покоя, сохраняя масштаб.
static func limit(sk: Skeleton3D, id: int, degrees: float) -> void:
	var rest: Quaternion = sk.get_bone_rest(id).basis.get_rotation_quaternion()
	var q: Quaternion = sk.get_bone_pose_rotation(id)
	var angle: float = rest.angle_to(q)
	if angle > deg_to_rad(degrees):
		sk.set_bone_pose_rotation(id, rest.slerp(q, deg_to_rad(degrees) / angle).normalized())


## Поворот вокруг оси, минимизирующий расстояние до цели в плоскости сгиба.
static func _adjust(axis: Vector3, v: Vector3, goal: Vector3, bias: float) -> float:
	var a: Vector3 = v.slide(axis)
	return atan2(axis.dot(a.cross(goal)), a.dot(goal) + bias)


## Четыре угла — подъём, отведение, разворот всей конечности и один
## шарнир. Кисть/стопа задаёт цель, а локоть/колено задаёт сторону сгиба.
func solve(sk: Skeleton3D, middle: Vector3, end: Vector3, weight: float, dt: float, axes: Basis, room: Rect2, floor_y: float, settle: float) -> void:
	var root: Vector3 = sk.get_bone_global_pose(first).origin
	var parent: int = sk.get_bone_parent(first)
	var local: Basis = sk.get_bone_global_rest(parent).basis
	var from_pose: Basis = local * sk.get_bone_global_pose(parent).basis.inverse()
	var m: Vector3 = from_pose * (sk.get_bone_global_pose(joint).origin.lerp(middle, weight) - root)
	var distal: Vector3 = sk.get_bone_global_pose(tip).origin.lerp(end, weight)
	if not arm:
		# При смене стойки на запись падения стопа не должна перескакивать
		# на другую сторону таза. Оставляем опору до начала сгиба колена.
		if not _started:
			_planted = distal
		var pin: float = 1.0 - smoothstep(.03, .54, weight)
		pin *= 1.0 - smoothstep(.11, .22, _planted.y - floor_y)
		distal = distal.lerp(_planted, pin)
	var e: Vector3 = from_pose * (distal - root)
	var to_map: Basis = axes * from_pose.inverse()
	var origin: Vector3 = axes * root
	m += to_map.transposed() * _correction(origin + to_map * m, room, floor_y, 0.075)
	e += to_map.transposed() * _correction(origin + to_map * e, room, floor_y, 0.061)
	var flex: float = -1.0 if arm else 1.0
	var bend: float = acos(clampf((e.length_squared() - _a*_a - _b*_b) / (2.0*_a*_b), -1.0, 1.0))
	var pitch: float = 0.1
	var spread: float = 0.15
	var roll: float = 0.0
	var stiffness: float = _b * _b
	for iteration: int in 8:
		var lift: Basis = Basis(Vector3.LEFT, pitch)
		var upper: Basis = lift * Basis(Vector3.BACK, _side * spread)
		var elbow: Vector3 = upper * Vector3.DOWN * _a
		var lower: Vector3 = upper * Basis(Vector3.UP, roll) * Basis(Vector3.RIGHT, flex * bend) * Vector3.DOWN * _b
		var turn: float = _adjust(upper.y, lower, e - elbow, stiffness * 0.12)
		roll = clampf(roll + turn * 0.8, _low.z, _high.z)
		var frame: Basis = upper * Basis(Vector3.UP, roll)
		lower = frame * Basis(Vector3.RIGHT, flex * bend) * Vector3.DOWN * _b
		bend += flex * _adjust(frame.x, lower, e - elbow, stiffness * 0.20) * 0.75
		bend = clampf(bend, _low.w, _high.w)
		var wrist: Vector3 = elbow + frame * Basis(Vector3.RIGHT, flex * bend) * Vector3.DOWN * _b
		# Общий поворот приближает обе точки, не разрывая цепь.
		var cross: Vector3 = elbow.cross(m) + wrist.cross(e)
		var axis: Vector3 = lift.z
		var norm: float = elbow.slide(axis).dot(m) + wrist.slide(axis).dot(e) + stiffness * 0.35
		var change: float = clampf(atan2(axis.dot(cross), norm), -0.48, 0.48)
		spread = clampf(spread + _side * change, _low.y, _high.y)
		axis = Vector3.LEFT
		norm = elbow.slide(axis).dot(m) + wrist.slide(axis).dot(e) + stiffness * 0.35
		pitch += clampf(atan2(axis.dot(cross), norm), -0.48, 0.48)
		pitch = clampf(pitch, _low.x, _high.x)
	var angles: Vector4 = Vector4(pitch, spread, roll, bend)
	if not arm:
		# В положении лицом вниз сгиб колена поднимает пятку, а не
		# проталкивает бедро под землю. При потере опоры выпрямляем ноги.
		var prone: float = smoothstep(0.06, 0.52, -to_map.z.y)
		# При опускании таза колени либо уходят вперёд, либо остаются
		# под бёдрами при падении на живот. Начинаем с доступной опоры.
		if _kneel:
			prone = maxf(prone, smoothstep(0.0, 0.6, weight))
		var low: float = 1.0 - smoothstep(0.15, 0.52, origin.y - floor_y)
		var upright: float = smoothstep(0.16, 0.85, to_map.y.y)
		var support: float = low * upright
		var knee: float = atan2(to_map.y.y, absf(to_map.z.y))
		angles.x = lerpf(angles.x, maxf(angles.x, knee + 0.24), support * (1.0 - prone))
		angles.w = lerpf(angles.w, minf(angles.w, 0.72), support * (1.0 - prone))
		angles.x = lerpf(angles.x, clampf(0.14 - knee, -0.32, 0.07), prone)
		angles.y = lerpf(angles.y, clampf(angles.y, 0.04, 0.43), prone)
		angles.z = lerpf(angles.z, -0.22 * _side, prone)
		angles.w = lerpf(angles.w, clampf(angles.w, 0.10 + upright * 1.26, 0.22 + upright * 1.55), prone)
	angles = _support(angles, to_map, origin, room, floor_y, flex)
	if _started:
		var delta: Vector4 = angles - _last
		var step: float = dt * lerpf(7.0, 14.0, smoothstep(.3, .9, weight))
		if delta.length() > step:
			angles = _last + delta.normalized() * step
	_last = angles
	# Ограничение касается и проекции. В углу ближайшая допустимая
	# поза может резко сменить сторону относительно прошлого кадра.
	angles = _support(angles, to_map, origin, room, floor_y, flex)
	if settle > 0.0:
		var grounded: Vector4 = _ground(angles, to_map, origin, room, floor_y, flex, settle)
		angles = angles.lerp(grounded, settle)
	if _started:
		var motion: Vector4 = angles - _visible
		var rate: float = lerpf(8.0, 17.0, smoothstep(.45, .98, weight))
		angles = _visible + motion * minf(1.0, dt * rate / maxf(motion.length(), 0.00001))
		# В начале опоры часть оставшегося движения направляем на
		# освобождение стопы. Предел скорости действует и здесь; чем глубже стопа, тем он выше:
		# иначе нога, не успев сложиться, подбрасывала бы всё тело (#617).
		if not arm:
			var stance: Basis = to_map * Basis(Vector3.LEFT, angles.x) * Basis(Vector3.BACK, _side * angles.y)
			var calf: Basis = stance * Basis(Vector3.UP, angles.z) * Basis(Vector3.RIGHT, angles.w)
			var heel: float = origin.y - stance.y.y * _a - calf.y.y * _b
			if heel < floor_y - 0.025:
				var release: Vector4 = _support(angles, to_map, origin, room, floor_y, flex) - angles
				angles += release * minf(1.0, dt * (8.0 + 60.0 * (1.0 - settle) * (floor_y - 0.025 - heel)) / maxf(release.length(), 0.00001))
	_visible = angles
	_started = true
	var orientation: Basis = Basis(Vector3.LEFT, angles.x) * Basis(Vector3.BACK, _side * angles.y) * Basis(Vector3.UP, angles.z)
	var first_pose: Basis = local.inverse() * orientation * _base
	var second_pose: Basis = _base.inverse() * Basis(Vector3.RIGHT, flex * angles.w) * _end
	sk.set_bone_pose_rotation(first, first_pose.get_rotation_quaternion())
	sk.set_bone_pose_rotation(joint, second_pose.get_rotation_quaternion())


## В углу изогнутая рука иногда упирается в стену и поднимает корпус.
## Ищем опору с более свободным локтем, сохраняя сторону и длину звеньев.
func _ground(q: Vector4, space: Basis, root: Vector3, room: Rect2, floor_y: float, flex: float, settle: float) -> Vector4:
	var best: Vector4 = q
	var error: float = INF
	# После касания сначала ищем опору рядом с предыдущей позой.
	var resting: bool = _started and settle >= 0.8
	for attempt: int in 8:
		var candidate: Vector4 = q
		match attempt:
			0: candidate = _visible if resting else q
			1: candidate = _visible if _started and not resting else q
			2: candidate.w = 0.06
			3: candidate = Vector4(0.0, 0.14, 0, 0.08)
			4: candidate = Vector4(0.0, 0.53, _side * 0.55, 0.26)
			5: candidate = Vector4(0.0, 0.28, -_side * 0.55, 0.26)
			6: candidate = Vector4(-0.2, 0.02, -_side * 0.90, 0.7).clamp(_low, _high)
			7: candidate = Vector4(0.1, 0.16, _side * 1.1, 0.6).clamp(_low, _high)
		candidate = _support(candidate, space, root, room, floor_y, flex, true)
		var upper: Basis = space * Basis(Vector3.LEFT, candidate.x) * Basis(Vector3.BACK, _side * candidate.y)
		var lower: Basis = upper * Basis(Vector3.UP, candidate.z) * Basis(Vector3.RIGHT, flex * candidate.w)
		var mid: Vector3 = root - upper.y * _a
		var end: Vector3 = mid - lower.y * _b
		var gap: float = absf(end.y - floor_y - _height(lower))
		var score: float = gap + _correction(mid, room, floor_y, 0.052).length() * 2.0
		score += _correction(end, room, floor_y, 0.037).length()
		if arm:
			score += maxf(0.0, mid.y - end.y - _b * 0.56)
			score += maxf(0.0, floor_y + 0.047 - mid.y) * 8.0
		if resting:
			score += maxf(0.0, candidate.distance_to(_visible) - 0.18) * 0.03
		if score < error:
			error = score
			best = candidate
		if error < 0.005:
			break
	return best


func _height(lower: Basis) -> float:
	var v: Vector3 = lower * _sole
	if not arm:
		return maxf(0.058, 0.026 - v.y)
	# При почти вертикальном предплечье опорой становится сама ладонь.
	# Учитываем доступный сгиб кисти, иначе пальцы уйдут в землю.
	var reach: float = -v.y * cos(deg_to_rad(32.0)) - v.slide(Vector3.UP).length() * sin(deg_to_rad(32.0))
	return maxf(0.040, 0.023 + reach)


## Мягко доводим край ладони или носок, не меняя длину костей.
func rest_tip(sk: Skeleton3D, floor_y: float, settle: float) -> void:
	if _edge < 0 or settle <= 0.0:
		return
	var start: Vector3 = sk.get_bone_global_pose(tip).origin
	var v: Vector3 = sk.get_bone_global_pose(_edge).origin - start
	var flat: Vector3 = v.slide(Vector3.UP)
	var length: float = v.length()
	if flat.length_squared() < 0.000001:
		return
	var y: float = floor_y + (0.023 if arm else 0.026) - start.y
	if not arm and start.y <= floor_y + 0.065:
		y = maxf(y, v.y)
	y = clampf(y, -length, length)
	var goal: Vector3 = flat.normalized() * sqrt(maxf(0.0, length * length - y * y)) + Vector3.UP * y
	Pose.turn(sk, tip, Quaternion(v.normalized(), goal.normalized()), settle)


static func _correction(p: Vector3, room: Rect2, floor_y: float, pad: float) -> Vector3:
	return Vector3(clampf(p.x, room.position.x + pad, room.end.x - pad) - p.x,
			maxf(0.0, floor_y + pad - p.y), clampf(p.z, room.position.y + pad, room.end.y - pad) - p.z)


## Проекция на пол и стены в пространстве разрешённых углов. Простая
## коррекция позиции голени здесь снова согнула бы колено поперёк.
## Когда локоть или колено уже лежит, опускаем свободный конец цепи.
## Исключаем из шага направление, которое продавило бы опорный сустав.
func _support(q: Vector4, space: Basis, root: Vector3, room: Rect2, floor_y: float, flex: float, ground: bool = false) -> Vector4:
	for iteration: int in (24 if ground else 10):
		var lift: Basis = space * Basis(Vector3.LEFT, q.x)
		var upper: Basis = lift * Basis(Vector3.BACK, _side * q.y)
		var mid: Vector3 = -upper.y * _a
		var frame: Basis = upper * Basis(Vector3.UP, q.z)
		var lower: Basis = frame * Basis(Vector3.RIGHT, flex * q.w)
		var distal: Vector3 = -lower.y * _b
		var end: Vector3 = mid + distal
		var pad: float = 0.043 if arm else 0.065 + 0.056 * smoothstep(0.0, 0.85, -space.z.y)
		var dm: Vector3 = _correction(root + mid, room, floor_y, 0.062)
		var de: Vector3 = _correction(root + end, room, floor_y, pad)
		if ground:
			de.y = floor_y + _height(lower) - root.y - end.y
			# В углу даём локтю лечь ближе к стене, сохранив
			# полную толщину опоры со стороны пола.
			if arm and iteration >= 12:
				var edge: Vector3 = _correction(root + mid, room, floor_y, 0.050)
				dm = Vector3(edge.x, dm.y, edge.z)
		var touch_end: bool = dm.length_squared() < de.length_squared()
		var correction: Vector3 = de if touch_end else dm
		var depth: float = correction.length()
		if depth < 0.0005:
			break
		var normal: Vector3 = correction / depth
		var torque: Vector3 = (end if touch_end else mid).cross(normal)
		var slope: Vector4 = Vector4(-space.x.dot(torque), _side * lift.z.dot(torque), 0, 0)
		if touch_end:
			slope.z = upper.y.dot(torque)
			slope.w = flex * frame.x.dot(distal.cross(normal))
			if ground and root.y + mid.y < floor_y + 0.064:
				var lever: Vector3 = mid.cross(Vector3.UP)
				var support: Vector4 = Vector4(-space.x.dot(lever), _side * lift.z.dot(lever), 0, 0).normalized()
				slope -= support * minf(0.0, slope.dot(support))
		for j: int in 4:
			if (q[j] <= _low[j] and slope[j] < 0.0) or (q[j] >= _high[j] and slope[j] > 0.0):
				slope[j] = 0.0
		if slope.length_squared() < 0.000001:
			break
		q = (q + slope * minf(depth / slope.length_squared(), 0.23 / slope.length())).clamp(_low, _high)
	return q
