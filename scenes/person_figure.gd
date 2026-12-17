class_name PersonFigure
extends RefCounted
## Модель человека в лагере вместо капсулы (#286). Какая модель у кого — data/figures.json (вид,
## в мир не идёт; кого там нет — капсула). Внутри узла фигурки: модель, общая библиотека
## гуманоидов, кости ткани (ClothBones). Стойка, шаг или бег — по скорости фигурки, шаг анимации
## под эту скорость (как у Ноя, NoahFigure.stride_speed); убитый — последний кадр смерти назад.
## Только вид: читает положение узла, в мир не пишет.

const FIGURES: String = "res://data/figures.json"
const MODEL_PATH: String = "res://assets/characters/%s/%s_rigged.glb"
## Быстрее этого (м/с) — бег, иначе шаг. Ходьба фигурки — 2,67 м/с, бег — 5,33 (Grid.STEPS_PER_CELL).
const RUN_FROM: float = 4.0
## Медленнее этого (м/с) — стоит.
const STAND_BELOW: float = 0.3
const ANIM_BLEND: float = 0.25

var model: Node3D
var skeleton: Skeleton3D
var cloth: ClothBones
## Наложенный материал для подсветки «осмотреть всё» (WorldView._glow): сам невидим, светится
## только излучением.
var glow: StandardMaterial3D

var _node: Node3D
var _anim: AnimationPlayer
var _key: String = ""
var _last_pos: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _dead: bool = false

static var _table: Dictionary = {}
static var _table_loaded: bool = false
## Скорость шага анимации на скелете модели: "модель/анимация" -> м/с при скорости 1.
static var _stride_cache: Dictionary = {}
## Загруженные модели держатся до конца запуска: вид пересобирается после каждого отката, а без
## ссылки ресурс выгружается и тяжёлый glTF (текстуры 4K) читался бы с диска заново.
static var _scenes: Dictionary = {}


## Таблица «код человека → папка модели» из data/figures.json (раз за запуск).
static func table() -> Dictionary:
	if not _table_loaded:
		_table_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIGURES))
		if parsed is Dictionary and (parsed as Dictionary).get("people") is Dictionary:
			_table = (parsed as Dictionary)["people"]
		else:
			push_error("PersonFigure: нет таблицы people в %s" % FIGURES)
	return _table


## Путь к модели человека; "" — модели нет (капсула).
static func model_path(code: String) -> String:
	var key: String = str(table().get(code, ""))
	return "" if key == "" else MODEL_PATH % [key, key]


## Модель в узел фигурки. false — модели нет или она не загрузилась (тогда остаётся капсула).
## order — номер человека: сдвигает начало стойки, чтобы люди не дышали в такт.
func build(node: Node3D, code: String, order: int = 0) -> bool:
	_node = node
	var path: String = model_path(code)
	var lib_path: String = NoahFigure.HUMANOID_ANIMS
	if path == "" or not ResourceLoader.exists(path) or not ResourceLoader.exists(lib_path):
		return false
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	var scene: PackedScene = _scenes[path]
	var lib: AnimationLibrary = load(lib_path) as AnimationLibrary
	if scene == null or lib == null:
		push_warning("PersonFigure: модель %s не загрузилась — капсула" % path)
		return false
	var m: Node3D = scene.instantiate() as Node3D
	var sk: Skeleton3D = null if m == null else m.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk == null:
		push_warning("PersonFigure: у %s нет скелета GeneralSkeleton — капсула" % path)
		if m != null:
			m.free()
		return false
	_key = str(table()[code])
	model = m
	model.name = "Model"
	skeleton = sk
	node.add_child(model)
	_anim = AnimationPlayer.new()
	_anim.name = "PersonAnim"
	model.add_child(_anim)  # корень дорожек — модель: «%GeneralSkeleton:…»
	_anim.add_animation_library(&"", lib)
	if ClothBones.has_cloth(sk):
		cloth = ClothBones.new()
		cloth.name = "Cloth"
		sk.add_child(cloth)
	glow = StandardMaterial3D.new()
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(0, 0, 0, 0)
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = glow
	_anim.play(NoahFigure.ANIM_IDLE)
	var idle_len: float = _anim.current_animation_length
	if idle_len > 0.0:
		_anim.seek(fmod(0.37 * float(order) * idle_len, idle_len), true)
	_last_pos = node.position
	return true


## Фигурку перенесли (пересборка вида): скорость считается с этого места.
func settle() -> void:
	if _node != null:
		_last_pos = _node.position
		_speed = 0.0


## Какая анимация по скорости фигурки (м/с). Чистая функция.
static func anim_for(speed: float) -> StringName:
	if speed < STAND_BELOW:
		return NoahFigure.ANIM_IDLE
	return &"run" if speed >= RUN_FROM else &"walk"


## Поза по движению узла; dead — лежит (последний кадр смерти назад).
func animate(delta: float, dead: bool) -> void:
	if _anim == null:
		return
	var moved: float = _node.position.distance_to(_last_pos)
	_last_pos = _node.position
	if dead != _dead:
		_dead = dead
		if dead:
			_anim.play(NoahFigure.ANIM_DEATH_BACK, 0.0)
			_anim.seek(_anim.current_animation_length, true)
			_anim.pause()
		else:
			_anim.play(NoahFigure.ANIM_IDLE, ANIM_BLEND)
	if _dead:
		return
	if delta > 0.0:
		var speed: float = 0.0 if moved > NoahFigure.TELEPORT_M else moved / delta
		_speed = lerpf(_speed, speed, minf(1.0, delta * NoahFigure.SPEED_SMOOTH))
	var want: StringName = anim_for(_speed)
	if _anim.current_animation != String(want):
		_anim.play(want, ANIM_BLEND)
	if want == NoahFigure.ANIM_IDLE:
		_anim.speed_scale = 1.0
		return
	var stride: float = _stride(want)
	_anim.speed_scale = 1.0 if stride <= 0.0 else clampf(_speed / stride, 0.0, NoahFigure.ANIM_MAX_SPEED)


## Какая анимация стоит (и у лежащего убитого, хотя она на паузе).
func current_anim() -> StringName:
	return StringName() if _anim == null else StringName(_anim.assigned_animation)


func _stride(anim: StringName) -> float:
	var k: String = "%s/%s" % [_key, anim]
	if not _stride_cache.has(k):
		_stride_cache[k] = NoahFigure.stride_speed(_anim.get_animation(anim), skeleton)
	return float(_stride_cache[k])
