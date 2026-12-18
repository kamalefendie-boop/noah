class_name NoahFigure
extends RefCounted
## Модель и анимации Ноя (вынесено из world_view.gd, #274): загрузка glTF и общей библиотеки
## гуманоидов без дорожек пальцев, поза «осел» и сон, смерть назад или вперёд, шаг анимации под
## скорость фигурки, точка глаз для камеры показа смерти. Только вид: читает WorldState, в мир не пишет.
## Узел фигурки (WorldView.noah) двигает WorldView; здесь — то, что внутри него.

## Узел фигурки Ноя (WorldView.noah).
var noah: Node3D


## Модель с анимациями в узел фигурки; не загрузилась — капсула с «носом».
func build(node: Node3D, body_mat: Material, nose_mat: Material) -> void:
	noah = node
	if not _build_model():
		_build_capsule(body_mat, nose_mat)


## Фигурку перенесли (пересборка вида): скорость считается с этого места.
func settle() -> void:
	_noah_last_pos = noah.position


## Модель Ноя: glTF, 1 единица = 1 м, рост 1,5 м, стопы на нуле, лицом к +Z.
const NOAH_MODEL: String = "res://assets/characters/noah/noah_rigged.glb"
## Общая библиотека анимаций гуманоидов (Mixamo X Bot, ретаргет BoneMap → SkeletonProfileHumanoid).
const HUMANOID_ANIMS: String = "res://assets/anim/humanoid/humanoid.tres"
## Модель внутри узла noah не поворачивается: glTF смотрит в +Z, а look_at(…, true) ставит +Z узла
## по взгляду — туда же, куда смотрел «нос» капсулы.
const NOAH_MODEL_YAW: float = 0.0
const NOAH_HEAD_BONE: StringName = &"Head"
## Точка для камеры глаз (в осях модели, в покое): на уровне глаз, около 0,1 м перед лицом
## (лицо модели — z ≈ 0,1 на уровне глаз). Её −Z — направление взгляда (как у Camera3D); едет за
## костью головы.
const NOAH_EYE_REST: Vector3 = Vector3(0.0, 1.39, 0.2)
## У модели Ноя (авторигер Tripo) пальцы срослись в кулак: дорожки пальцев ему не играются — кисть
## остаётся такой, как вылеплена (иначе сросшийся меш тянется). Общая библиотека не меняется.
const NOAH_FINGERS_FUSED: bool = true
const FINGER_PARTS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
const ANIM_IDLE: StringName = &"idle"
const ANIM_DEATH_BACK: StringName = &"death_back"
const ANIM_DEATH_FORWARD: StringName = &"death_forward"
## Все анимации Ноя: петли (ключи походок — как у Grid.STEPS_PER_CELL) и две смерти.
const NOAH_ANIMS: Array[StringName] = [&"idle", &"walk", &"run", &"sneak", &"carry", &"death_back", &"death_forward"]
const ANIM_BLEND: float = 0.2
const DEATH_BLEND: float = 0.15
## Скорость фигурки сглаживается (м/с); скачок дальше TELEPORT_M за кадр — перенос, не шаг.
const SPEED_SMOOTH: float = 12.0
const TELEPORT_M: float = 1.5
const ANIM_MAX_SPEED: float = 20.0
## Порог опоры стопы над её нижней точкой (м) — для замера шага анимации.
const STANCE_M: float = 0.02

var _noah_anim: AnimationPlayer
var _noah_skeleton: Skeleton3D
var _eye_anchor: Node3D
var _noah_last_pos: Vector3 = Vector3.ZERO
var _noah_speed: float = 0.0
var _noah_dying: bool = false

## Поза «застыл» после флешбека (раздел 5): плечи и голова опущены, пока Ной стоит застывший.
## Отдельной анимации нет — наклон костей Spine, Chest и Head поверх стойки (SkeletonModifier3D
## после AnimationPlayer). Включает сцена после флешбека (slump_after_return), держится, пока
## WorldState.noah_frozen(), и не короче SLUMP_MIN_SECONDS.
var _slump: NoahSlump
## Прицел камня (#357): правая рука поднята для замаха, пока игрок целится. Только показ.
var _aim_arm: NoahAimArm
var _slump_left: float = 0.0
const SLUMP_MIN_SECONDS: float = 1.0


