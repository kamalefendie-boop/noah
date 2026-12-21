extends RefCounted
## Позиционная динамика ткани. Координаты в метрах мира, фиксированный шаг.
const Pattern = preload("res://scenes/fabric_map.gd")
const STEP: float = 1.0 / 60.0
const FLOOR: float = 0.012
var preserve_pose: bool = false
var pattern: Pattern
var points: PackedVector3Array
var _past: PackedVector3Array
var _goal: PackedVector3Array
var _contacts: PackedVector3Array
var _limit: PackedFloat32Array
var _links: PackedVector4Array
var _time: float = 0.0
var _thickness: float
var _friction: float
var _return: float
var _free: int
var _quiet: int = 0
var _still: int = 0
var _delta: PackedVector3Array


func _init(layout: Pattern) -> void:
	pattern = layout
	_free = layout.columns
	_thickness = minf(0.048, (layout.cut[0] - layout.cut[1]) / (layout.rows - 1) * 0.52)
	_friction = 0.956 if layout.skirt or not layout.loop else 0.928
	_return = 0.012 if layout.skirt or not layout.loop else 0.034
	_delta.resize(72)
	for i: int in layout.rest.size():
		var c: int = i % _free
		var r: int = i / _free
		var v: float = float(r) / (layout.rows - 1)
		_limit.append(layout.cut[5] * v)
		var right: int = r * _free + (c + 1) % _free
		if r > 0:
			_link(i, i - _free, 0.86)
		if layout.loop or c + 1 < _free:
			_link(i, right, 0.77)
			if r > 0:
				# Две диагонали отвечают за сдвиг полотна.
				_link(i, right - _free, 0.33)
				_link(right, i - _free, 0.33)
		# Более мягкие связи через одну точку сопротивляются перегибу.
		if layout.loop or c + 2 < _free:
			_link(i, r * _free + (c + 2) % _free, 0.13)
		if r > 1:
			_link(i, i - _free * 2, 0.17)


func _link(a: int, b: int, k: float) -> void:
	if a < _free and b < _free:
		return
	_links.append(Vector4(a, b, pattern.rest[a].distance_to(pattern.rest[b]), k))


func reset(target: PackedVector3Array) -> void:
	points = target.duplicate()
	_past = target.duplicate()
	_goal = target.duplicate()
	_delta.fill(Vector3.ZERO)
	_time = 0.0
	_quiet = 0
	_still = 0


func advance(dt: float, target: PackedVector3Array, body: PackedVector3Array, room: Rect2) -> bool:
	if points.is_empty() or dt > 0.15 or _center(_goal).distance_squared_to(_center(target)) > 0.64:
		reset(target)
		return true
	_time += maxf(dt, 0.0)
	var steps: int = mini(5, floori(_time / STEP + 0.00001))
	if steps == 0:
		return false
	_time = maxf(0.0, _time - steps * STEP)
	var changed: bool = _contacts.size() != body.size()
	if not changed:
		for i: int in body.size():
			if body[i].distance_squared_to(_contacts[i]) > 0.000001:
				changed = true
				break
	for i: int in points.size():
		if target[i].distance_squared_to(_goal[i]) > 0.000001:
			changed = true
			break
	if _quiet >= 12 and not changed:
		return false
	if changed:
		_contacts = body.duplicate()
		_still = 0
		_quiet = 0
	else:
		_still += steps
	for tick: int in steps:
		var t: float = float(tick + 1) / steps
		var guide: PackedVector3Array = target
		if tick + 1 < steps:
			guide = _goal.duplicate()
			for i: int in points.size():
				guide[i] = _goal[i].lerp(target[i], t)
		_step(guide, body, room)
	_goal = target
	var motion: float = 0.0
	for i: int in range(_free, points.size()):
		_delta[i] = points[i] - target[i]
		motion = maxf(motion, points[i].distance_squared_to(_past[i]))
	# Ограничиваем градиент добавочного смещения, иначе соседние складки
	# при противоположном движении ног растягивают рисунок поверх скиннинга.
	for pass_id: int in 2:
		for link: Vector4 in _links:
			if link.w < 0.7:
				continue
			var a: int = int(link.x)
			var b: int = int(link.y)
			var d: Vector3 = _delta[a] - _delta[b]
			var limit: float = link.z * 0.38
			if d.length_squared() <= limit * limit:
				continue
			var correction: Vector3 = d - d.limit_length(limit)
			if a >= _free:
				_delta[a] -= correction * (1.0 if b < _free else 0.5)
			if b >= _free:
				_delta[b] += correction * (1.0 if a < _free else 0.5)
	_quiet = _quiet + 1 if motion < 0.00000012 else 0
	return true


