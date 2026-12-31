class_name NoahFigure
extends RefCounted
const Fabric = preload("res://scenes/fabric.gd")
const Ground = preload("res://scenes/ground_step.gd")
var _ground: Ground
## Модель и анимации Ноя (вынесено из world_view.gd, #274): загрузка glTF и общей библиотеки
## гуманоидов с поправкой на кисти Ноя, поза «осел» и сон, смерть назад или вперёд, шаг анимации под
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
	if _ground != null:
		_ground.reset()


## Начало следующего воспоминания на той же фигурке, в том числе после прерванного падения.
func restart_memory() -> void:
	if _noah_anim == null:
		return
	_noah_dying = false
	_own_body.clear()
	_fall_space.reset()
	_fall_floor.active = false
	_fall_floor.show_contact(false)
	_noah_anim.speed_scale = 1.0
	_noah_anim.play(ANIM_IDLE, 0.0)
	_noah_anim.seek(0.0, true)


## Модель Ноя: рост исходной сетки 1,40 м, после импорта 1,50 м, стопы на нуле, лицом к +Z.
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
## Поправки под пропорции модели Ноя. Общие клипы остаются без изменений.
const POSE_PATH: String = "res://assets/characters/noah/pose.json"
const ANIM_IDLE: StringName = &"idle"
const ANIM_DEATH_BACK: StringName = &"death_back"
const ANIM_DEATH_FORWARD: StringName = &"death_forward"
## Все анимации Ноя: петли (ключи походок — как у Grid.STEPS_PER_CELL) и две смерти.
const NOAH_ANIMS: Array[StringName] = [&"idle", &"walk", &"run", &"sneak", &"carry", &"death_back", &"death_forward"]
const ANIM_BLEND: float = 0.2
const DEATH_BLEND: float = 0.15
## Скачок дальше TELEPORT_M за кадр — перенос, не шаг.
const TELEPORT_M: float = 1.5
const ANIM_MAX_SPEED: float = 20.0
## Порог опоры стопы над её нижней точкой (м) — для замера шага анимации.
const STANCE_M: float = 0.02

var _noah_anim: AnimationPlayer
var _noah_skeleton: Skeleton3D
const HandGear = preload("res://scenes/noah_draw.gd")
## Локальный тест анимаций. Не меняет команды мира и записанные повторы.
static var rehearse_throws: bool = OS.get_cmdline_user_args().has("--rehearse-throws")
var _held_knife: HandGear
var _eye_anchor: Node3D
var _eye_on_head: Transform3D
var _falling_forward: bool = false
var _noah_last_pos: Vector3 = Vector3.ZERO
var _noah_speed: float = 0.0
var _noah_dying: bool = false
var _own_body: OwnBody = OwnBody.new()

## Поза «застыл» после флешбека (раздел 5): плечи и голова опущены, пока Ной стоит застывший.
## Отдельной анимации нет — наклон костей Spine, Chest и Head поверх стойки (SkeletonModifier3D
## после AnimationPlayer). Включает сцена после флешбека (slump_after_return), держится, пока
## WorldState.noah_frozen(), и не короче SLUMP_MIN_SECONDS.
var _slump: NoahSlump
const FallSpace = preload("res://scenes/fall_space.gd")
var _fall_space: FallSpace
const FallFloor = preload("res://scenes/fall_floor.gd")
var _fall_floor: FallFloor
## Смерть идёт чистой записью, без физики падения.
var _recorded: bool = false
## Секунда анимации, на которой тело легло: у записи — по высоте груди, у физики падения — LAID.
var landing: float = LAID
const LAID: float = 1.18
const LAND_CHEST: float = 0.20
## Лицо упадёт чуть дальше кости головы (м).
const FACE_AHEAD: float = 0.2
const ReturnPose = preload("res://scenes/return_pose.gd")
var recovery: ReturnPose
var recovered: bool = false
## Прицел камня (#357): Ной целится — место под анимацию замаха (aim). Только показ.
var aiming: bool = false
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