class NoahSlump extends SkeletonModifier3D:
	## Кость — наклон вперёд (рад, вокруг оси X кости: у профиля гуманоида +Z — вперёд, +Y — вдоль кости).
	const BONES: Dictionary = {&"Spine": 0.35, &"Chest": 0.2, &"Neck": 0.15, &"Head": 0.35}
	const RISE: float = 3.0
	const FALL: float = 1.2
	var target: float = 0.0
	var weight: float = 0.0
	var crouch: float = 0.0
	var _ids: Dictionary = {}

	func _process_modification_with_delta(delta: float) -> void:
		weight = move_toward(weight, target, delta * (RISE if target > weight else FALL))
		var sk: Skeleton3D = get_skeleton()
		if sk == null or maxf(weight, crouch) <= 0.0:
			return
		if crouch > 0.0:
			_bend_legs(sk)
		for b: StringName in BONES:
			if not _ids.has(b):
				_ids[b] = sk.find_bone(b)
			var i: int = int(_ids[b])
			if i < 0:
				continue
			var q: Quaternion = sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, float(BONES[b]) * maxf(weight, crouch))
			sk.set_bone_pose_rotation(i, q)

	## Колени вперёд, стопы остаются на земле. Высоту таза берём по длине ног скелета.
	func _bend_legs(sk: Skeleton3D) -> void:
		var hips: int = sk.find_bone("Hips")
		if hips < 0:
			return
		var angle: float = 1.05 * crouch
		var height: float = 0.0
		for side: String in ["Left", "Right"]:
			var thigh: int = sk.find_bone(side + "UpperLeg")
			var shin: int = sk.find_bone(side + "LowerLeg")
			var foot: int = sk.find_bone(side + "Foot")
			if mini(thigh, mini(shin, foot)) < 0:
				continue
			height = sk.get_bone_global_rest(thigh).origin.y - sk.get_bone_global_rest(foot).origin.y
			for i: int in [thigh, shin, foot]:
				var turn: float = angle * 2.0 if i == shin else -angle
				sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, turn))
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) - Vector3.UP * height * (1.0 - cos(angle)))


## Рука для замаха: плечо вверх и назад, предплечье за голову. Поверх анимации; глобальные направления
## костей в пространстве скелета (у профиля гуманоида лицо — +Z, правая сторона — −X).
class NoahAimArm extends SkeletonModifier3D:
	const BONES: Array[Array] = [[&"RightUpperArm", Vector3(-0.45, 0.8, -0.3)],
			[&"RightLowerArm", Vector3(-0.1, 0.55, -0.85)]]
	const SPEED: float = 6.0
	var target: float = 0.0
	var weight: float = 0.0

	func _process_modification_with_delta(delta: float) -> void:
		weight = move_toward(weight, target, delta * SPEED)
		var sk: Skeleton3D = get_skeleton()
		if sk == null or weight <= 0.0:
			return
		for pair: Array in BONES:
			var i: int = sk.find_bone(pair[0])
			var parent: int = sk.get_bone_parent(i) if i >= 0 else -1
			if i < 0 or parent < 0:
				continue
			var g: Basis = sk.get_bone_global_pose(i).basis.orthonormalized()
			var want: Vector3 = (pair[1] as Vector3).normalized()
			var turn: Quaternion = Quaternion(g.y.normalized(), want)
			var aimed: Basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * g
			var up: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized()
			sk.set_bone_pose_rotation(i, (up.inverse() * aimed).get_rotation_quaternion())


## Поднять или опустить руку для броска.
func aim(on: bool) -> void:
	if _aim_arm != null:
		_aim_arm.target = 1.0 if on else 0.0


func sleep_pose(crouch: float) -> void:
	if _slump != null:
		_slump.crouch = crouch if WorldState.path.is_empty() and not _noah_dying else 0.0


## После флешбека: Ной застыл — поза осевшего, пока идёт застывание (и не короче SLUMP_MIN_SECONDS).
func slump_after_return() -> void:
	_slump_left = SLUMP_MIN_SECONDS


## Скорость шага анимаций на скелете Ноя (м/с при скорости 1), считается раз за запуск.
static var _stride_cache: Dictionary = {}


## Какая анимация у Ноя по состоянию мира. Чистая функция; порядок — как у скорости в
## World.noah_steps_per_cell: крадётся сильнее ноши, тяжёлая ноша сильнее бега.
static func noah_anim_for(moving: bool, gait: String, sneak: bool, heavy: bool) -> StringName:
	if not moving:
		return ANIM_IDLE
	if sneak:
		return &"sneak"
	if heavy:
		return &"carry"
	return &"run" if gait == "run" else &"walk"


## Несёт ли Ной тяжёлое (items.json → heavy в руках) — только чтение мира.
static func noah_carries_heavy() -> bool:
	var hands: String = str(WorldState.items["hands"])
	return hands != "" and bool((ArcData.items().get(hands, {}) as Dictionary).get("heavy", false))


## Точка для камеры глаз (пачка «смерть глазами Ноя»): едет за головой; −Z — взгляд.
func noah_eye_anchor() -> Node3D:
	return _eye_anchor


