class_name CombatUndo
## Бой: отмена шага (#648; правила — #638, раздел 10). Возвращает Ноя туда, откуда он пошёл в этот ход,
## вместе с шагами и взглядом — пока он не увидел нового и никто не среагировал. Удары, броски и траты
## не отменяются: после них отменить можно только шаги, сделанные позже.
##
## Устройство: перед первым шагом — снимок всего мира, место в записи жизни и копия памяти Ноя. Дальше
## следим: любая причина из REASONS выбрасывает снимок. Памяти (Head) отмена не касается: узнал что-то —
## отмены уже нет. Отмена — не команда: в записи жизни не остаётся ни шага, ни её самой, поэтому
## «Повторить путь» её не видит.
##
## Состояние здесь — не мир и не память, а удобство ввода: после загрузки отменять нечего.

const SAW: String = "saw"
const NOTICED: String = "noticed"
const REACTED: String = "reacted"
const GROUND: String = "ground"
const NOISE: String = "noise"
const SPENT: String = "spent"
## Почему отменить уже нельзя — подсказкой к кнопке.
const REASONS: Dictionary[String, String] = {
	SAW: "Ной увидел новое",
	NOTICED: "Ноя заметили",
	REACTED: "Враг уже ответил",
	GROUND: "Дым, масло или огонь",
	NOISE: "Куст зашуршал",
	SPENT: "Дело сделано",
}
## Шаг и поворот тела; остальные команды боя — трата, если они что-то изменили.
const STEPS: Array[String] = ["cmove", "cface"]
## Команды не из боя, которые отмена вправе выбросить из записи вместе с шагом.
const LOOKS: Array[String] = ["look", "sneak"]
## Что в бою меняет сам шаг. Всё остальное изменил кто-то другой — значит, среагировал.
const MOVED: Array[String] = ["moves", "subcell", "ambush"]
## Память Ноя сверх Head.MEMORY_KEYS.
const MEMORY_MORE: Array[String] = ["news", "further", "deaths_seen", "prologue_seen", "seen_deeds", "rescued", "stress"]

## Бой и ход, за которыми следим. Бой сверяем по ссылке: у новой жизни и у загрузки словарь другой.
static var _fight: Dictionary = {}
static var _turn: int = -1
## Кого из живых Ной видел в этот ход. Пока время стоит, они не сходят с мест.
static var _met: Dictionary = {}
## Вещи, следы и тела, которые Ной видел в этом бою, и те, что есть, но ещё не попались: ключ -> клетка боя.
static var _known: Dictionary = {}
static var _unseen: Dictionary = {}
## Снимок перед первым шагом: {world, head, mark, watchers}. Пусто — отменять нечего.
static var _start: Dictionary = {}
static var _closed: String = ""
## Кто провожал Ноя взглядом после снимка (CombatWatch): боец -> куда смотрит. Это не ответ врага.
static var _followed: Dictionary[String, int] = {}
## Место текущей команды в записи жизни и бой до неё (только у трат).
static var _mark: int = 0
static var _was: Dictionary = {}


# --- снаружи ----------------------------------------------------------------

static func can_undo() -> bool:
	if _start.is_empty() or not Combat.is_noah_turn() or not _same_turn(WorldState.combat):
		return false
	_check(WorldState.combat)
	return not _start.is_empty() and int(_fight["moves"]) != int((_start["world"]["combat"] as Dictionary)["moves"])


## Почему шаги этого хода уже не отменить: код из REASONS; пусто — можно или отменять нечего.
static func reason() -> String:
	return _closed if Combat.is_noah_turn() and _same_turn(WorldState.combat) else ""


static func undo() -> bool:
	if not can_undo():
		return false
	var world: Dictionary = _start["world"]
	Recorder.cut(int(_start["mark"]))
	_put_fight(world["combat"])
	WorldState.noah_x = int(world["noah"][0])
	WorldState.noah_y = int(world["noah"][1])
	WorldState.noah_dir = int(world["noah_dir"])
	WorldState.noah_heading = int(world["noah_heading"])
	WorldState.hidden = bool(world["hidden"])
	WorldState.sneak = bool(world["sneak"])
	if WorldState.snapshot() != world:
		# Шаг задел что-то ещё: возвращаем мир целиком. Обычно не нужно, а павших и людей вид тогда строит заново.
		WorldState.restore(world)
		_put_fight(WorldState.combat)
		WorldState.combat = _fight
	_drop("")
	return true