## Прицел камня (#357, #359): Ной поднимает руку для замаха. Анимации пока нет — место под неё:
## включить позу или клип замаха, когда aiming стало true, и опустить руку, когда false.
func aim(on: bool) -> void:
	aiming = on


var _cover_crouch: float = 0.0


static func behind_low_cover(cell: Vector2i) -> bool:
	if not WorldState.sneak or not WorldState.combat.is_empty():
		return false
	for dir: Vector2i in WorldState.DIRS:
		var obstacle: Vector2i = cell + dir
		if Grid.astar.is_in_boundsv(obstacle) and Grid.astar.is_point_solid(obstacle) and not Grid.blocks_sight(obstacle):
			return true
	return false


func sleep_pose(crouch: float) -> void:
	if _slump != null:
		_slump.crouch = maxf(crouch, _cover_crouch) if WorldState.path.is_empty() and not _noah_dying else 0.0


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
	# В конце падения вынесенная перед лицом камера уходит под пол.
	# Пока рука проходит у лица, приближаем камеру к глазам, у земли переводим взгляд на кисть.
	# Каждый раз считаем от крепления на голове, без накопления поправки.
	if _falling_forward and not _pose.is_empty():
		var eye: Dictionary = _pose["forward_eye"]
		var xf: Transform3D = _eye_anchor.get_parent_node_3d().global_transform * _eye_on_head
		var floor_y: float = noah.global_position.y
		var low: float = float(eye["min_height_m"])
		var focus: float = 1.0 - smoothstep(low, float(eye["look_from_m"]), xf.origin.y - floor_y)
		xf.origin += xf.basis.z * lerpf(float(eye["setback_m"]), float(eye["rest_setback_m"]), focus)
		xf.origin.y = maxf(xf.origin.y, floor_y + low)
		xf.basis = xf.basis * Basis.from_euler(Vector3(float(eye["pitch_rad"]), float(eye["yaw_rad"]), 0.0) * focus)
		_eye_anchor.global_transform = xf
	elif _noah_dying and not _pose.is_empty():
		# После удара взгляд уходит в сторону упавшей кисти. Скелет следует исходному клипу.
		var gaze: Dictionary = _pose["back_gaze"]
		var amount: float = smoothstep(float(gaze["start_s"]), float(gaze["end_s"]),
				_noah_anim.current_animation_position)
		_eye_anchor.transform = _eye_on_head
		var hand: int = _noah_skeleton.find_bone(&"LeftHand")
		if amount > 0.0 and hand >= 0:
			var wrist: Vector3 = _noah_skeleton.to_global(_noah_skeleton.get_bone_global_pose(hand).origin)
			var direction: Vector3 = _eye_anchor.to_local(wrist).normalized()
			var turn: Quaternion = Quaternion(Vector3.FORWARD, direction)
			var glance: Quaternion = Quaternion.IDENTITY.slerp(turn, amount * float(gaze["weight"]))
			_eye_anchor.basis = _eye_on_head.basis * Basis(glance)
	return _eye_anchor


## Секунда анимации падения; после её конца — последняя.
func fall_time() -> float:
	if _noah_anim == null or not _noah_dying:
		return 0.0
	return _noah_anim.current_animation_position if _noah_anim.is_playing() else noah_death_length(not _falling_forward)


## Секунда падения, сдвинутая так, что касание земли — всегда LastSight.THUD: по ней идут толчок, веки и пальцы.
func ground_time() -> float:
	return fall_time() - landing + LastSight.THUD


func _landing(anim: StringName) -> float:
	if not _recorded:
		return LAID
	var clip: Animation = _noah_anim.get_animation(anim)
	var chest: int = _noah_skeleton.find_bone(&"UpperChest")
	for i: int in int(clip.length / 0.02):
		if bone_pose_at(clip, _noah_skeleton, chest, 0.02 * float(i)).origin.y < LAND_CHEST:
			return 0.02 * float(i)
	return LAID


## Место раны умирающего Ноя (OwnBody); не умирает — Vector3.INF.
func wound() -> Vector3:
	return _own_body.wound()


