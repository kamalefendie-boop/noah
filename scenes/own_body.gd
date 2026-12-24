class_name OwnBody
extends RefCounted
## Тело Ноя для камеры глаз на время смерти: та же модель без головы и шеи. Точка глаз стоит перед лицом, и при
## взгляде на себя кадр закрывали бы волосы. Прежняя модель уходит на слой, которого камера глаз не видит;
## главный вид не меняется — копия совпадает с ней точка в точку. Только показ.
## Здесь же взгляд на себя. Падая назад, Ной видит взлетевшие ноги и руку, а с земли — своё тело до ступней;
## падая вперёд — руку, на которую падает, и она же остаётся перед глазами.

const CUT: Array[String] = ["Head", "Neck"]
## Доля веса головы и шеи, с которой точка сетки считается головой.
const SHARE: float = 0.5
const KEEP_FORMAT: int = (0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE) | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS

## Секунды анимации падения: взгляд на себя приходит (после убийцы — позже), голова ложится, дрожь стихает.
const TURN: float = 0.28
const FROM_START: float = 0.15
const FROM_KILLER: float = 0.62
const LIE: float = 1.15
const REST: float = 1.55
## Над головой лежащего (м): отсюда видно тело до ступней. Вперёд — отход от лица к голове (доля) и порог высоты.
const ABOVE: float = 0.28
## Взгляд чуть выше ступней: за своим телом Ной видит того, кто над ним стоит.
const BEYOND: float = 0.2
## Середина взгляда между лицом убийцы и своими ступнями: доля от лица, в этих пределах (градусы) —
## ближе в кадр не войдёт своё тело, дальше край экрана срежет убийце голову (чем он ближе, тем она больше: HEAD, м).
const OVER: float = 0.62
const OVER_MIN: float = 18.0
const OVER_MAX: float = 24.0
const HEAD: float = 0.38
const BACK_OFF: float = 0.6
const LOW: float = 0.12
const PALM: float = 0.09
const ARM_AWAY: float = 0.46
## Своё тело светлее чужих теней: руку и ноги надо узнать.
const SHOW: float = 0.62
const RIM: float = 0.30
const LIMBS: Array[String] = ["Head", "RightHand", "LeftHand", "LeftFoot", "RightFoot", "Hips", "UpperChest"]

static var _cache: Dictionary = {}
var _copies: Array[MeshInstance3D] = []
var _hidden: Dictionary = {}
## Места частей тела после всех поправок позы: поза скелета вне обработки их не знает.
var _limbs: Dictionary = {}
var _hand: LastSightHand = null
var _skin: Array[ShaderMaterial] = []


## Показать тело без головы. Второй вызов ничего не меняет.
func show(sk: Skeleton3D) -> void:
	if sk == null or not _limbs.is_empty():
		return
	for bone: String in LIMBS:
		if sk.find_bone(bone) >= 0:
			var place: BoneAttachment3D = BoneAttachment3D.new()
			place.name = "Own" + bone
			place.bone_name = bone
			sk.add_child(place)
			_limbs[bone] = place
	_hand = LastSightHand.new()
	_hand.name = "OwnHand"
	sk.add_child(_hand)
	for body: MeshInstance3D in _bodies(sk):
		var bare: ArrayMesh = _headless(body, sk)
		if bare == null:
			continue
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.name = "OwnBody"
		copy.mesh = bare
		copy.skin = body.skin
		copy.transform = body.transform
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.layers = 1 << (LastSight.EYE_LAYER - 1)
		body.get_parent().add_child(copy)
		copy.skeleton = copy.get_path_to(sk)
		for i: int in bare.get_surface_count():
			var mat: ShaderMaterial = LastSight.shade_of(body.get_active_material(i), SHOW, RIM)
			copy.set_surface_override_material(i, mat)
			_skin.append(mat)
		_copies.append(copy)
		_hidden[body] = body.layers
		body.layers = 1 << (WorldView.DARK_LAYER - 1)


