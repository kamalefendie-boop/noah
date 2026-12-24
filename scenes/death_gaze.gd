class_name DeathGaze
extends RefCounted
## Последний взгляд Ноя: в начале падения камера глаз держит лицо убийцы, потом отпускает — дальше Ной
## видит своё тело (OwnBody). Только показ. Лицо надвигается: камера плавно подходит к нему и возвращается к глазам.
## Убийца — по записи смерти (Head.last_death: by, hit) среди фигур последнего мига. Не нашёлся или стоит
## за спиной — взгляда нет: Ной его не видел.

## Секунды анимации падения: взгляд с самого начала на убийце, держится, отпускает.
const KEEP: float = 0.62
const LEAVE: float = 0.95
## Дальше этого угла от взгляда Ноя убийцы не видно (градусы).
const LIMIT: float = 100.0
## Разброс направления удара (косинус) и дальность, если убийца известен только по стороне удара.
const SIDE: float = 0.7
const REACH: float = 14.0
const FACE: float = 1.6
## Дрожь взгляда, градусы: толчок от удара; мелкая дрожь — в начале и к концу, когда силы уходят; крен.
const KICK: float = 6.0
const SHIVER: float = 0.8
const SHIVER_END: float = 2.4
const ROLL: float = 1.6
## Убийца перед Ноем: камера выходит ему навстречу, чтобы удар пришёлся в неё, и опускается к его лицу —
## у гоблина сверху виден один шлем. REACH_AT — от лица до глаз по земле (м) в миг удара, CLOSE — к концу взгляда.
const REACH_AT: float = 0.92
const CLOSE: float = 0.74
const SINK: float = 0.06
const FAR: float = 3.2
## Секунда падения, когда удар достаёт Ноя: до неё виден замах, с неё взгляд дёргается. Это настоящие
## секунды (в монтаже — миг memory.impact); в секундах анимации — hit: повторная смерть идёт быстрее.
const HIT: float = 0.23

var _who: Node3D = null
var hit: float = HIT * 0.6


func clear() -> void:
	_who = null


## Найти убийцу. people и units — словари вида {код: {node}}; from — где глаза; look — куда смотрит Ной.
func pick(death: Dictionary, people: Dictionary, units: Dictionary, from: Vector3, look: Vector3) -> void:
	_who = null
	if death.is_empty():
		return
	var by: String = Head.death_by_of(death)
	for all: Dictionary in [units, people]:
		if all.has(by):
			_take(all[by]["node"] as Node3D, from, look)
			return
	var blow: Array = death.get("hit", [])
	if blow.size() < 2:
		return
	var side: Vector3 = Vector3(float(blow[0]) - float(death.get("x", blow[0])), 0.0, float(blow[1]) - float(death.get("y", blow[1])))
	if side.is_zero_approx():
		return
	side = side.normalized()
	var best: float = REACH
	var found: Node3D = null
	var codes: Array = units.keys()
	codes.sort()
	for uid: Variant in codes:
		var node: Node3D = units[uid]["node"] as Node3D
		var way: Vector3 = (node.global_position - from) * Vector3(1.0, 0.0, 1.0)
		if node.is_visible_in_tree() and way.length() < best and way.normalized().dot(side) >= SIDE:
			best = way.length()
			found = node
	_take(found, from, look)


func _take(node: Node3D, from: Vector3, look: Vector3) -> void:
	if node == null or not node.is_visible_in_tree():
		return
	var way: Vector3 = (face_of(node) - from).normalized()
	if rad_to_deg(look.angle_to(way)) <= LIMIT:
		_who = node


## Лицо фигуры: кость головы модели; у капсулы — на высоте лица взрослого.
static func face_of(node: Node3D) -> Vector3:
	for found: Node in node.find_children("*", "Skeleton3D", true, false):
		var sk: Skeleton3D = found
		for bone: String in ["Head", "mixamorig_Head", "mixamorig:Head"]:
			var i: int = sk.find_bone(bone)
			if i >= 0:
				return sk.to_global(sk.get_bone_global_pose(i).origin) + Vector3.UP * 0.08
	return node.global_position + Vector3.UP * FACE


## Насколько взгляд на убийце на секунде t анимации падения (0..1).
static func weight(t: float) -> float:
	return 1.0 - smoothstep(KEEP, LEAVE, t)


## Дрожь на секунде t (градусы: вверх-вниз, вбок, крен). Чистая функция: повтор показа тот же.
static func tremor(t: float, from: float = 0.0) -> Vector3:
	var after: float = maxf(t - from, 0.0)
	var kick: float = KICK * exp(-after * 7.0) * sin(after * 36.0)
	var weak: float = lerpf(SHIVER, SHIVER_END, smoothstep(0.1, LEAVE, t))
	return Vector3(kick + weak * (0.6 * sin(t * 37.0 + 0.7) + 0.4 * sin(t * 53.0)),
			weak * (0.6 * sin(t * 31.0) + 0.4 * sin(t * 47.0 + 1.3)),
			ROLL * sin(t * 19.0 + 2.0) * smoothstep(0.0, 0.4, t))


## Повернуть точку глаз к лицу убийцы. calm — без дрожи («Спокойный флешбек»).
func aim(eye: Node3D, t: float, calm: bool = false) -> void:
	var w: float = weight(t)
	if w <= 0.0 or not is_instance_valid(_who):
		return
	var face: Vector3 = face_of(_who)
	eye.global_position = eye.global_position.lerp(stand(face, eye.global_position, t, hit), w)
	var way: Vector3 = face - eye.global_position
	if way.length() < 0.05 or absf(way.normalized().dot(Vector3.UP)) > 0.98:
		return
	var there: Quaternion = Basis.looking_at(way, Vector3.UP).get_rotation_quaternion()
	var scale: Vector3 = eye.global_basis.get_scale()
	var now: Quaternion = eye.global_basis.get_rotation_quaternion()
	var shake: Vector3 = Vector3.ZERO if calm else tremor(t, hit) * w
	eye.global_basis = (Basis(now.slerp(there, w)) * Basis.from_euler(shake * PI / 180.0)).scaled_local(scale)


## Лицо убийцы — чтобы лежащий Ной видел его над своим телом; нет убийцы — Vector3.INF.
func killer_face() -> Vector3:
	return face_of(_who) if active() else Vector3.INF


## Где камера перед лицом убийцы на секунде t. Дальний убийца (стрела) к себе не подтягивает.
static func stand(face: Vector3, eye: Vector3, t: float, from: float) -> Vector3:
	var flat: Vector3 = (eye - face) * Vector3(1.0, 0.0, 1.0)
	if flat.length() < 0.05 or flat.length() > FAR:
		return eye
	var gap: float = minf(flat.length(), lerpf(REACH_AT, CLOSE, smoothstep(from, KEEP, t)))
	return Vector3(face.x, minf(eye.y, face.y) - SINK, face.z) + flat.normalized() * gap


func is_on(node: Node3D) -> bool:
	return active() and _who == node


func active() -> bool:
	return is_instance_valid(_who)
