class_name ArenaSession
extends RefCounted
## Пробные бои (#528): своя жизнь Ноя в отдельном профиле. Сохранение игрока, память дара и данные арок
## не трогаются. Бои — data/arena.json, правила — обычные (Combat).

const FILE: String = "res://data/arena.json"
const PROFILE: String = "user://arena/"
const Draft = preload("res://scenes/draft.gd")
static var _from_draft := false
## Люди, которых в этом бою нет: Combat и вид не берут никого, у кого out не пуст.
const AWAY: String = "away"
## Бои сверх файла: симулятор кладёт сюда бои арки (tools/fight_sim.gd --arc). В игре пусто.
static var extra: Array[Dictionary] = []
## Чей набор предметов сейчас в данных арки; пусто — ничей.
static var _loaded_props: String = ""


static func data() -> Dictionary:
	var d: Variant = ArcData.load_json(FILE)
	return d if d is Dictionary else {}


static func fights() -> Array:
	return (data().get("fights", []) as Array) + extra


static func find(id: String) -> Dictionary:
	for f: Dictionary in fights():
		if str(f["id"]) == id:
			return f
	return {}


static func enter(profile: String = PROFILE) -> void:
	_from_draft = LoopManager.save_path == Draft.SAVE_PATH
	DirAccess.make_dir_recursive_absolute(profile)
	LoopManager.reset(profile + "save.json")
	Outcomes.reset(profile + "gift.json")
	Clock.reset()
	World.reset()


## Назад в игру: пути файлов и данные арки — как при запуске.
static func leave() -> void:
	Combat.no_quiet = false
	_props({})
	Clock.reset()
	LoopManager.reset(Draft.SAVE_PATH if _from_draft else LoopManager.DEFAULT_SAVE_PATH)
	Outcomes.reset(Draft.GIFT_PATH if _from_draft else Outcomes.DEFAULT_GIFT_PATH)
	_from_draft = false
	World.reset()
	WorldState.combat = {}
	WorldState.quiet_combat = {}


## Чистый мир с расстановкой боя. Возвращает ошибки данных боя (пусто — бой готов).
static func set_up(id: String) -> Array[String]:
	var errors: Array[String] = []
	var f: Dictionary = find(id)
	if f.is_empty():
		errors.append("arena.json — нет боя «%s»" % id)
		return errors
	_props(f)
	LoopManager.new_game(int(data().get("seed", 1)), true)
	_empty_story()
	var step: int = Clock.parse_time(str(f["time"]))
	WorldState.step = step
	WorldState.noah_fed_at = step
	WorldState.noah_woke_at = step
	WorldState.noah_frozen_until = 0
	WorldState.noah_wounds = 0
	WorldState.sneak = false
	WorldState.path.clear()
	WorldState.ground.clear()
	WorldState.busy_action = ""
	WorldState.noah_x = int(f["noah"][0])
	WorldState.noah_y = int(f["noah"][1])
	WorldState.noah_heading = int(f["noah"][2])
	WorldState.noah_dir = WorldState.noah_heading
	WorldState.items = {"hands": "", "pockets": (f.get("pockets", []) as Array).duplicate(), "knives": int(f["knives"])}
	var near: Dictionary = f.get("people", {})
	for code: String in WorldState.npcs:
		var person: Dictionary = WorldState.npcs[code]
		person["path"] = []
		person["wounds"] = 0
		if not near.has(code):
			person["out"] = AWAY
			continue
		person["out"] = ""
		person["x"] = int(near[code][0])
		person["y"] = int(near[code][1])
		person["dir"] = int(near[code][2])
		person["activity"] = "idle"  # ночное расписание не должно вешать над ним «спит»
		(person["states"] as Dictionary)["awake"] = 1
	Combat.combats[id] = Combat.compile_fight(id, f["fight"], errors)
	Combat.no_quiet = not bool(f.get("quiet", false))
	return errors


## Предметы боя (#609): arena.json → objects, lights, actions — к данным арки, только на этот бой. Арку
## перечитываем, лишь когда набор сменился.
static func _props(f: Dictionary) -> void:
	var id: String = str(f.get("id", "")) if f.has("objects") else ""
	if id == _loaded_props and (id == "" or ArcData.overlay.has("objects.json")):
		return
	_loaded_props = id
	for file: String in ["objects.json", "senses.json", "actions.json"]:
		ArcData.overlay.erase(file)
	ArcData.clear_cache()
	if id != "":
		_overlay("objects.json", "objects", f["objects"])
		_overlay("senses.json", "lights", f.get("lights", []))
		_overlay("actions.json", "actions", f.get("actions", []))
	World.load_arc()


static func _overlay(file: String, key: String, more: Array) -> void:
	if more.is_empty():
		return
	var d: Dictionary = (ArcData.load_json(file) as Dictionary).duplicate(true)
	var list: Array = d.get(key, [])
	list.append_array(more)
	d[key] = list
	ArcData.overlay[file] = d


## Кроме тихого боя, враги с самого начала знают, где Ной: иначе ждали бы, пока он выйдет сам.
static func begin(id: String) -> void:
	Combat.start(id)
	if not Combat.is_active() or bool(find(id).get("quiet", false)):
		return
	var c: Dictionary = WorldState.combat
	var at: Vector2i = CombatGrid.noah(c)
	for uid: String in Combat.unit_ids(c):
		if Combat.opponents(c, Combat.NOAH, uid):
			(c["units"][uid]["seen"] as Dictionary)[Combat.NOAH] = [at.x, at.y]


## События, поручения и замыслы арки в пробном бою молчат.
static func _empty_story() -> void:
	Errands.errands.clear()
	WorldState.errand.clear()
	WorldState.auto_errand = false
	Thoughts.clear()
	Timeline.by_step.clear()
	Timeline.reactive.clear()
	WorldState.event_queue.clear()
	Outcomes._end_if.clear()  # арка по условию мира здесь не кончается