## Взгляд умирающего на собственное тело (OwnBody) поверх обычного места глаз.
func look_at_own_body(eye: Node3D, killer: Vector3, calm: bool, blood: float = 0.0) -> void:
	_own_body.bleed(blood)
	_own_body.look(eye, fall_time(), not _falling_forward, killer, noah.global_position.y, calm, ground_time())


## Смерть Ноя назад или вперёд — только показ. Пока она играет, походка её не перебивает.
## speed — замедление показа смерти (DeathShow), from — с какой секунды анимации (повторная смерть
## короче). Возвращает, сколько секунд она ещё будет идти (0 — модели нет, капсула).
## push — куда отбросил удар (в мире, по земле); ноль — просто назад или вперёд.
func play_noah_death(back: bool, speed: float = 1.0, from: float = 0.0, in_world: bool = true, push: Vector3 = Vector3.ZERO) -> float:
	if _noah_anim == null:
		return 0.0
	var anim: StringName = ANIM_DEATH_BACK if back else ANIM_DEATH_FORWARD
	var length: float = _noah_anim.get_animation(anim).length
	_noah_dying = true
	if in_world and _noah_skeleton.is_inside_tree():
		var way: Vector3 = _noah_skeleton.global_basis.z * (-1.0 if back else 1.0)
		# На свободном месте играет чистая запись (решение автора 24.12.2026): физика поверх неё подбрасывала
		# Ноя и двигала рукой уже лежащего. У стен и вещей тело укладывает физика.
		_recorded = _fall_space.fits(anim)
		if _recorded:
			_fall_space.lie_open()
		else:
			_fall_space.plan(anim, not back, way.signed_angle_to(push, Vector3.UP) if not push.is_zero_approx() else 0.0)
			# В тесноте сохраняем удар о землю на отметке камеры и звука.
			# От потери опоры до касания корпусом проходит около 0,42 с.
			if _fall_space.ragdoll.active:
				_fall_space.ragdoll.support_until = LAID - .42
		_own_body.show(_noah_skeleton)
	else:
		_fall_space.reset()
		_recorded = true
	_fall_floor.active = _recorded
	_fall_floor.show_contact(true)
	landing = _landing(anim)
	if not back:
		var face: Vector3 = bone_pose_at(_noah_anim.get_animation(anim), _noah_skeleton, _noah_skeleton.find_bone(&"Head"), landing).origin
		_own_body.spot = _noah_skeleton.to_global(Vector3(face.x, 0.0, face.z + FACE_AHEAD))
	_show_knives()
	_falling_forward = not back
	_eye_anchor.transform = _eye_on_head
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
	var scene: PackedScene
	const Maps = preload("res://pigment81/maps.gd")
	if Maps.active("noah"):
		if Maps.noah == null:
			Maps.noah = preload("res://pace/render.gd").scene(NOAH_MODEL, "noah")
		scene = Maps.noah
	else:
		scene=load(NOAH_MODEL) as PackedScene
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
	_noah_anim.add_animation_library(&"", _noah_library(lib, sk))
	_ground = Ground.new()
	_ground.install(sk, _noah_anim)
	var head: BoneAttachment3D = BoneAttachment3D.new()
	head.name = "HeadAttachment"
	head.bone_name = NOAH_HEAD_BONE
	sk.add_child(head)
	_eye_anchor = Node3D.new()
	_eye_anchor.name = "EyeAnchor"
	var head_rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(NOAH_HEAD_BONE))
	_eye_on_head = head_rest.affine_inverse() * _eye_rest()
	_eye_anchor.transform = _eye_on_head
	head.add_child(_eye_anchor)
	_slump = NoahSlump.new()
	_slump.name = "Slump"
	sk.add_child(_slump)
	_fall_space = FallSpace.new()
	_fall_space.install(sk, _noah_anim)
	_fall_floor = FallFloor.new()
	_fall_floor.name = "FallFloor"
	_fall_floor.active = false
	sk.add_child(_fall_floor)
	recovery = ReturnPose.new()
	recovery.name = "ReturnPose"
	sk.add_child(recovery)
	var palms := NoahPalms.new()
	palms.locomotion = _noah_anim
	sk.add_child(palms)
	_held_knife = HandGear.new()
	_held_knife.name = "Equipment"
	_held_knife.preserve_free_pose = true
	sk.add_child(_held_knife)
	_held_knife.equip(_noah_anim, "thrower")
	_held_knife.fit_blade()
	Fabric.install(sk, "noah")
	if DisplayServer.get_name() != "headless":
		OwnBody.prepare(sk)
	_show_knives()
	_noah_anim.play(ANIM_IDLE)
	# Поза — сразу: иначе первый кадр после пересборки вида Ной стоит, раскинув руки.
	_noah_anim.advance(0.0)
	return true


