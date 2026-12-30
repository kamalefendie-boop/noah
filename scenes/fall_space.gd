extends SkeletonModifier3D
## Место для падения в координатах карты. Считаем один раз при ударе или
## восстановлении тела. Клетка бойца, урон и общие клипы остаются прежними.
const TREE_RADIUS: float = 0.35
const POT_RADIUS: float = 0.45
const RADII: Dictionary = {
	"Head": 0.21, "UpperChest": 0.23, "Chest": 0.20, "Hips": 0.17,
	"LeftUpperArm": 0.10, "RightUpperArm": 0.10,
	"LeftLowerArm": 0.08, "RightLowerArm": 0.08, "LeftHand": 0.11, "RightHand": 0.11,
	"LeftLowerLeg": 0.085, "RightLowerLeg": 0.085,
	"LeftFoot": 0.075, "RightFoot": 0.075, "LeftToes": 0.065, "RightToes": 0.065
}
const FIT_BONES: Array[String] = ["Head", "Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
const FIT_SAMPLES: int = 10
var player: AnimationPlayer
const Ragdoll = preload("res://scenes/fall_ragdoll.gd")
var ragdoll: Ragdoll
var compact: bool = false
var bounds: Rect2
var _clip: StringName
var _axes: Basis
var _stance: Basis
var _kneel: bool
var _narrow: bool
var support_offset: Vector3
var _bones: Dictionary[int, float] = {}


func install(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	player = mixer
	sk.add_child(self)
	ragdoll = Ragdoll.new()
	ragdoll.name = "FallRagdoll"
	ragdoll.player = mixer
	sk.add_child(ragdoll)
	reset()


func reset() -> void:
	compact = false
	support_offset = Vector3.ZERO
	active = false
	ragdoll.active = false
	ragdoll.contact.restore()


## Падение записью: стен рядом нет, остаётся только не пустить ткань и волосы под землю.
func lie_open() -> void:
	reset()
	ragdoll.contact.apply(get_skeleton(), Rect2(-3.0, -3.0, 6.0, 6.0))


## Помещается ли запись падения на свободном месте вокруг: тогда укладывать тело физикой незачем.
func fits(clip: StringName) -> bool:
	var sk: Skeleton3D = get_skeleton()
	var origin: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var cell: Vector2i = Vector2i(origin.floor())
	if not Grid.is_walkable(cell):
		return true
	var facing: Basis = Basis(Vector3.UP, sk.global_rotation.y)
	var anim: Animation = player.get_animation(clip)
	var points: Array[Vector3] = []
	var travel: Vector3 = Vector3.ZERO
	for i: int in range(1, FIT_SAMPLES + 1):
		var t: float = anim.length * float(i) / float(FIT_SAMPLES)
		for key: String in FIT_BONES:
			var p: Vector3 = facing * NoahFigure.bone_pose_at(anim, sk, sk.find_bone(key), t).origin
			points.append(Vector3(p.x, float(RADII[key]), p.z))
			if key == "Head":
				travel = p
	var room: Rect2 = _room(cell, Vector2(travel.x, travel.z).normalized(), origin - Vector2(cell))
	room.position -= origin
	for p: Vector3 in points:
		if not room.grow(-p.y).has_point(Vector2(p.x, p.z)):
			return false
	return true


func plan(clip: StringName, forward: bool, yaw: float, impact: String = "") -> void:
	compact = false
	support_offset = Vector3.ZERO
	active = false
	var sk: Skeleton3D = get_skeleton()
	var origin: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var cell: Vector2i = Vector2i(origin.floor())
	if not Grid.is_walkable(cell):
		reset()
		return
	_clip = clip
	_axes = Basis(Vector3.UP, sk.global_rotation.y)
	var direction: Vector3 = _axes * Vector3.BACK.rotated(Vector3.UP, yaw)
	if not forward:
		direction = -direction
	var travel: Vector2 = Vector2(direction.x, direction.z)
	bounds = _room(cell, travel, origin - Vector2(cell))
	bounds.position -= origin
	if bounds.encloses(Rect2(-2, -2, 4, 4)):
		ragdoll.start(clip, bounds, _axes, direction, false, impact)
		return
	# Длина падения зависит от роста модели и движения таза в самом клипе.
	var anim: Animation = player.get_animation(clip)
	var head: Vector3 = NoahFigure.bone_pose_at(anim, sk, sk.find_bone("Head"), anim.length).origin
	head = _axes * head.rotated(Vector3.UP, yaw)
	var goal: Vector2 = Vector2(head.x, head.z)
	var inset: Rect2 = bounds.grow(-0.25)
	var excess: Vector2 = goal - goal.clamp(inset.position, inset.end)
	_narrow = minf(bounds.size.x, bounds.size.y) < 1.25
	compact = excess.length() > 0.26 or _narrow
	if compact:
		# Спиной к преграде сползаем вдоль неё. Лицом к преграде подгибаем колени.
		var normal: Vector2 = excess.normalized() if not excess.is_zero_approx() else travel
		if _narrow:
			# В проходе шириной в одну клетку направляем колени вдоль прохода.
			var axis: Vector2 = Vector2.DOWN if bounds.size.x < bounds.size.y else Vector2.RIGHT
			normal = -axis if bounds.get_center().dot(axis) > 0.01 else axis
		var wall: Vector3 = _axes.inverse() * Vector3(normal.x, 0, normal.y)
		_kneel = wall.z > 0.1 or maxf(bounds.size.x, bounds.size.y) < 1.25
		var face: Vector3 = wall if _kneel else -wall
		_stance = Basis(Vector3.UP, atan2(face.x, face.z))
		if not _narrow:
			# До опоры доводим спину или лоб, даже если ствол уже клетки.
			var edge: Vector2 = bounds.get_center() + bounds.size * 0.5 * normal.sign()
			var gap: float = minf(absf(edge.x / normal.x) if absf(normal.x) > 0.001 else INF,
					absf(edge.y / normal.y) if absf(normal.y) > 0.001 else INF)
			support_offset = wall * clampf(gap - 0.42, 0.0, 0.28)
	if _bones.is_empty():
		for key: String in RADII:
			var id: int = sk.find_bone(key)
			if id >= 0:
				_bones[id] = RADII[key]
	active = true
	ragdoll.start(clip, bounds, _axes, direction, compact, impact)


## Выбираем свободный прямоугольник, вытянутый по направлению удара.
## Диагонали проверяются целиком, так что угол стены нельзя срезать.
static func _room(cell: Vector2i, travel: Vector2, offset: Vector2 = Vector2(.5, .5)) -> Rect2:
	var best: Rect2i = Rect2i(cell, Vector2i.ONE)
	var best_score: float = -INF
	var blocked: Array[Vector2i] = []
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var at: Vector2i = cell + Vector2i(x, z)
			if not Grid.is_walkable(at):
				blocked.append(at)
	if blocked.is_empty():
		return Rect2(best.grow(2))
	for left: int in 3:
		for right: int in 3:
			for top: int in 3:
				for bottom: int in 3:
					var box: Rect2i = Rect2i(cell, Vector2i.ONE).grow_individual(left, top, right, bottom)
					var free: bool = true
					for obstacle: Vector2i in blocked:
						if box.has_point(obstacle):
							free = false
							break
					if not free:
						continue
					var goal: Vector2 = Vector2(cell) + offset + travel * 1.65
					var inside: Rect2 = Rect2(box).grow(-0.28)
					var score: float = box.get_area() - 30.0 * goal.distance_squared_to(goal.clamp(inside.position, inside.end))
					if score > best_score:
						best_score = score
						best = box
	return _edges(best, blocked)


## Уточняем края по тем же размерам, что в WorldView._build_props.
## Скалы выступают за край клетки. У ствола и котла учитываем внешний радиус.
static func _edges(box: Rect2i, blocked: Array[Vector2i]) -> Rect2:
	var round_props: Dictionary[Vector2i, float] = {}
	for prop: Dictionary in ArcData.map().get("props", []):
		if prop.kind in ["tree", "cauldron"] and prop.get("w", 1) == 1 and prop.get("h", 1) == 1:
			round_props[Vector2i(prop.x, prop.y)] = 0.5 - (TREE_RADIUS if prop.kind == "tree" else POT_RADIUS)
	var sides: Vector4 = Vector4(0.15, 0.15, 0.15, 0.15)
	for at: Vector2i in blocked:
		var margin: float = round_props.get(at, -0.08)
		if at.y >= box.position.y and at.y < box.end.y:
			if at.x == box.position.x - 1: sides.x = minf(sides.x, margin)
			if at.x == box.end.x: sides.z = minf(sides.z, margin)
		if at.x >= box.position.x and at.x < box.end.x:
			if at.y == box.position.y - 1: sides.y = minf(sides.y, margin)
			if at.y == box.end.y: sides.w = minf(sides.w, margin)
	return Rect2(box).grow_individual(sides.x, sides.y, sides.z, sides.w)


func _process_modification() -> void:
	if not active or player.assigned_animation != _clip:
		return
	var sk: Skeleton3D = get_skeleton()
	var t: float = player.current_animation_position / player.current_animation_length
	if compact:
		_slide(sk, t)
	# В открытой позе до стены иногда дотягивается только кисть или стопа.
	# Смещаем таз вместе со скелетом, не растягивая кости.
	var low: Vector2 = Vector2(-INF, -INF)
	var high: Vector2 = Vector2(INF, INF)
	for id: int in _bones:
		var p: Vector3 = _axes * sk.get_bone_global_pose(id).origin
		var point: Vector2 = Vector2(p.x, p.z)
		var pad: Vector2 = Vector2.ONE * _bones[id]
		low = low.max(bounds.position + pad - point)
		high = high.min(bounds.end - pad - point)
	var shift: Vector2 = Vector2.ZERO.clamp(low, high)
	if not shift.is_zero_approx():
		var hips: int = sk.find_bone("Hips")
		var offset: Vector3 = _axes.inverse() * Vector3(shift.x, 0, shift.y)
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + offset)


func _slide(sk: Skeleton3D, t: float) -> void:
	var hit: float = smoothstep(0.0, 0.22, t)
	if _narrow:
		hit = lerpf(0.68, 1.0, hit)
	var drop: float = smoothstep(0.18, 0.79, t)
	var bow: float = smoothstep(0.34, 0.94, t)
	var face: Basis = _stance if _narrow else Basis.IDENTITY.slerp(_stance, hit)
	var hips: int = sk.find_bone("Hips")
	var scale_m: float = sk.motion_scale
	var height: float = lerpf(0.89, 0.36 if _kneel else 0.22, drop) * scale_m
	var depth: float = lerpf(0.05, -0.10, drop) if _kneel else lerpf(-0.16, -0.22, drop)
	var target: Vector3 = face * Vector3(0, height, depth) + support_offset * hit
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips).lerp(target, hit))
	_orient(sk, "Hips", face, hit)
	var lean: float = lerpf(-0.10, 0.45 if _kneel else 0.16, bow)
	for key: String in ["Spine", "Chest", "UpperChest", "Neck", "Head"]:
		var pitch: float = lean
		if key == "Chest": pitch += 0.13 * bow
		if key == "UpperChest": pitch += 0.27 * bow
		if key == "Neck": pitch += 0.56 * bow
		if key == "Head": pitch += 1.20 * bow
		_orient(sk, key, face * Basis(Vector3.FORWARD, 0.14 * bow) * Basis(Vector3.RIGHT, pitch), hit)
	for side: String in ["Left", "Right"]:
		var s: float = 1.0 if side == "Left" else -1.0
		var hip: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
		if _kneel:
			_fold_leg(sk, side, face, hip.y, drop, hit)
		else:
			var foot: Vector3 = face * Vector3(s * 0.175, 0.09, lerpf(0.01, 0.30 + s * 0.075, drop)) + support_offset * hit
			var pole: Vector3 = face * Vector3(0.18 * s, 0, 1)
			_limb(sk, side + "UpperLeg", side + "LowerLeg", side + "Foot", foot - hip, pole, face, hit)
			_orient(sk, side + "Foot", face * Basis(Vector3.RIGHT, -0.64 * drop), hit)
		var shoulder: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
		var wrist: Vector3 = face * Vector3(s * (0.18 if _narrow else 0.26), maxf(0.09, height - 0.05), 0.20 + s * 0.06) + support_offset * hit
		_limb(sk, side + "UpperArm", side + "LowerArm", side + "Hand", wrist - shoulder,
				face * Vector3(s * 0.30, -0.3, -1), face, hit)
		var hand: int = sk.find_bone(side + "Hand")
		var rest: Quaternion = sk.get_bone_rest(hand).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(hand, sk.get_bone_pose_rotation(hand).slerp(rest, hit))