## Смерть Ноя назад или вперёд — только показ. Пока она играет, походка её не перебивает.
## speed — замедление показа смерти (DeathShow), from — с какой секунды анимации (повторная смерть
## короче). Возвращает, сколько секунд она ещё будет идти (0 — модели нет, капсула).
func play_noah_death(back: bool, speed: float = 1.0, from: float = 0.0) -> float:
	if _noah_anim == null:
		return 0.0
	var anim: StringName = ANIM_DEATH_BACK if back else ANIM_DEATH_FORWARD
	var length: float = _noah_anim.get_animation(anim).length
	_noah_dying = true
	_noah_anim.speed_scale = maxf(0.05, speed)
	_noah_anim.play(anim, DEATH_BLEND)
	var at: float = clampf(from, 0.0, length)
	if at > 0.0:
		_noah_anim.seek(at, true)
	return (length - at) / maxf(0.05, speed)


## Длина анимации смерти (с) — для показа смерти; 0 — модели нет.
func noah_death_length(back: bool) -> float:
	if _noah_anim == null:
		return 0.0
	return _noah_anim.get_animation(ANIM_DEATH_BACK if back else ANIM_DEATH_FORWARD).length


## Модель с анимациями; false — не загрузилась (тогда капсула).
func _build_model() -> bool:
	if not ResourceLoader.exists(NOAH_MODEL) or not ResourceLoader.exists(HUMANOID_ANIMS):
		push_warning("NoahFigure: нет модели Ноя или анимаций — капсула")
		return false
	var scene: PackedScene = load(NOAH_MODEL) as PackedScene
	var lib: AnimationLibrary = load(HUMANOID_ANIMS) as AnimationLibrary
	if scene == null or lib == null:
		push_warning("NoahFigure: модель Ноя не загрузилась — капсула")
		return false
	var model: Node3D = scene.instantiate() as Node3D
	var sk: Skeleton3D = null if model == null else model.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk == null or sk.find_bone(NOAH_HEAD_BONE) < 0:
		push_warning("NoahFigure: у модели Ноя нет скелета профиля (GeneralSkeleton, Head) — капсула")
		if model != null:
			model.free()
		return false
	model.name = "Model"
	model.rotation.y = NOAH_MODEL_YAW
	noah.add_child(model)
	_noah_skeleton = sk
	_noah_anim = AnimationPlayer.new()
	_noah_anim.name = "NoahAnim"
	model.add_child(_noah_anim)  # корень дорожек — модель: «%GeneralSkeleton:…»
	_noah_anim.add_animation_library(&"", _noah_library(lib) if NOAH_FINGERS_FUSED else lib)
	var head: BoneAttachment3D = BoneAttachment3D.new()
	head.name = "HeadAttachment"
	head.bone_name = NOAH_HEAD_BONE
	sk.add_child(head)
	_eye_anchor = Node3D.new()
	_eye_anchor.name = "EyeAnchor"
	var head_rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(NOAH_HEAD_BONE))
	_eye_anchor.transform = head_rest.affine_inverse() * _eye_rest()
	head.add_child(_eye_anchor)
	_slump = NoahSlump.new()
	_slump.name = "Slump"
	sk.add_child(_slump)
	_aim_arm = NoahAimArm.new()
	_aim_arm.name = "AimArm"
	sk.add_child(_aim_arm)
	_noah_anim.play(ANIM_IDLE)
	return true


## Библиотека Ноя: общая без дорожек пальцев (NOAH_FINGERS_FUSED), собирается раз за запуск.
static var _noah_lib: AnimationLibrary
static var _noah_lib_src: AnimationLibrary


static func _noah_library(lib: AnimationLibrary) -> AnimationLibrary:
	if _noah_lib == null or _noah_lib_src != lib:
		_noah_lib = without_fingers(lib)
		_noah_lib_src = lib
	return _noah_lib


## Копия библиотеки без дорожек костей пальцев (Thumb, Index, Middle, Ring, Little).
static func without_fingers(lib: AnimationLibrary) -> AnimationLibrary:
	var out: AnimationLibrary = AnimationLibrary.new()
	for n: StringName in lib.get_animation_list():
		var anim: Animation = lib.get_animation(n).duplicate() as Animation
		for t: int in range(anim.get_track_count() - 1, -1, -1):
			var path: NodePath = anim.track_get_path(t)
			if path.get_subname_count() > 0 and is_finger_bone(str(path.get_subname(0))):
				anim.remove_track(t)
		out.add_animation(n, anim)
	return out


static func is_finger_bone(bone: String) -> bool:
	for part: String in FINGER_PARTS:
		if bone.contains(part):
			return true
	return false