## У записи с ношей кисть обхватывает невидимую ручку даже без предмета.
## Оставляем движение пальцев из записи, ограничивая сгиб до установки
## конкретного предмета (HandLoad), оружия или последнего сжатия (LastSightHand).
class NoahPalms extends HandGear.Pose:
	func _process_modification() -> void:
		super()
		var clip: StringName = locomotion.assigned_animation
		if clip not in [&"carry", &"death_forward", &"death_back"]:
			return
		var sk: Skeleton3D = get_skeleton()
		var amount: float = NoahFigure._pose["relax"][String(clip)]
		for side: String in ["Left", "Right"]:
			fingers(sk, side, axes(sk, side), "open", amount)


## У Ноя основание большого пальца отведено уже в покое. Полный поворот Mixamo
## перетягивает перепонку у указательного пальца. Правим только копии клипов Ноя.
static var _noah_lib: AnimationLibrary
static var _noah_lib_src: AnimationLibrary
static var _pose: Dictionary = {}


static func _noah_library(lib: AnimationLibrary, sk: Skeleton3D) -> AnimationLibrary:
	if _noah_lib != null and _noah_lib_src == lib:
		return _noah_lib
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(POSE_PATH))
	if not data is Dictionary or not data.has_all(["finger_rotation", "fall_rotation", "forward_eye", "forward_right_forearm", "back_gaze"]):
		push_error("Не прочитаны настройки позы Ноя: " + POSE_PATH)
		return lib
	_pose = data
	var out: AnimationLibrary = AnimationLibrary.new()
	for n: StringName in lib.get_animation_list():
		var anim: Animation = lib.get_animation(n).duplicate() as Animation
		var motion: Dictionary = (_pose["finger_rotation"] as Dictionary).duplicate()
		if n == ANIM_DEATH_FORWARD or n == ANIM_DEATH_BACK:
			motion.merge(_pose["fall_rotation"])
		for t: int in anim.get_track_count():
			var path: NodePath = anim.track_get_path(t)
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D or path.get_subname_count() != 1:
				continue
			var bone: String = str(path.get_subname(0))
			if n == ANIM_DEATH_FORWARD and bone == "RightLowerArm":
				_clear_face(anim, t, _pose["forward_right_forearm"])
				continue
			var joint: String = bone.trim_prefix("Left").trim_prefix("Right")
			if not motion.has(joint):
				continue
			var id: int = sk.find_bone(bone)
			if id < 0:
				continue
			var rest: Quaternion = sk.get_bone_rest(id).basis.get_rotation_quaternion()
			var amount: float = clampf(float(motion[joint]), 0.0, 1.0)
			for key: int in anim.track_get_key_count(t):
				var q: Quaternion = anim.track_get_key_value(t, key)
				anim.track_set_key_value(t, key, rest.slerp(q, amount).normalized())
		out.add_animation(n, anim)
	var guard := WorldView.Motion.Style.WEAPONS.get_animation(WorldView.Motion.Style.data.recordings.noah.idle)
	for key: StringName in HandGear.THROWS:
		var take := _throw_from_guard(HandGear.THROWS[key], guard)
		var finish := WorldView.Motion.Style.knife_finish(take, guard, &"release")
		var throw := WorldView.Motion.Style.planted(sk, finish, "noah", guard)
		# Бросок начинается из боевой стойки и стоит там же, где она (#480).
		out.add_animation(key, WorldView.Motion.set_back(throw, sk, WorldView.Motion.STAND_OFF[""]))
	_noah_lib = out
	_noah_lib_src = lib
	return out


