class_name PersonFigure
extends RefCounted
const Fabric = preload("res://scenes/fabric.gd")
## Модель человека в лагере вместо капсулы (#286). Какая модель у кого — data/figures.json (вид,
## в мир не идёт; кого там нет — капсула). Внутри узла фигурки: модель, общая библиотека
## гуманоидов, кости ткани (ClothBones). Стойка, шаг или бег — по скорости фигурки, шаг анимации
## под эту скорость (как у Ноя, NoahFigure.stride_speed); убитый — последний кадр выбранного падения.
## Только вид: читает положение узла, в мир не пишет.

const FIGURES: String = "res://data/figures.json"
const Gear = preload("res://scenes/cast_equipment.gd")
const FallPose = preload("res://scenes/fall_pose.gd")
const ITEMS: Dictionary = {
	"goblin": "hunter", "archer": "bow", "goblin_archer": "shortbow", "goblin_chief": "falchion",
	"beggar": "axe", "horst": "sword", "knight": "sword", "sivy": "heavy_axe",
	"spearman": "spear", "yon": "hunter", "shchuka": "thrower",
}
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
var fall: FallPose
var _key: String = ""
var _last_pos: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _dead: bool = false

static var _table: Dictionary = {}
static var _unit_rules: Array = []
static var _table_loaded: bool = false
## Скорость шага анимации на скелете модели: "модель/анимация" -> м/с при скорости 1.
static var _stride_cache: Dictionary = {}
## Загруженные модели держатся до конца запуска: вид пересобирается после каждого отката, а без
## ссылки ресурс выгружается и тяжёлый glTF (текстуры 4K) читался бы с диска заново.
static var _scenes: Dictionary = {}


## Таблица «код человека → папка модели» из data/figures.json (раз за запуск).
static func table() -> Dictionary:
	_load()
	return _table


## Правила для бойцов боя (#292): поля бойца → папка модели.
static func unit_rules() -> Array:
	_load()
	return _unit_rules


static func _load() -> void:
	if _table_loaded:
		return
	_table_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIGURES))
	if not parsed is Dictionary or not (parsed as Dictionary).get("people") is Dictionary:
		push_error("PersonFigure: нет таблицы people в %s" % FIGURES)
		return
	_table = (parsed as Dictionary)["people"]
	if (parsed as Dictionary).get("units") is Array:
		_unit_rules = (parsed as Dictionary)["units"]


## Путь к модели по папке; "" — папки нет.
static func path_of(key: String) -> String:
	return "" if key == "" else MODEL_PATH % [key, key]


## Путь к модели человека; "" — модели нет (капсула).
static func model_path(code: String) -> String:
	return path_of(str(table().get(code, "")))


## Значение поля бойца для правил: чего нет — как в бою по умолчанию.
const UNIT_DEFAULTS: Dictionary = {"ai": "melee", "armor": "none", "kind": "", "weapon": "light"}


## Папка модели бойца. Пометка «figure» у бойца в файле боя (definition — его запись в бою) главнее
## правил (#295: вожак, особый боец); нет такой модели — первое правило, все поля которого совпали
## и чья модель есть в проекте; "" — капсула. Чистая функция от полей бойца и data/figures.json.
static func unit_model(unit: Dictionary, definition: Dictionary = {}) -> String:
	var marked: String = str(definition.get("figure", unit.get("figure", "")))
	if marked != "" and ResourceLoader.exists(path_of(marked)):
		return marked
	for rule: Variant in unit_rules():
		if not rule is Dictionary:
			continue
		var r: Dictionary = rule
		var fits: bool = true
		for field: String in r:
			if field == "model":
				continue
			if str(unit.get(field, UNIT_DEFAULTS.get(field, ""))) != str(r[field]):
				fits = false
				break
		var key: String = str(r.get("model", ""))
		if fits and key != "" and ResourceLoader.exists(path_of(key)):
			return key
	return ""


