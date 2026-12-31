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
const Style = preload("res://scenes/cast_style.gd")
const Ground = preload("res://scenes/ground_step.gd")
const FallPose = preload("res://scenes/fall_pose.gd")
## Выхват оружия — из полной локальной сборки; без файла бойцы встают в стойку без выхвата.
static var DRAW: AnimationLibrary = OptionalAssets.library("res://assets/anim/draw_weapons.res")
const DRAW_CLIPS := {"sword":"sword", "falchion":"sword", "axe":"under", "heavy_axe":"over",
		"bow":"bow", "shortbow":"bow"}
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

## На попадании копьё отводится от корпуса. При обрыве реакции
## следующий клип должен получить последнюю точку хвата, а не начало
## стойки. Вторая рука следует за первой на штатном расстоянии.
class SpearTransition extends Gear:
	var _previous_take := ""
	var _previous_time := 0.
	var _rear_offset := Vector3.ZERO
	var _handover := Vector3.ZERO
	var _blending := false

	func _pole_hand(sk: Skeleton3D, side: String, center: Vector3, shaft: Vector3) -> Transform3D:
		if side == "Right" and player != null:
			var take := player.assigned_animation
			var hip := Pose.point(sk, "Hips")
			if take != _previous_take or (_reaction(take) and player.current_animation_position < _previous_time):
				_blending = take.begins_with("fight/") and _previous_take.begins_with("fight/") \
						and (_reaction(take) or _reaction(_previous_take))
				_handover = _rear_offset
				_previous_take = take
			_previous_time = player.current_animation_position
			if _blending:
				var at := player.current_animation_position / maxf(.001, absf(player.get_playing_speed()))
				center = (hip + _handover).lerp(center, smoothstep(0., .14, at))
				_blending = at < .14
			_rear_offset = center - hip
		return super._pole_hand(sk, side, center, shaft)

	func _reaction(key: String) -> bool:
		return key.contains("react_") or key.contains("dodge_")


## В начале каждого клипа латник выпрямляет запястье. Когда предыдущая
## реакция ещё не закончилась, сохраняем угол уже показанного хвата.
## Меч привяжется к ладони после этой поправки, до проверки гарды.
class ShieldTransition extends Gear:
	var _from_hand := Quaternion.IDENTITY
	var _recover := false

	func _smooth_hands(sk: Skeleton3D) -> void:
		var key := player.current_animation
		var t := player.current_animation_position
		var hand := sk.find_bone("RightHand")
		if key != _last_move or t < _last_at:
			_recover = _arm_clip.contains("react_") and _arm_pose.has(hand) \
					and key.begins_with("fight/") and key != player.get_meta(&"guard_key", "")
			if _recover:
				_from_hand = _arm_pose[hand]
		super._smooth_hands(sk)
		if _recover:
			var at := t / maxf(.001, absf(player.get_playing_speed()))
			_recover = at < .14
			if _recover:
				var goal := sk.get_bone_pose_rotation(hand)
				sk.set_bone_pose_rotation(hand, _from_hand.slerp(goal, smoothstep(0., .14, at)))
				Pose.support(sk, "Right", "grip")
				_wrists["Right"] = sk.get_bone_global_pose(hand).basis.get_rotation_quaternion()


var model: Node3D
var skeleton: Skeleton3D
var equipment: Gear
var cloth: ClothBones
## Наложенный материал для подсветки «осмотреть всё» (WorldView._glow): сам невидим, светится
## только излучением.
var glow: StandardMaterial3D

var _node: Node3D
var _anim: AnimationPlayer
var fall: FallPose
var _key: String = ""
var _style: String = ""
var _ground: Ground
## Качка пьяного; у кого она есть — styles.json → tipsy.
var tipsy: Tipsy
var _code: String = ""
var civilian := false
var _last_pos: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _dead: bool = false
var _resting: bool = false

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
	return build_model(node, str(table().get(code, "")), order, false, code)