## Колено касается пола раньше таза. Стопа уходит назад и опирается на носок.
func _fold_leg(sk: Skeleton3D, side: String, face: Basis, height: float, drop: float, weight: float) -> void:
	var knee: int = sk.find_bone(side + "LowerLeg")
	var foot: int = sk.find_bone(side + "Foot")
	var thigh: Vector3 = sk.get_bone_global_rest(knee).origin - sk.get_bone_global_rest(sk.get_bone_parent(knee)).origin
	var shin: Vector3 = sk.get_bone_global_rest(foot).origin - sk.get_bone_global_rest(knee).origin
	var ankle_y: float = sk.get_bone_global_rest(foot).origin.y + 0.065 * drop
	var knee_y: float = clampf(height + thigh.y * 0.9, 0.085, ankle_y - shin.y * 0.92)
	var upper: float = acos(clampf((height - knee_y) / Vector2(thigh.y, thigh.z).length(), -1.0, 1.0))
	var lower: float = acos(clampf((knee_y - ankle_y) / Vector2(shin.y, shin.z).length(), -1.0, 1.0))
	_orient(sk, side + "UpperLeg", face * Basis(Vector3.RIGHT, atan2(thigh.z, -thigh.y) - upper), weight)
	_orient(sk, side + "LowerLeg", face * Basis(Vector3.RIGHT, atan2(shin.z, -shin.y) + lower), weight)
	_orient(sk, side + "Foot", face * Basis(Vector3.RIGHT, 1.30 * drop), weight)