func _center(pose: PackedVector3Array) -> Vector3:
	return pose[0].lerp(pose[_free / 2 if pattern.loop else _free - 1], 0.5)


func _step(target: PackedVector3Array, body: PackedVector3Array, room: Rect2) -> void:
	var damping: float = lerpf(_friction, 0.69, smoothstep(14.0, 40.0, _still))
	for i: int in _free:
		points[i] = target[i]
	for i: int in range(_free, points.size()):
		var p: Vector3 = points[i]
		var velocity: Vector3 = (p - _past[i]) * (damping if p.y > FLOOR + 0.002 else 0.53)
		_past[i] = p
		points[i] = p + velocity + Vector3.DOWN * (9.81 * STEP * STEP) + (target[i] - p) * _return
	for iteration: int in 3:
		for link: Vector4 in _links:
			var a: int = int(link.x)
			var b: int = int(link.y)
			var d: Vector3 = points[b] - points[a]
			var length: float = d.length()
			if length < 0.00001:
				continue
			d *= (length - link.z) * link.w / length
			if a < _free:
				points[b] -= d
			elif b < _free:
				points[a] += d
			else:
				points[a] += d * 0.5
				points[b] -= d * 0.5
		if iteration == 1 and (pattern.skirt or not pattern.loop):
			_folds()
		for i: int in range(_free, points.size()):
			var p: Vector3 = points[i]
			p = target[i] + (p - target[i]).limit_length(_limit[i])
			if iteration != 0:
				# Туловище и ноги представлены капсулами текущей позы.
				for j: int in range(0, body.size(), 3):
					var axis: Vector3 = body[j + 1]
					var from: Vector3 = p - body[j]
					var nearest: Vector3 = body[j] + axis * clampf(from.dot(axis) * body[j + 2].y, 0.0, 1.0)
					var radial: Vector3 = p - nearest
					var radius: float = body[j + 2].x
					if radial.length_squared() < radius * radius:
						if radial.length_squared() < 0.00000001:
							radial = axis.cross(Vector3.RIGHT if absf(axis.normalized().x) < 0.8 else Vector3.UP)
							if radial.is_zero_approx():
								radial = Vector3.BACK
						p = nearest + radial.normalized() * radius
				p = target[i] + (p - target[i]).limit_length(_limit[i] + 0.024)
			# У живого бойца ограничиваем размах относительно опоры каждой
			# точки. Для упавшего тела остаются строгие границы места падения.
			var lo: Vector2 = room.position
			var hi: Vector2 = room.end
			if preserve_pose:
				var anchor := Vector2(target[i].x, target[i].z)
				lo = lo.min(anchor)
				hi = hi.max(anchor)
			p.x = clampf(p.x, lo.x, hi.x)
			p.z = clampf(p.z, lo.y, hi.y)
			p.y = maxf(p.y, FLOOR)
			points[i] = p


## Разводим несмежные участки при складывании длинного полотна.
func _folds() -> void:
	for i: int in range(_free, points.size()):
		for j: int in range(i - _free - 1):
			var d: Vector3 = points[i] - points[j]
			if d.length_squared() < _thickness * _thickness:
				var push: Vector3 = d.normalized() * (_thickness - d.length())
				points[i] += push * (1.0 if j < _free else 0.5)
				if j >= _free:
					points[j] -= push * 0.5