## То же по папке модели (бойцы боя — по правилам unit_model).
func build_model(node: Node3D, key: String, order: int = 0, printed: bool = false, identity: String = "") -> bool:
	_node = node
	var path: String = path_of(key)
	var lib_path: String = NoahFigure.HUMANOID_ANIMS
	if path == "" or not ResourceLoader.exists(path) or not ResourceLoader.exists(lib_path):
		return false
	var fast: bool = printed and key != "noah" and ResourceLoader.exists("res://intaglio/" + key + ".res")
	var cache_id: String = "printed:" + path if fast else path
	if fast and preload("res://pigment81/maps.gd").active(key):cache_id="compact:"+cache_id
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
	_style = Style.role(key,identity)
	civilian = _style in Style.data.civilians
	_anim.add_animation_library(&"", Style.movement(_anim,_style))
	if identity in Style.data.tipsy:
		_code = identity
		tipsy = Tipsy.new()
		tipsy.install(sk, _anim)
	_ground = Ground.new()
	_ground.install(sk, _anim)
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
		match key:
			"knight": equipment = ShieldTransition.new()
			"spearman": equipment = SpearTransition.new()
			_: equipment = Gear.new()
		equipment.name = "Equipment"
		sk.add_child(equipment)
		equipment.equip(_anim, ITEMS[key], key == "knight")
	else:
		var palms: Gear.Pose = Gear.Pose.new()
		palms.locomotion = _anim
		sk.add_child(palms)
	Fabric.install(sk, key)
	glow = StandardMaterial3D.new()
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(0, 0, 0, 0)
	_anim.play(NoahFigure.ANIM_IDLE)
	var idle_len: float = _anim.current_animation_length
	if idle_len > 0.0:
		_anim.seek(fmod(0.37 * float(order) * idle_len, idle_len), true)
	_last_pos = node.position
	return true


## Прозрачный проход нужен только при осмотре. Не вытесняем следы попадания.
func show_inspection(on: bool) -> void:
	if not is_instance_valid(model) or glow == null:
		return
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if on and part.material_overlay == null and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not part.is_set_as_top_level():
			part.material_overlay = glow
		elif not on and part.material_overlay == glow:
			part.material_overlay = null


## Фигурку перенесли (пересборка вида): скорость считается с этого места.
func settle() -> void:
	if _ground != null:
		_ground.reset()
	if _node != null:
		_last_pos = _node.position
		_speed = 0.0


## Какая анимация по скорости фигурки (м/с). Чистая функция.
static func anim_for(speed: float) -> StringName:
	if speed < STAND_BELOW:
		return NoahFigure.ANIM_IDLE
	return &"run" if speed >= RUN_FROM else &"walk"


func begin_fall(record: Dictionary) -> float:
	rest_out_of_sight(false)
	fall.configure(record)
	var seconds: float = FallPose.SECONDS[fall.clip_name]
	# Скорость меняется у одной записи. Исходный замах и переход
	# в реакцию продолжаются в настоящем времени.
	_anim.speed_scale = 1.0
	var blend := .32 if equipment != null and equipment.is_bow() else .24
	_anim.play(fall.clip_name, blend, _anim.get_animation(fall.clip_name).length / seconds)
	return seconds


func show_gear(armed: bool) -> void:
	if armed and _resting:
		rest_out_of_sight(false)
	if not armed and drawing():
		_anim.play(NoahFigure.ANIM_IDLE, ANIM_BLEND)
		equipment.sync_draw()
	if equipment != null and equipment.visible != armed:
		equipment.visible = armed
		preload("res://field/belt.gd").show_gear(skeleton, _key, armed)


## Только для начала встречи. Простой показ снаряжения нужен также
## для загрузки сохранения, тел на земле и предварительного просмотра.
func draw_weapon() -> bool:
	if equipment == null or civilian or _dead or not DRAW_CLIPS.has(equipment.weapon):
		return false
	if not DRAW.has_animation(DRAW_CLIPS[equipment.weapon]):
		return false
	if WorldView.Motion.acting(_anim) or _anim.assigned_animation == fall.clip_name:
		return false
	settle()
	show_gear(true)
	if not _anim.has_animation_library(&"draw"):
		_anim.add_animation_library(&"draw", DRAW)
	var key: String = "draw/" + DRAW_CLIPS[equipment.weapon]
	WorldView.Motion._install(_anim)
	_anim.set_meta(&"guard_key", "fight/" + WorldView.Motion._guard(equipment.is_bow(), equipment.weapon))
	WorldView.Motion._support(skeleton).plant(skeleton, _anim, key, _node.global_position)
	_anim.speed_scale = 1.
	_anim.play(key, .14)
	_anim.advance(0.)
	equipment.sync_draw()
	return true