# --- ход Ноя (CombatNoah) -----------------------------------------------------

static func before(verb: String, arg: String) -> void:
	if _off():
		return
	_follow(WorldState.combat)
	_mark = Recorder.place_of(WorldState.step, "%s:%s" % [verb, arg])
	_was = {} if STEPS.has(verb) else _fight.duplicate(true)


## Ной сейчас пойдёт: путь проверен, но с места он ещё не сошёл.
static func leave() -> void:
	if _off() or not _same_turn(WorldState.combat):
		return  # ход без before: пошёл не командой
	if not _start.is_empty():
		_check(_fight)
	if _start.is_empty():
		_survey(_fight)
		_closed = ""
		_followed.clear()
		_start = {"world": WorldState.snapshot(), "head": _memory(), "mark": _mark, "watchers": _watchers(_fight)}


## Враг повернулся вслед за Ноем: шаг это не закрывает, отмена вернёт и его взгляд.
static func followed(uid: String, dir: int) -> void:
	_followed[uid] = dir


## Ной встал на следующую клетку пути, а был на from.
static func stepped(from: Vector2i) -> void:
	if _off() or not _same_turn(WorldState.combat):
		return
	var at: Vector2i = CombatGrid.noah(_fight)
	if not _start.is_empty():
		if Combat.oil_at(_fight, at) or Combat.embers_at(_fight, at) or (_smoke(at) and not _smoke(from)):
			_drop(GROUND)
		elif Grid.in_bush(CombatGrid.world(at, _fight)) and not WorldState.sneak:
			_drop(NOISE)
	_glance(_fight)


static func after(verb: String) -> void:
	if _off():
		return
	if not is_same(WorldState.combat, _fight) or not Combat.is_noah_turn():
		_drop(REACTED if CombatDodge.is_asking() else "")  # бой кончился, ход ушёл дальше или Ноя бьют вслед
		return
	if not STEPS.has(verb):
		if _fight != _was:
			_drop(SPENT)
			_survey(_fight)
		_was = {}
		return
	_check(_fight)


## До и после поворота головы.
static func look() -> void:
	if _off():
		return
	_follow(WorldState.combat)
	_glance(WorldState.combat)


# --- причины --------------------------------------------------------------------

static func _check(c: Dictionary) -> void:
	if not _start.is_empty() and _reacted(c):
		_drop(REACTED)
	_glance(c)
	if _start.is_empty():
		return
	if not _only_steps_recorded():
		_drop(SPENT)
	elif not _remembers_the_same():
		_drop(SAW)  # память о кустах: проверил укрытие или заметил в нём бойца


## Осмотреться: увидел новое или попался на глаза.
static func _glance(c: Dictionary) -> void:
	var fresh: bool = false
	for uid: String in Combat.unit_ids(c):
		if not _met.has(uid) and Combat.active(c, uid) and Combat.noah_sees(uid):
			_met[uid] = true
			fresh = true
	for code: String in WorldState.npcs:
		if not _met.has(code) and not (c["units"] as Dictionary).has(code) and Perception.can_see(Combat.NOAH, code):
			_met[code] = true
			fresh = true
	for key: String in _unseen.keys():
		if Combat.noah_sees_cell(c, _unseen[key]):
			_known[key] = true
			_unseen.erase(key)
			fresh = true
	if _start.is_empty():
		return
	if fresh:
		_drop(SAW)
		return
	for uid: String in _watchers(c):
		if not (_start["watchers"] as Array).has(uid):
			_drop(NOTICED)
			return