## Запасной вариант: капсула и «нос», если модель не загрузилась.
func _build_capsule(body_mat: Material, nose_mat: Material) -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.5
	body.mesh = capsule
	body.material_override = body_mat
	body.position = Vector3(0, 0.75, 0)
	noah.add_child(body)
	# «Нос» — показывает, куда Ной смотрит.
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_mesh: BoxMesh = BoxMesh.new()
	nose_mesh.size = Vector3(0.14, 0.14, 0.3)
	nose.mesh = nose_mesh
	nose.material_override = nose_mat
	nose.position = Vector3(0, 1.25, 0.3)
	noah.add_child(nose)
	_eye_anchor = Node3D.new()
	_eye_anchor.name = "EyeAnchor"
	_eye_anchor.transform = _eye_rest()
	noah.add_child(_eye_anchor)


## Точка глаз в осях модели: −Z смотрит туда же, куда лицо (+Z модели).
static func _eye_rest() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), NOAH_EYE_REST)


## Поза по состоянию мира, плавный переход; шаг анимации — под скорость фигурки, чтобы ноги не скользили.
func animate(delta: float) -> void:
	if _noah_anim == null:
		return
	var moved: float = noah.position.distance_to(_noah_last_pos)
	_noah_last_pos = noah.position
	if _noah_dying:
		return
	if _slump != null:
		_slump_left = maxf(0.0, _slump_left - delta)
		var awake: bool = WorldState.noah_sleep == ""
		_slump.target = 1.0 if awake and (WorldState.noah_frozen() or _slump_left > 0.0) else 0.0
		# Усталость в бою — та же поза наклоном костей: запыхался — вполовину, выдохся — целиком.
		_slump.target = maxf(_slump.target, WorldView.TIRED_LEAN[maxi(0, Combat.tier(Combat.NOAH))])
	if delta > 0.0:
		var speed: float = 0.0 if moved > TELEPORT_M else moved / delta
		_noah_speed = lerpf(_noah_speed, speed, minf(1.0, delta * SPEED_SMOOTH))
	var want: StringName = noah_anim_for(not WorldState.path.is_empty(), WorldState.gait, WorldState.sneak,
			noah_carries_heavy())
	if _noah_anim.current_animation != String(want):
		_noah_anim.play(want, ANIM_BLEND)
	if want == ANIM_IDLE:
		_noah_anim.speed_scale = 1.0
		return
	var stride: float = _stride(want)
	_noah_anim.speed_scale = 1.0 if stride <= 0.0 else clampf(_noah_speed / stride, 0.0, ANIM_MAX_SPEED)


func _stride(anim: StringName) -> float:
	if not _stride_cache.has(anim):
		_stride_cache[anim] = stride_speed(_noah_anim.get_animation(anim), _noah_skeleton)
	return float(_stride_cache[anim])


## Скорость, с которой опорная стопа уходит назад в анимации «на месте» (м/с при скорости 1):
## с такой скоростью должна ехать фигурка, чтобы ноги не скользили. Прямая кинематика по дорожкам
## и покою скелета, без проигрывания; опора — кадры, где носок не выше нижней точки на STANCE_M.
static func stride_speed(anim: Animation, sk: Skeleton3D, samples: int = 60) -> float:
	if anim == null or sk == null or anim.length <= 0.0:
		return 0.0
	var dt: float = anim.length / float(samples)
	var total: float = 0.0
	var n: int = 0
	for foot_name: StringName in [&"LeftToes", &"RightToes"]:
		var foot: int = sk.find_bone(foot_name)
		if foot < 0:
			continue
		var pts: Array[Vector3] = []
		var low: float = INF
		for i: int in range(samples + 1):
			var p: Vector3 = bone_pose_at(anim, sk, foot, dt * float(i)).origin
			pts.append(p)
			low = minf(low, p.y)
		for i: int in range(samples):
			if pts[i].y <= low + STANCE_M and pts[i + 1].y <= low + STANCE_M:
				total += (pts[i].z - pts[i + 1].z) / dt
				n += 1
	return 0.0 if n == 0 else total / float(n)


## Поза кости в осях скелета в момент t анимации — как её поставит AnimationPlayer (позиция с
## motion_scale скелета; нет дорожки — покой).
static func bone_pose_at(anim: Animation, sk: Skeleton3D, bone: int, t: float) -> Transform3D:
	var chain: Array[int] = []
	var b: int = bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var g: Transform3D = Transform3D.IDENTITY
	for c: int in chain:
		var rest: Transform3D = sk.get_bone_rest(c)
		var path: NodePath = NodePath("%%%s:%s" % [sk.name, sk.get_bone_name(c)])
		var origin: Vector3 = rest.origin
		var bone_basis: Basis = rest.basis
		var pt: int = anim.find_track(path, Animation.TYPE_POSITION_3D)
		if pt >= 0:
			origin = anim.position_track_interpolate(pt, t) * sk.motion_scale
		var rt: int = anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if rt >= 0:
			bone_basis = Basis(anim.rotation_track_interpolate(rt, t))
		g = g * Transform3D(bone_basis, origin)
	return g