## Вход из стойки. После выпуска таз возвращается вместе с плечами в knife_finish.
static func _throw_from_guard(source: Animation, guard: Animation) -> Animation:
	var take := source.duplicate() as Animation
	var hips := ^"%GeneralSkeleton:Hips"
	var track := take.find_track(hips, Animation.TYPE_ROTATION_3D)
	var rest := guard.find_track(hips, Animation.TYPE_ROTATION_3D)
	var start := guard.rotation_track_interpolate(rest, 0.).normalized()
	var release := take.get_marker_time(&"release")
	var edge := minf(HandGear.THROW_ENTRY, release * .6)
	while take.track_get_key_count(track) > 0 and take.track_get_key_time(track, 0) <= edge:
		take.track_remove_key(track, 0)
	var steps := ceili(edge * 60.)
	for i: int in steps + 1:
		var t := edge * i / steps
		var q := source.rotation_track_interpolate(track, t).normalized()
		take.rotation_track_insert_key(track, t, start.slerp(q, smoothstep(0., edge, t)))
	return take


## Уводим правую кисть от лица при падении вперёд, иначе пальцы пересекают ближнюю плоскость камеры.
static func _clear_face(anim: Animation, track: int, config: Dictionary) -> void:
	var turn: Quaternion = Quaternion.from_euler(Vector3(float(config["x_rad"]), 0.0, float(config["z_rad"])))
	for k: int in anim.track_get_key_count(track):
		var time: float = anim.track_get_key_time(track, k)
		var weight: float = smoothstep(float(config["start_s"]), float(config["end_s"]), time)
		var orig: Quaternion = anim.track_get_key_value(track, k)
		anim.track_set_key_value(track, k, (orig * Quaternion.IDENTITY.slerp(turn, weight)).normalized())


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


## В бою клинок уже в правой руке. Запас определяет только инвентарь.
func _show_knives() -> void:
	var count: int = int(WorldState.items.get("knives", 0))
	var drawn: bool = not rehearse_throws and count > 0 and not WorldState.combat.is_empty() and not _noah_dying
	if not _noah_dying and _noah_anim.current_animation.get_file() in [WorldView.Motion.STAB, WorldView.Motion.STABBING, WorldView.Motion.CUT]:
		# Победа могла уже очистить бой, пока ещё показывается последний удар.
		_held_knife.hold_knife(true)
	else:
		_held_knife.hold_knife(drawn)


func rehearsing() -> bool:
	return _noah_anim != null and _noah_anim.current_animation.begins_with("rehearsal/") and _noah_anim.is_playing()


func rehearse(distance: float, part: String) -> void:
	if not rehearse_throws or _noah_anim == null or _noah_dying or rehearsing():
		return
	var lib: AnimationLibrary = OptionalAssets.library("res://assets/anim/noah_rehearsal.res")
	var key: StringName = _held_knife.throw_key(distance, part)
	if not lib.has_animation(key):
		return  # репетиция броска — только в полной локальной сборке
	if not _noah_anim.has_animation_library(&"rehearsal"):
		_noah_anim.add_animation_library(&"rehearsal", lib)
	_held_knife.hold_knife(false)
	_noah_anim.speed_scale = 1.0
	_noah_anim.play("rehearsal/" + String(key), 0.08)


func throw_knife(distance: float, part: String, hit: bool) -> bool:
	if _noah_anim == null or _noah_dying:
		return false
	_held_knife.start_throw(distance, part, hit)
	return true


func released_knife() -> bool:
	return _noah_anim != null and _held_knife.throwing() \
			and _noah_anim.current_animation_position + 0.000001 >= _held_knife.release_time


func before_impact() -> bool:
	return _noah_anim != null and _held_knife.throwing() \
			and _noah_anim.current_animation_position < _held_knife.impact_time