## Кто из противников видит Ноя сейчас.
static func _watchers(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.opponents(c, uid, Combat.NOAH) and Combat.sees(c, uid, Combat.NOAH):
			out.append(uid)
	return out


## Кто-то ударил, обернулся, услышал или погнался: в бою изменилось не только то, что меняет сам шаг.
static func _reacted(c: Dictionary) -> bool:
	var was: Dictionary = _start["world"]["combat"]
	if WorldState.noah_wounds != int(_start["world"]["noah_wounds"]) or c.size() != was.size():
		return true
	for key: String in c:
		if key != "units" and not MOVED.has(key) and c[key] != was.get(key):
			return true
	for uid: String in c["units"]:
		var now: Dictionary = (c["units"][uid] as Dictionary).duplicate()
		var then: Dictionary = (was["units"].get(uid, {}) as Dictionary).duplicate()
		# Следил за кустом и потерял Ноя — не ответ; заметил, как Ной вошёл, — ответ.
		if now.erase("watching_bush") and not then.has("watching_bush"):
			return true
		then.erase("watching_bush")
		if then.has("dir") and int(now["dir"]) == _followed.get(uid, -1):
			then["dir"] = now["dir"]
		if now != then:
			return true
	return false


## После первого шага записаны только команды боя (трата закрыла бы отмену сама) и взгляд.
static func _only_steps_recorded() -> bool:
	for entry: Array in Recorder.commands.slice(int(_start["mark"])):
		var verb: String = str(entry[2]).get_slice(":", 0)
		if not Combat.handles(verb) and not LOOKS.has(verb):
			return false
	return true


static func _memory() -> Dictionary:
	var out: Dictionary = {}
	for key: String in Head.MEMORY_KEYS + MEMORY_MORE:
		var value: Variant = Head.get(key)
		out[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	return out


static func _remembers_the_same() -> bool:
	var was: Dictionary = _start["head"]
	for key: String in was:
		if Head.get(key) != was[key]:
			return false
	return true


# --- внутреннее -------------------------------------------------------------------

## Снимки, расчёт срыва и пассивный Ной назад не ходят.
static func _off() -> bool:
	return RunState.building or RunState.simulating


static func _same_turn(c: Dictionary) -> bool:
	return is_same(_fight, c) and _turn == int(c["turn"])


## Новый бой или ход: запомнить, что Ной видит до первой команды.
static func _follow(c: Dictionary) -> void:
	if _same_turn(c):
		return
	if not is_same(_fight, c):
		_fight = c
		_known = {}
	_turn = int(c["turn"])
	_met = {}
	_drop("")
	_survey(c)


## Переписать всё, что лежит вокруг, и отметить то, что Ной уже видит. Пока время стоит, вещи лежат на месте.
static func _survey(c: Dictionary) -> void:
	_unseen = {}
	for k: Array in c["knives"]:
		_place("knife:%d,%d" % [k[0], k[1]], Vector2i(int(k[0]), int(k[1])))
	for g: Array in WorldState.ground:
		_place("item:%d,%d:%s" % g, CombatGrid.from_world(Vector2i(int(g[0]), int(g[1])), c))
	for t: Dictionary in WorldTraces.current():
		var cell: Vector2i = t["cell"]
		_place("trace:%d,%d:%s" % [cell.x, cell.y, t["label"]], CombatGrid.from_world(cell, c))
	for b: Dictionary in FallenState.of().bodies:
		_place("body:%s:%s" % [b["battle"], b["uid"]], CombatGrid.from_world(Vector2i(int(b["x"]), int(b["y"])), c))
	_glance(c)


static func _place(key: String, at: Vector2i) -> void:
	if not _known.has(key):
		_unseen[key] = at


static func _smoke(at: Vector2i) -> bool:
	return Combat.smoke_between(_fight, at, at)


static func _drop(why: String) -> void:
	_start = {}
	_closed = why


## Тот же словарь боя с прежним содержимым: интерфейс узнаёт бой по ссылке.
static func _put_fight(from: Dictionary) -> void:
	var copy: Dictionary = from.duplicate(true)
	_fight.clear()
	_fight.merge(copy)