func drawing() -> bool:
	return is_instance_valid(_anim) and _anim.is_playing() and _anim.current_animation.begins_with("draw/")


func freeze_fall(record: Dictionary) -> void:
	rest_out_of_sight(false)
	# Та же фигура переходит в FallenView до конца оседания. Не сбрасываем
	# работу решателя и не перематываем её на последний кадр, как при загрузке.
	if _anim.is_playing() and _anim.assigned_animation == fall.clip_name \
			and fall.clip_name == FallPose.clip_for(record) and _anim.current_animation_position > 0.0:
		_dead = true
		return
	fall.configure(record)
	_dead = false
	animate(0.0, true)


## Поза по движению узла; dead — лежит в том же положении, что в конце падения.
func animate(delta: float, dead: bool, combatant: bool = false, step_speed: float = 0.) -> void:
	if _anim == null:
		return
	if dead and _resting:
		rest_out_of_sight(false)
	var offset := _node.position - _last_pos
	var moved := offset.length()
	_last_pos = _node.position
	# Удар может длиться дольше падения. До передачи тела в FallenView
	# держим последний кадр даже после остановки проигрывателя.
	var falling: bool = not _dead and _anim.assigned_animation == fall.clip_name
	if not dead and (WorldView.Motion.acting(_anim) or falling):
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
		_speed = speed
	# В последний кадр клетки может оставаться всего сантиметр.
	# Походку задаёт шаг целиком, фазу стоп — фактическое перемещение.
	var want: StringName = anim_for(step_speed if step_speed > 0. and _speed > 0. else _speed)
	if combatant and want != NoahFigure.ANIM_IDLE:
		# Поворот уже принял опору на границе двух событий. Остаток
		# шага в этом же кадре не должен запустить походку повторно.
		var feet := skeleton.get_node_or_null("Footwork") as WorldView.Motion.Footwork
		if feet != null and feet.active and feet.pivoting:
			return
	if tipsy != null:
		tipsy.update(0 if combatant or not WorldState.npcs.has(_code) else int(WorldState.npc_state(_code, "drunk")), delta)
	if combatant and not civilian and want == NoahFigure.ANIM_IDLE:
		WorldView.Motion.ready(_anim, equipment != null and equipment.is_bow(), equipment.weapon if equipment != null else "")
		return
	if want == NoahFigure.ANIM_IDLE:
		_anim.speed_scale = 1.0
		if tipsy != null and tipsy.level > 0:
			want = tipsy.idle()
		if _anim.current_animation != String(want):
			var support := skeleton.get_node_or_null("Footwork") as WorldView.Motion.Footwork
			var returned := support != null and support.finished_in_guard(want)
			_anim.play(want, 0. if returned else ANIM_BLEND)
			if returned:
				_anim.advance(0.)
		return
	_ground.move(want, _speed, _stride(want), _node.global_basis * _node.basis.inverse() * offset)


## Какая анимация стоит (и у лежащего убитого, хотя она на паузе).
func current_anim() -> StringName:
	return StringName() if _anim == null else StringName(_anim.assigned_animation)


func _stride(anim: StringName) -> float:
	var k: String = "%s/%s/%s" % [_key, _style, anim]
	if not _stride_cache.has(k):
		_stride_cache[k] = NoahFigure.stride_speed(_anim.get_animation(anim), skeleton)
	return float(_stride_cache[k])



## Экономим только на скрытых жителях, пока они стоят или идут по расписанию.
## Чужие паузы и проигрывание действий не трогаем.
func rest_out_of_sight(peaceful: bool) -> void:
	if _anim == null:
		return
	var sleep_now := peaceful and not _node.is_visible_in_tree() and not _dead \
			and (_anim.assigned_animation in [&"idle", &"walk", &"run"] or _anim.assigned_animation.begins_with("tipsy/")) \
			and _anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if sleep_now == _resting or (sleep_now and not _anim.active):
		return
	_resting = sleep_now
	_anim.active = not sleep_now