## set_process(false) у WorldView не останавливает дочерний AnimationPlayer.
func pause_throw(paused: bool) -> void:
	if _noah_anim != null and (_held_knife.throwing() or rehearsing()):
		_noah_anim.active = not paused


## Поза по состоянию мира, плавный переход; шаг анимации — под скорость фигурки, чтобы ноги не скользили.
func animate(delta: float, combat_walk: bool = false) -> void:
	if _noah_anim == null:
		return
	if rehearsing():
		_noah_last_pos = noah.position
		return
	if not _noah_dying and WorldView.Motion.acting(_noah_anim) and not combat_walk:
		_show_knives()
		_noah_last_pos = noah.position
		return
	if _held_knife.throwing() and _noah_anim.is_playing() \
			and (before_impact() or (WorldState.path.is_empty() and noah.position.is_equal_approx(_noah_last_pos))):
		_noah_last_pos = noah.position
		return
	_show_knives()
	var offset := noah.position - _noah_last_pos
	var moved := offset.length()
	_noah_last_pos = noah.position
	if _noah_dying:
		return
	if _slump != null:
		_slump_left = maxf(0.0, _slump_left - delta)
		var awake: bool = WorldState.noah_sleep == ""
		# В движении сгиб ног уже задан клипом sneak. На месте оставляем Ноя ниже преграды.
		var duck: bool = awake and WorldState.path.is_empty() and behind_low_cover(WorldState.noah_cell())
		_cover_crouch = move_toward(_cover_crouch, 0.66 if duck else 0.0, 4.0 * maxf(delta, 0.0))
		_slump.target = 1.0 if awake and not recovered and (WorldState.noah_frozen() or _slump_left > 0.0) else 0.0
		# Усталость в бою — та же поза наклоном костей: запыхался — вполовину, выдохся — целиком.
		_slump.target = maxf(_slump.target, WorldView.TIRED_LEAN[maxi(0, Combat.tier(Combat.NOAH))])
	if delta > 0.0:
		var speed: float = 0.0 if moved > TELEPORT_M else moved / delta
		_noah_speed = speed
	# Ждёт перед занятой клеткой — стоит, а не застывает посреди шага (#573).
	var walks: bool = not WorldState.path.is_empty() and Occupancy.holder(WorldState.path[0], Occupancy.NOAH) == ""
	var want: StringName = noah_anim_for(combat_walk or walks,
			"run" if combat_walk else WorldState.gait, WorldState.sneak,
			noah_carries_heavy())
	# После последнего броска рука пустая, но ноги остаются в боевой стойке.
	if want == ANIM_IDLE and not WorldState.sneak and not rehearse_throws \
			and (_held_knife.visible or WorldState.combat.get("noah", false)):
		# Последний кадр броска уже совпадает с началом Knife Idle.
		# Повторное смешивание задерживало руки на месте ещё на несколько кадров.
		var returned := not _noah_anim.is_playing() and HandGear.THROWS.has(_noah_anim.assigned_animation)
		WorldView.Motion.ready(_noah_anim, false, "", returned)
		return
	if want == ANIM_IDLE:
		_noah_anim.speed_scale = 1.0
		if _noah_anim.current_animation != String(want):
			_noah_anim.play(want, ANIM_BLEND)
		return
	_ground.move(want, _noah_speed, _stride(want), noah.global_basis * noah.basis.inverse() * offset)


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
## При modified_at >= 0 переносим поправки модификаторов из текущего кадра на время t.
static func bone_pose_at(anim: Animation, sk: Skeleton3D, bone: int, t: float, modified_at: float = -1.0) -> Transform3D:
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
			if modified_at >= 0.0:
				origin += sk.get_bone_pose_position(c) - anim.position_track_interpolate(pt, modified_at) * sk.motion_scale
		var rt: int = anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if rt >= 0:
			var q: Quaternion = anim.rotation_track_interpolate(rt, t)
			if modified_at >= 0.0:
				q = q * anim.rotation_track_interpolate(rt, modified_at).inverse() * sk.get_bone_pose_rotation(c)
			bone_basis = Basis(q.normalized())
		g = g * Transform3D(bone_basis, origin)
	return g