## Собрать копию заранее, при загрузке модели: в миг смерти это был бы заметный рывок.
static func prepare(sk: Skeleton3D) -> void:
	for body: MeshInstance3D in _bodies(sk):
		_headless(body, sk)


static func _bodies(sk: Skeleton3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in sk.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = node
		if body.mesh == null or body.skin == null or body.layers == 0 or body.get_node_or_null(body.skeleton) != sk:
			continue
		if body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue  # заготовка для тени: глазам не видна
		found.append(body)
	return found


func clear() -> void:
	for copy: MeshInstance3D in _copies:
		if is_instance_valid(copy):
			copy.queue_free()
	for bone: String in _limbs:
		if is_instance_valid(_limbs[bone]):
			(_limbs[bone] as Node).queue_free()
	_limbs.clear()
	if is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null
	for body: Variant in _hidden:
		if is_instance_valid(body):
			(body as MeshInstance3D).layers = int(_hidden[body])
	_copies.clear()
	_skin.clear()
	_hidden.clear()


## Насколько взгляд на себе на секунде t: сначала Ной смотрит на убийцу, если видел его.
static func weight(t: float, saw_killer: bool) -> float:
	var start: float = FROM_KILLER if saw_killer else FROM_START
	return smoothstep(start, start + TURN, t)


## Насколько голова уже легла (0..1): место глаз переходит к виду вдоль тела, дрожь стихает.
static func rest(t: float) -> float:
	return smoothstep(LIE, REST, t)


## Повернуть и подвинуть точку глаз к своему телу. killer — лицо убийцы или Vector3.INF, если Ной его не видел. floor_y — земля под Ноем.
func look(eye: Node3D, t: float, back: bool, killer: Vector3, floor_y: float, calm: bool = false) -> void:
	if is_instance_valid(_hand):
		_hand.t = t
	var saw_killer: bool = killer.is_finite()
	var w: float = weight(t, saw_killer)
	if w <= 0.0 or _limbs.size() < LIMBS.size() or not (_limbs["Head"] as Node3D).is_inside_tree():
		return
	var scale: Vector3 = eye.global_basis.get_scale()
	var now: Quaternion = eye.global_basis.get_rotation_quaternion()
	var up: Vector3 = now * Vector3.UP
	var from: Vector3 = eye.global_position
	var head: Vector3 = _at("Head")
	var feet: Vector3 = _at("LeftFoot").lerp(_at("RightFoot"), 0.5)
	var to: Vector3
	if back:
		var lying: float = rest(t)
		var rest_on: Vector3 = feet + Vector3.UP * BEYOND
		if saw_killer:
			var eyes: Vector3 = head + Vector3.UP * ABOVE
			var to_face: Vector3 = (killer - eyes).normalized()
			var to_feet: Vector3 = (rest_on - eyes).normalized()
			var apart: float = rad_to_deg(to_face.angle_to(to_feet))
			var room: float = OVER_MAX - rad_to_deg(atan2(HEAD, killer.distance_to(eyes)))
			var over: float = minf(maxf(apart * OVER, OVER_MIN), room)
			rest_on = eyes + to_face.slerp(to_feet, clampf(over / maxf(apart, 0.01), 0.0, 1.0))
		to = _at("RightHand").lerp(rest_on, lerpf(0.35, 1.0, lying))
		from = from.lerp(head + Vector3.UP * ABOVE, lying)
		up = up.lerp(Vector3.UP, 0.7 * lying)
	else:
		# Середина ладони, а не запястье: иначе пальцы срезает край кадра.
		to = _at("LeftHand") + (_limbs["LeftHand"] as Node3D).global_basis.y.normalized() * PALM
		from = from.lerp(head, BACK_OFF * w)
		# Рука бывает у самого лица: отходим, чтобы кисть помещалась в кадр целиком.
		var off: Vector3 = from - to
		if off.length() < ARM_AWAY:
			off = (off.normalized() + Vector3.UP * 0.8).normalized() if off.length() > 0.02 else Vector3.UP
			from = from.lerp(to + off * ARM_AWAY, w)
	from.y = maxf(from.y, floor_y + LOW)
	var way: Vector3 = to - from
	if way.length() < 0.05 or up.length() < 0.05 or absf(way.normalized().dot(up.normalized())) > 0.98:
		return
	var there: Quaternion = Basis.looking_at(way, up.normalized()).get_rotation_quaternion()
	var shake: Vector3 = Vector3.ZERO if calm else DeathGaze.tremor(t) * w * (1.0 - 0.8 * rest(t))
	eye.global_transform = Transform3D((Basis(now.slerp(there, w)) * Basis.from_euler(shake * PI / 180.0)).scaled_local(scale), from)


## Рана: пятно на животе и груди расходится от amount (0..1).
func bleed(amount: float) -> void:
	if _limbs.size() < LIMBS.size() or not (_limbs["Hips"] as Node3D).is_inside_tree():
		return
	var at: Vector3 = _at("Hips").lerp(_at("UpperChest"), 0.3)
	for mat: ShaderMaterial in _skin:
		mat.set_shader_parameter("wound", at)
		mat.set_shader_parameter("wound_size", 0.24 * amount)


func _at(bone: String) -> Vector3:
	return (_limbs[bone] as Node3D).global_position


static func _cut_bones(sk: Skeleton3D) -> Dictionary:
	var cut: Dictionary = {}
	for i: int in sk.get_bone_count():
		var at: int = i
		while at >= 0:
			if sk.get_bone_name(at) in CUT:
				cut[i] = true
				break
			at = sk.get_bone_parent(at)
	return cut


## Копия сетки без треугольников головы; null — сетка не прочиталась или головы в ней нет вместе с телом.
static func _headless(body: MeshInstance3D, sk: Skeleton3D) -> ArrayMesh:
	var key: int = body.mesh.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var cut: Dictionary = _cut_bones(sk)
	var gone: Dictionary = {}
	for b: int in body.skin.get_bind_count():
		var bone: int = body.skin.get_bind_bone(b)
		if bone < 0:
			bone = sk.find_bone(body.skin.get_bind_name(b))
		if cut.has(bone):
			gone[b] = true
	var out: ArrayMesh = ArrayMesh.new()
	var source: ArrayMesh = body.mesh as ArrayMesh
	if source == null:
		return null
	for s: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_BONES] == null:
			return null
		arrays[Mesh.ARRAY_INDEX] = _keep(arrays, gone)
		# Вид дополнительных данных точек (CUSTOM) и число весов иначе теряются.
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, source.surface_get_format(s) & KEEP_FORMAT)
	_cache[key] = out
	return out


static func _per_point(arrays: Array) -> int:
	return int(float((arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size()) / float((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


## Треугольники, где ни одна точка не принадлежит голове. Пустым список не бывает: сетка без треугольников
## не создаётся, поэтому остаётся один вырожденный.
static func _keep(arrays: Array, gone: Dictionary) -> PackedInt32Array:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per: int = _per_point(arrays)
	var head: PackedByteArray = PackedByteArray()
	head.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for v: int in head.size():
		var sum: float = 0.0
		for k: int in per:
			if gone.has(bones[v * per + k]):
				sum += weights[v * per + k]
		head[v] = 1 if sum >= SHARE else 0
	var kept: PackedInt32Array = PackedInt32Array()
	for i: int in range(0, index.size(), 3):
		if head[index[i]] + head[index[i + 1]] + head[index[i + 2]] == 0:
			kept.append_array([index[i], index[i + 1], index[i + 2]])
	if kept.is_empty():
		kept.append_array([0, 0, 0])
	return kept