## Запись бойца в определении боя (Combat.combats): там пометка «figure», в состояние мира она не идёт.
static func unit_definition(combat_id: String, uid: String) -> Dictionary:
	var cd: Dictionary = Combat.combats.get(combat_id, {})
	for u: Variant in cd.get("units", []):
		if u is Dictionary and str((u as Dictionary).get("id", "")) == uid:
			return u
	return {}


## Модель в узел фигурки. false — модели нет или она не загрузилась (тогда остаётся капсула).
## order — номер человека: сдвигает начало стойки, чтобы люди не дышали в такт.
func build(node: Node3D, code: String, order: int = 0) -> bool:
	return build_model(node, str(table().get(code, "")), order)


## То же по папке модели (бойцы боя — по правилам unit_model).
func build_model(node: Node3D, key: String, order: int = 0, printed: bool = false) -> bool:
	_node = node
	var path: String = path_of(key)
	var lib_path: String = NoahFigure.HUMANOID_ANIMS
	if path == "" or not ResourceLoader.exists(path) or not ResourceLoader.exists(lib_path):
		return false
	var fast: bool = printed and key != "noah" and ResourceLoader.exists("res://intaglio/" + key + ".res")
	var cache_id: String = "printed:" + path if fast else path
	if not _scenes.has(cache_id):
		_scenes[cache_id] = preload("res://pace/render.gd").scene(path, key) if fast else load(path) as PackedScene
	var scene: PackedScene = _scenes[cache_id]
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
	_key = key
	model = m
	model.name = "Model"
	skeleton = sk
	node.add_child(model)
	_anim = AnimationPlayer.new()
	_anim.name = "PersonAnim"
	model.add_child(_anim)  # корень дорожек — модель: «%GeneralSkeleton:…»
	_anim.add_animation_library(&"", lib)
	fall = FallPose.new()
	fall.name = "FallPose"
	fall.player = _anim
	sk.add_child(fall)
	fall.space = FallPose.Space.new()
	fall.space.install(sk, _anim)
	if ClothBones.has_cloth(sk):
		cloth = ClothBones.new()
		cloth.name = "Cloth"
		sk.add_child(cloth)
	if ITEMS.has(key):
		var gear: Gear = Gear.new()
		gear.name = "Equipment"
		sk.add_child(gear)
		gear.equip(_anim, ITEMS[key], key == "knight")
	else:
		var palms: Gear.Pose = Gear.Pose.new()
		palms.locomotion = _anim
		sk.add_child(palms)
	Fabric.install(sk, key)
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


func begin_fall(record: Dictionary) -> float:
	fall.configure(record)
	var seconds: float = FallPose.SECONDS[fall.clip_name]
	_anim.speed_scale = _anim.get_animation(fall.clip_name).length / seconds
	_anim.play(fall.clip_name, 0.06)
	return seconds


func freeze_fall(record: Dictionary) -> void:
	fall.configure(record)
	_dead = false
	animate(0.0, true)


## Поза по движению узла; dead — лежит в том же положении, что в конце падения.
func animate(delta: float, dead: bool, combatant: bool = false) -> void:
	if _anim == null:
		return
	var moved: float = _node.position.distance_to(_last_pos)
	_last_pos = _node.position
	if not dead and (WorldView.Motion.acting(_anim) or (_anim.current_animation == fall.clip_name and _anim.is_playing())):
		return
	if dead != _dead:
		_dead = dead
		if dead:
			_anim.play(fall.clip_name, 0.0)
			_anim.seek(_anim.current_animation_length, true)
			_anim.pause()
		else:
			fall.configure({})
			_anim.play(NoahFigure.ANIM_IDLE, ANIM_BLEND)
	if _dead:
		return
	if delta > 0.0:
		var speed: float = 0.0 if moved > NoahFigure.TELEPORT_M else moved / delta
		_speed = lerpf(_speed, speed, minf(1.0, delta * NoahFigure.SPEED_SMOOTH))
	var want: StringName = anim_for(_speed)
	if combatant and want == NoahFigure.ANIM_IDLE and ITEMS.get(_key, "") in ["hunter", "thrower", "bow", "shortbow"]:
		WorldView.Motion.ready(_anim, ITEMS[_key] in ["bow", "shortbow"])
		return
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