## Два звена постоянной длины. Направление сгиба выбирает сторону колена или локтя.
func _limb(sk: Skeleton3D, a: String, b: String, c: String, reach: Vector3, pole: Vector3, face: Basis, weight: float) -> void:
	var start: Vector3 = sk.get_bone_global_rest(sk.find_bone(a)).origin
	var joint: Vector3 = sk.get_bone_global_rest(sk.find_bone(b)).origin
	var tip: Vector3 = sk.get_bone_global_rest(sk.find_bone(c)).origin
	var upper: Vector3 = joint - start
	var lower: Vector3 = tip - joint
	var length: float = clampf(reach.length(), absf(upper.length() - lower.length()) + 0.001, upper.length() + lower.length() - 0.001)
	var along: Vector3 = reach.normalized()
	var x: float = (upper.length_squared() - lower.length_squared() + length * length) / (2.0 * length)
	var bend: Vector3 = along * x + pole.slide(along).normalized() * sqrt(maxf(0.0, upper.length_squared() - x * x))
	var first: Basis = Basis(Quaternion((face * upper).normalized(), bend.normalized())) * face
	var second: Basis = Basis(Quaternion((first * lower).normalized(), (along * length - bend).normalized())) * first
	_orient(sk, a, first, weight)
	_orient(sk, b, second, weight)


func _orient(sk: Skeleton3D, key: String, frame: Basis, weight: float) -> void:
	var id: int = sk.find_bone(key)
	var parent: int = sk.get_bone_parent(id)
	var target: Basis = frame * sk.get_bone_global_rest(id).basis
	if parent >= 0:
		target = sk.get_bone_global_pose(parent).basis.inverse() * target
	var q: Quaternion = target.get_rotation_quaternion()
	sk.set_bone_pose_rotation(id, sk.get_bone_pose_rotation(id).slerp(q, weight))
