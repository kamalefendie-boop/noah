extends RefCounted
## Работа tools/fight_sim.gd (#650): Ной-бот в пробных боях (data/arena.json) и бои без Ноя.
## Один объект — один бой одной манерой. Бот ходит только командами игрока и видит то же, что они;
## правил боя здесь нет, всё спрашивается у Combat. Своя жизнь — в отдельном профиле (ArenaSession).
##
## Новая манера: запись в STYLES и функция хода с именем из turn. needs — команды, без которых манеры
## нет: чего Combat не знает (Combat.handles), то в таблице — «нет в этой версии».

const EachArc = preload("res://tools/each_arc.gd")
const STYLES: Array[Dictionary] = [
	{"id": "still", "title": "стоит на месте", "needs": [], "turn": "_turn_still"},
	{"id": "throw", "title": "бросает издалека", "needs": [], "turn": "_turn_throw"},
	{"id": "melee", "title": "бьёт вблизи", "needs": [], "turn": "_turn_melee"},
	{"id": "push", "title": "толкает", "needs": [PUSH], "turn": "_turn_push"},
	{"id": "dodge", "title": "уворачивается", "needs": [DODGE], "turn": "_turn_dodge", "dodges": true},
	{"id": "rest", "title": "бегает и отдыхает", "needs": [REST], "turn": "_turn_rest"},
	{"id": "flee", "title": "убегает", "needs": [], "turn": "_turn_flee"},
	{"id": "slip", "title": "убегает и крадётся", "needs": [], "turn": "_turn_slip", "dodges": true},
	{"id": "wait", "title": "ждёт, пока выдохнутся", "needs": [], "turn": "_turn_wait", "dodges": true},
	{"id": "late", "title": "раненый убегает", "needs": [], "turn": "_turn_late", "dodges": true},
	{"id": "smart", "title": "по обстановке", "needs": [], "turn": "_turn_smart", "dodges": true},
]

# --- имена правил из #639–#643: в коде их ещё нет, поправить здесь, когда появятся -------------
const PUSH: String = "cpush"
const DODGE: String = "cdodge"
const REST: String = "crest"
const PUSH_ARG: String = "cpush:%s"
const DODGE_ARG: String = "cdodge:%d,%d"
const DODGE_NO: String = "cdodge:no"
## Строка боя, когда удар пришёл в открытого Ноя (CombatStrikes._wound).
const OPEN_LINE: String = "тяжело ранит Ноя"

## Куда сдвинут старт Ноя, метров: клетки вокруг места из данных боя.
const SHIFTS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(0, 2),
		Vector2i(-2, 0), Vector2i(0, -2)]
## С какого расстояния бот бросает и докуда отходит, метров.
const THROW_FROM: int = 4
## Сколько ходов подряд «по обстановке» терпит без дела, потом уходит из боя.
const PATIENCE: int = 4
## Во сколько бот ценит сбитый удар врага, которого нож не ранит (рана — 10).
const STOPPED: int = 6
## Во сколько «по обстановке» ценит лишнего врага, который его достанет (рана врагу — 10).
const RISK: int = 8
## Шагов мира на ход с запасом: дальше бой не идёт, а висит.
const STEPS_PER_TURN: int = 200
const LOWEST: int = -1000000000

## Бои без Ноя: броня/оружие.
const KITS: Array[String] = ["none/light", "none/heavy", "light/light", "light/heavy", "plate/light", "plate/heavy"]
const MAIN_PAIRS: Array[String] = ["none/light:none/light", "light/light:light/light", "light/light:none/light",
		"light/heavy:light/light", "plate/heavy:light/light", "plate/heavy:plate/light"]
const DUEL_FIGHT: String = "duel"  # место боёв без Ноя — площадь этого пробного боя
const DUEL_ID: String = "fight_sim_duel"
const KIT_WORDS: Dictionary = {"none": "без брони", "light": "лёгкая", "plate": "латы"}

static var _old_cache: String = ""
static var _old_arc: Array = []  # что вернуть после боёв пробы: подмена арок, код арки

var c: Dictionary
var life: int
var dodges: bool
var aim: int
var hand: String  # зерно руки бота: у каждого боя прогона своё
var tries: int = 0
var idle: int = 0
var serial: int = -1
var done: Dictionary = {}  # что сделал -> сколько раз
var paid: Dictionary = {}  # на что -> сколько сил
var open_turns: Dictionary = {}  # ход -> true: Ной был открыт
var endings: Array[String] = []


# --- прогон и таблица ----------------------------------------------------------

## arc — код пробы (arcs.json → drafts): тогда бои — её, а не пробные. first — кто начинает: noah, enemy или как в данных.
static func enter(profile: String, arc: String = "", first: String = "") -> void:
	_old_cache = Snapshots.cache_dir
	Snapshots.cache_dir = profile + "snapshots/"
	_old_arc = []
	if arc != "":
		_old_arc = [ArcData.arcs_override, ArcData.arc_id()]
		_use_arc([_draft(arc)], arc)
	ArenaSession.enter(profile)
	if arc != "":
		ArenaSession.extra = _arc_fights(first)


static func _use_arc(override: Array, id: String) -> void:
	ArcData.arcs_override = override
	ArcData.clear_cache()
	ArcData.use_arc(id)
	World.load_arc()


static func _draft(id: String) -> Dictionary:
	for d: Dictionary in EachArc.drafts():
		if str(d["id"]) == id:
			return d.duplicate()
	return {}


static func _arc_ids(arc: String) -> Array:
	var dir: String = str(_draft(arc).get("dir", "")) + "combats"
	return Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".json")).map(
			func(f: String) -> String: return f.get_basename())


## Бои арки в том же виде, что пробные. Ной — в четырёх метрах от ближнего врага, свои — рядом с ним, день; что
## бой меняет в мире, не считаем.
static func _arc_fights(first: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in _arc_ids(ArcData.arc_id()):
		var fight: Dictionary = (ArcData.load_json("combats/%s.json" % id) as Dictionary).duplicate(true)
		fight["on_win"] = []
		fight["on_flee"] = []
		if first != "":
			fight["attacker"] = first
		var foes: Array[Vector2i] = []
		var taken: Array[Vector2i] = []
		for u: Dictionary in fight["units"]:
			var at: Vector2i = Vector2i(int(u["cell"][0]), int(u["cell"][1]))
			taken.append(at)
			if str(u.get("side", "enemy")) == "enemy":
				foes.append(at)
		var rect: Rect2i = Rules.ctx()["zone_rects"][str(fight["zone"])]
		var best: Vector2i = rect.get_center()
		var least: int = 1 << 20
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var cell: Vector2i = Vector2i(x, y)
				var off: int = absi(foes.map(func(f: Vector2i) -> int: return Rules.dist(cell, f)).min() - THROW_FROM)
				if off < least and Grid.is_walkable(cell) and not taken.has(cell):
					least = off
					best = cell
		var near: Vector2i = foes[0]
		for f: Vector2i in foes:
			if Rules.dist(best, f) < Rules.dist(best, near):
				near = f
		var dir: int = Rules.dir_towards(best, near)
		taken.append(best)
		var people: Dictionary = {}
		for code: String in fight.get("ours", []):
			for d: Vector2i in WorldState.DIRS:
				if Grid.is_walkable(best + d) and not taken.has(best + d):
					taken.append(best + d)
					people[code] = [best.x + d.x, best.y + d.y, dir]
					break
		out.append({"id": id, "title": str(fight.get("label", id)), "note": "", "time": "d2 12:00", "noah": [best.x, best.y, dir],
				"knives": 4, "people": people, "fight": fight})
	return out


## Свой профиль за собой убираем; чужую папку не трогаем.
static func leave(profile: String) -> void:
	ArenaSession.extra = []
	if not _old_arc.is_empty():
		_use_arc(_old_arc[0], _old_arc[1])
	ArenaSession.leave()
	Snapshots.cache_dir = _old_cache
	if not profile.begins_with("user://") or not profile.ends_with("fight_sim/"):
		return
	for dir: String in [profile + "snapshots/", profile]:
		for file: String in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
			DirAccess.remove_absolute(dir + file)
		DirAccess.remove_absolute(dir)


## Что не так с параметрами: пусто — всё верно.
static func check(opts: Dictionary) -> String:
	var arc: String = str(opts["arc"])
	if arc != "" and _draft(arc).is_empty():
		return "Нет такой пробы: %s. Есть: %s" % [arc, ", ".join(PackedStringArray(EachArc.drafts().map(func(d: Dictionary) -> String: return str(d["id"]))))]
	if not str(opts["first"]) in ["", "noah", "enemy"]:
		return "--first — кто начинает. Есть: noah, enemy"
	var known: Array = ArenaSession.fights().map(func(f: Dictionary) -> String: return str(f["id"])) if arc == "" else _arc_ids(arc)
	for id: String in _split(opts["fight"]):
		if id != "all" and not known.has(id):
			return "Нет такого боя: %s. Есть: all, %s" % [id, ", ".join(PackedStringArray(known))]
	var styles: Array = STYLES.map(func(s: Dictionary) -> String: return str(s["id"]))
	for id: String in _split(opts["style"]):
		if id != "all" and not styles.has(id):
			return "Нет такой манеры: %s. Есть: all, %s" % [id, ", ".join(PackedStringArray(styles))]
	for size: String in _split(opts["sizes"]):
		if not size in ["1", "2", "3"]:
			return "--sizes — через запятую 1, 2, 3, а не «%s»" % size
	for pair: String in _pairs(str(opts["pairs"])):
		var kits: PackedStringArray = pair.split(":")
		if kits.size() != 2 or not KITS.has(kits[0]) or not KITS.has(kits[1]):
			return "Нет такой пары: %s. Есть: main, all или <броня/оружие>:<броня/оружие> из %s" % [pair, ", ".join(PackedStringArray(KITS))]
	return ""


static func _split(v: Variant) -> PackedStringArray:
	return str(v).split(",", false)


static func fights(which: String) -> Array[String]:
	var out: Array[String] = []
	for f: Dictionary in (ArenaSession.fights() if ArenaSession.extra.is_empty() else ArenaSession.extra):
		if _split(which).has("all") or _split(which).has(str(f["id"])):
			out.append(str(f["id"]))
	return out


static func fight_title(id: String) -> String:
	return "%s — %s" % [id, ArenaSession.find(id)["title"]]


static func skipped(id: String) -> String:
	return "Пропущен: бой не начинается сам, пока Ноя не заметят." if bool(ArenaSession.find(id).get("quiet", false)) else ""


static func head() -> Array[String]:
	return ["Манера", "Победы", "Смерти", "Ушёл", "Застрял", "Цель сорвана", "Ходы боя", "Всего ходов", "Раны выжившего", "Открыт, раз",
			"Сделал за бой", "Силы за бой"]


static func rows(fight: String, opts: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	var starts: Array[Vector2i] = _starts(fight)
	var memory: Dictionary = _memory(fight, opts) if opts["memory"] else {}
	for style: Dictionary in STYLES:
		if not _split(opts["style"]).has("all") and not _split(opts["style"]).has(str(style["id"])):
			continue
		var missing: Array[String] = missing_verbs(style)
		if not missing.is_empty():
			var gone: Array = head().map(func(_column: String) -> String: return "—")
			gone[0] = style["title"]
			gone[head().find("Сделал за бой")] = "нет в этой версии: %s" % ", ".join(PackedStringArray(missing))
			out.append(gone)
			continue
		var results: Array[Dictionary] = []
		for run: int in int(opts["runs"]):
			results.append(play(fight, style, starts[run % starts.size()], run, opts, memory))
		out.append(_row(str(style["title"]), results))
	return out


## Каких команд этой манеры игра ещё не знает.
static func missing_verbs(style: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for verb: String in style["needs"]:
		if not Combat.handles(verb):
			out.append(verb)
	return out


static func _row(title: String, results: Array[Dictionary]) -> Array:
	var n: int = results.size()
	var count: Dictionary = {}
	var sum: Dictionary = {"fought": 0, "turns": 0, "wounds": 0, "open": 0}
	var all_done: Dictionary = {}
	var all_paid: Dictionary = {}
	for r: Dictionary in results:
		count[r["end"]] = int(count.get(r["end"], 0)) + 1
		sum["fought"] += int(r["fought"])
		sum["turns"] += int(r["turns"])
		sum["open"] += int(r["open"])
		if str(r["end"]) != "смерть":
			sum["wounds"] += int(r["wounds"])
		if bool(r["goal_lost"]):
			count["goal"] = int(count.get("goal", 0)) + 1
		_add(all_done, r["done"])
		_add(all_paid, r["paid"])
	var alive: int = n - int(count.get("смерть", 0))
	var goal: String = str(count.get("goal", 0)) if results[0]["has_goal"] else "—"
	return [title, count.get("победа", 0), count.get("смерть", 0), count.get("ушёл", 0), count.get("застрял", 0), goal,
			"%.1f" % (float(sum["fought"]) / n), "%.1f" % (float(sum["turns"]) / n),
			"%.1f" % (float(sum["wounds"]) / Combat.WOUND_HALVES / alive) if alive > 0 else "—",
			"%.1f" % (float(sum["open"]) / n), _spent(all_done, n), _spent(all_paid, n)]


static func _add(to: Dictionary, more: Dictionary) -> void:
	for k: String in more:
		to[k] = int(to.get(k, 0)) + int(more[k])


## Среднее за бой, частое — первым.
static func _spent(what: Dictionary, n: int) -> String:
	var keys: Array = what.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return what[a] > what[b] if what[a] != what[b] else a < b)
	return ", ".join(PackedStringArray(keys.map(func(k: String) -> String: return "%s %.1f" % [k, float(what[k]) / n])))


# --- один бой ------------------------------------------------------------------

## Клетки, с которых Ной может начать: проходимые, в месте боя и никем не занятые.
static func _starts(fight: String) -> Array[Vector2i]:
	_set_up(fight)
	var f: Dictionary = Combat.combats[fight]
	var home: Vector2i = WorldState.noah_cell()
	var taken: Array[Vector2i] = []
	for u: Dictionary in f["units"]:
		taken.append(Vector2i(int(u["cell"][0]), int(u["cell"][1])))
	for code: String in f["ours"]:
		taken.append(WorldState.person_cell(code))
	var out: Array[Vector2i] = []
	for shift: Vector2i in SHIFTS:
		var at: Vector2i = home + shift
		if Grid.is_walkable(at) and Rules.in_zone(at, str(f["zone"])) and not taken.has(at):
			out.append(at)
	return out


static func _set_up(fight: String) -> void:
	WorldState.combat = {}  # прошлый бой мог застрять
	World.clear_queue()
	for e: String in ArenaSession.set_up(fight):
		push_error("fight_sim: " + e)


## Память прошлой жизни: этот же бой Ной уже видел, стоя на месте. Враги знакомы, остальное — как новое.
static func _memory(fight: String, opts: Dictionary) -> Dictionary:
	play(fight, STYLES[0], _starts(fight)[0], 0, opts, {})
	return {"combat_memory": Head.combat_memory.duplicate(true), "reactions_seen": Head.reactions_seen.duplicate(true)}


static func play(fight: String, style: Dictionary, start: Vector2i, run: int, opts: Dictionary, memory: Dictionary) -> Dictionary:
	_set_up(fight)
	WorldState.noah_x = start.x
	WorldState.noah_y = start.y
	for key: String in memory:
		Head.set(key, (memory[key] as Dictionary).duplicate(true))
		Head.total_lives = 2  # помнит из прошлой жизни
	var bot: RefCounted = (load("res://tools/fight_sim_styles.gd") as GDScript).new()
	bot.set("dodges", bool(style.get("dodges", false)))
	bot.set("aim", int(opts["aim"]))
	bot.set("hand", "sim|%s|%d" % [fight, run])
	return bot.call("_play", fight, str(style["turn"]), int(opts["turns"]))


## Довести начатый бой до конца «по обстановке», с уворотом: так проверяют и бои самой арки.
static func finish_fight(hand_seed: String, limit: int) -> Dictionary:
	var bot: RefCounted = (load("res://tools/fight_sim_styles.gd") as GDScript).new()
	bot.set("dodges", true)
	bot.set("aim", 80)
	bot.set("hand", hand_seed)
	return bot.call("_play", "", "_turn_smart", limit)


## fight пусто — бой уже идёт.
func _play(fight: String, turn: String, limit: int) -> Dictionary:
	life = Head.life
	Combat.combat_ended.connect(_on_ended)
	if fight != "":
		ArenaSession.begin(fight)
	c = WorldState.combat  # эта же таблица остаётся у бота и после конца боя
	_watch()
	var turns: int = 0
	var fought: int = 0  # последний ход, когда хоть один враг ещё дрался, а не бежал
	for i: int in limit * STEPS_PER_TURN:
		if not _going() or int(c["turn"]) > limit:
			break
		turns = int(c["turn"])
		if str(c["phase"]) == "noah":
			if _foes().any(func(uid: String) -> bool: return not CombatAI.breaks(c, uid)):
				fought = turns
			call(turn)
			if _mine():
				_note_open()
				_do("cend")
		elif str(c["phase"]) == "grab":
			_do("cgrab:free", "вырвался")
		elif Combat.waits_for_noah():
			_answer_blow()
		else:
			World.step()
			_watch()
	Combat.combat_ended.disconnect(_on_ended)
	var end: String = "застрял"
	if Head.life != life:
		end = "смерть"
	elif not endings.is_empty():
		end = "ушёл" if endings[0] == "flee" else "победа"
	var goals: Dictionary = c["goals"]
	return {"end": end, "turns": turns, "fought": fought, "wounds": WorldState.noah_wounds, "open": open_turns.size(), "done": done,
			"paid": paid, "has_goal": not goals.is_empty(), "goal_lost": goals.values().has("failed")}


func _on_ended(outcome: String) -> void:
	endings.append(outcome)


func _going() -> bool:
	return Combat.is_active() and Head.life == life


## Ход всё ещё Ноя: бой не кончился, Ной жив, ждут его команду.
func _mine() -> bool:
	return _going() and Combat.is_noah_turn()


## Команда игрока. true — игра её приняла (что-то изменилось). label — под каким именем считать.
func _do(cmd: String, label: String = "") -> bool:
	if not Combat.handles(cmd.get_slice(":", 0)):
		return false
	var before: Array = _state()
	var power: int = _power()
	World.submit(cmd)
	World.step()
	_watch()
	if _state() == before:
		return false
	if label != "":
		done[label] = int(done.get(label, 0)) + 1
		if power > _power():
			paid[label] = int(paid.get(label, 0)) + power - _power()
	return true


## Действие хода: второе за ход считается ещё и отдельно, а силы — на него.
func _act(cmd: String, label: String) -> bool:
	var second: bool = bool(c["acted"])
	var power: int = _power()
	if not _do(cmd, label):
		return false
	if second:
		done["второе действие"] = int(done.get("второе действие", 0)) + 1
		if power > _power():
			paid[label] = int(paid[label]) - (power - _power())
			if paid[label] == 0:
				paid.erase(label)
			paid["второе действие"] = int(paid.get("второе действие", 0)) + power - _power()
	return true


func _state() -> Array:
	return [Combat.is_active(), Head.life, c["turn"], c["phase"], CombatGrid.noah(c), WorldState.noah_heading, c["acted"],
			c["moves"], c["held"], WorldState.items.duplicate(true), _power(), c.get("shoved", -1)]


func _power() -> int:
	return CombatForce.left(c)


## Попал ли бот в полосу: чистая функция от зерна и номера попытки.
func _hit() -> bool:
	tries += 1
	return Rng.roll("%s|%d" % [hand, tries], 100) < aim


# --- открыт ли Ной ---------------------------------------------------------------

## Конец хода Ноя: открыт — держат, сбит с ног, сил ноль или так считает сам бой.
func _note_open() -> void:
	if CombatHolds.holder_in(c) != "" or _power() == 0 or CombatOpen.state(c, Combat.NOAH) != "":
		open_turns[int(c["turn"])] = true


## Чужой ход: удар пришёл в открытого.
func _watch() -> void:
	if Combat.show_serial == serial:
		return
	serial = Combat.show_serial
	for e: Dictionary in Combat.show_events:
		if str(e["k"]) == "say" and str(e["who"]) == Combat.NOAH and str(e["text"]).ends_with(OPEN_LINE):
			open_turns[int(c["turn"])] = true


# --- что бот знает о поле --------------------------------------------------------

func _me() -> Vector2i:
	return CombatGrid.noah(c)


func _foes() -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid) and not Combat.civilian(c, uid):
			out.append(uid)
	return out


func _nearest(cell: Vector2i) -> int:
	var near: int = 99
	for uid: String in _foes():
		near = mini(near, Rules.dist(cell, Combat.pos(c, uid)))
	return near


## Достанет ли враг клетку в свой ход: грубо, по расстоянию. Укрытие и линию выстрела не считаем — стрелок
## сперва перебежит.
func _reaches(uid: String, cell: Vector2i) -> bool:
	var u: Dictionary = c["units"][uid]
	if CombatStrikes.shoots(c, uid):
		var at: Vector2i = Combat.pos(c, uid)
		var d: int = Rules.dist(at, cell)
		return int(u["lost"]) <= 0 and not Combat.down(c, uid) and d <= CombatGrid.cells(int(u["range"]), c) \
				and CombatGrid.clear(c, at, cell) and not Combat.smoke_between(c, at, cell) \
				and (d <= CombatGrid.cells(Combat.COVER_CLOSE, c) or Perception.zone_flag(CombatGrid.world(cell, c), "cover") == "")
	var far: int = CombatStrikes.reach(c, uid)
	return not Combat.down(c, uid) and int(u["lost"]) <= 0 \
			and Rules.dist(cell, Combat.pos(c, uid)) <= far + CombatFatigue.moves(c, uid)


func _danger(cell: Vector2i) -> int:
	return _foes().filter(func(uid: String) -> bool: return _reaches(uid, cell) and not _shielded(uid, cell)).size()


## Стрелок уже держит Ноя на мушке, а клетка — за спиной другого бойца: стрела достанется тому (#707).
func _shielded(uid: String, cell: Vector2i) -> bool:
	if not CombatStrikes.shoots(c, uid) or not CombatAI.clean_shot(c, uid, Combat.pos(c, uid), Combat.NOAH):
		return false
	var first: String = CombatStrikes.in_the_way(c, uid, Combat.NOAH, Combat.pos(c, uid), cell)
	return first != "" and CombatGrid.clear(c, Combat.pos(c, uid), cell)


func _outside(cell: Vector2i) -> bool:
	return str(c["zone"]) != "" and not Rules.in_zone(CombatGrid.world(cell, c), str(c["zone"]))


## Куда Ной дойдёт в этот ход, не сходя с поля и не наступая в масло и угли: клетка -> шагов. Своя — 0.
func _ways() -> Dictionary:
	var out: Dictionary = {_me(): 0}
	var left: int = CombatNoah.noah_cells_left()
	if not _mine() or left <= 0 or CombatHolds.holder_in(c) != "":
		return out
	var taken: Array[Vector2i] = Combat.occupied(c, Combat.NOAH)
	for y: int in range(-left, left + 1):
		for x: int in range(-left, left + 1):
			var cell: Vector2i = _me() + Vector2i(x, y)
			if out.has(cell) or not CombatGrid.walkable(cell, c) or _outside(cell):
				continue
			var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, cell, true, taken)
			if not path.is_empty() and path.size() <= left \
					and not path.any(func(at: Vector2i) -> bool: return Combat.oil_at(c, at) or Combat.embers_at(c, at)):
				out[cell] = path.size()
	return out


## Раны ножом вблизи из клетки cell; добивающий удар дороже. 0 — не возьмёт.
func _stab_worth(uid: String, cell: Vector2i) -> int:
	if int(WorldState.items["knives"]) <= 0 or Rules.dist(cell, Combat.pos(c, uid)) != 1:
		return 0
	var blow: int = CombatStrikes.noah_blow(c, uid) if cell == _me() else CombatStrikes.noah_blow(c, uid, cell)
	return _worth(uid, blow)


## То же для ножа издалека (сторона — по клетке cell, броня — как если бы Ной бросал отсюда).
func _throw_worth(uid: String, cell: Vector2i) -> int:
	if int(WorldState.items["knives"]) <= 0 or not CombatStrikes.can_hit_from(c, cell, Combat.pos(c, uid)):
		return 0
	var worth: int = _worth(uid, CombatStrikes.throw_wounds(c, uid, CombatOpen.NONE if cell == _me() else cell))
	return STOPPED if worth == 0 and CombatStrikes.throw_stops(c, uid) and _reaches(uid, _me()) else worth


func _worth(uid: String, wounds: int) -> int:
	if wounds <= 0:
		return 0
	var left: int = Combat.wounds_left(c, uid)
	return mini(wounds, left) * 10 + (15 if wounds >= left else 0)


## Во что влетит враг, если толкнуть его из клетки cell: 2 — огонь, 1 — преграда или боец, 0 — пусто.
func _push_gain(uid: String, cell: Vector2i) -> int:
	if Rules.dist(cell, Combat.pos(c, uid)) != 1:
		return 0
	var plan: Dictionary = CombatPush.outcome(c, uid, cell)
	return (1 if plan["open"] else 0) + (1 if plan["burns"] else 0)


# --- что бот умеет ---------------------------------------------------------------

## Дойти до клетки с наибольшей оценкой; поровну — ближе. Оценка — целое число.
func _go(score: Callable) -> bool:
	var ways: Dictionary = _ways()
	var best: Vector2i = _me()
	var top: int = LOWEST
	for cell: Vector2i in ways:
		var s: int = int(score.call(cell)) * 100 - int(ways[cell])
		if s > top:
			top = s
			best = cell
	return best != _me() and _do("cmove:%d,%d" % [best.x, best.y])


## Схвачен — вырваться. true — всё ещё держат.
func _held() -> bool:
	if CombatHolds.holder_in(c) != "":
		_act("cfree", "вырвался")
	return not _mine() or CombatHolds.holder_in(c) != ""


## Повернуться к врагу, чтобы видеть его: бросок и подбор — только в поле зрения.
func _face(at: Vector2i) -> void:
	if at != _me() and not Combat.noah_sees_cell(c, at):
		_do("cface:%d" % Rules.dir_towards(_me(), at))


func _stab_best() -> bool:
	var best: String = _best(func(uid: String) -> int: return _stab_worth(uid, _me()))
	return best != "" and _act("cstab:" + best, "удар")


## Бросить нож в самого выгодного; ножей нет — вещь в ближнего.
func _throw_best() -> bool:
	var best: String = _best(func(uid: String) -> int: return _throw_worth(uid, _me()))
	if best != "":
		return _throw(best, Combat.KNIFE_ITEM)
	for item: String in CombatStrikes.throwables():
		best = _best(func(uid: String) -> int:
			return 100 - Rules.dist(_me(), Combat.pos(c, uid)) if CombatStrikes.can_hit_from(c, _me(), Combat.pos(c, uid)) else 0)
		if item != Combat.KNIFE_ITEM and best != "":
			return _throw(best, item)
	return false


func _throw(uid: String, item: String) -> bool:
	_face(Combat.pos(c, uid))
	if not _mine() or not CombatStrikes.can_throw(uid, item):
		return false
	var knife: bool = item == Combat.KNIFE_ITEM
	return _act("cthrow:%s,body,auto,%s" % [uid, item], "бросок" if knife else "вещь")


## Враг с наибольшей оценкой выше нуля; пусто — такого нет.
func _best(score: Callable) -> String:
	var out: String = ""
	var top: int = 0
	if _mine():
		for uid: String in _foes():
			var s: int = int(score.call(uid))
			if s > top:
				top = s
				out = uid
	return out


## Ножей нет — подобрать с земли или из павшего, сколько хватит шагов.
func _collect() -> void:
	if int(WorldState.items["knives"]) > 0:
		return
	var spots: Array[Vector2i] = []
	for k: Array in c["knives"]:
		spots.append(Vector2i(int(k[0]), int(k[1])))
	var bodies: Array = FallenState.of().bodies
	for body: Dictionary in bodies:
		if not (body["knives"] as Array).is_empty():
			spots.append(CombatGrid.from_world(Vector2i(int(body["x"]), int(body["y"])), c))
	if spots.is_empty():
		return
	_go(func(cell: Vector2i) -> int:
		var near: int = 99
		for at: Vector2i in spots:
			near = mini(near, Rules.dist(cell, at))
		return -maxi(near, 1))  # подбирают и с соседней клетки
	for at: Vector2i in spots:
		if _mine() and Rules.dist(_me(), at) <= 1:
			_face(at)
			if _mine() and Combat.can_pick(at):
				_do("cpick:%d,%d" % [at.x, at.y], "подобрал")
	for i: int in bodies.size():
		if _mine() and Combat.can_recover(i):
			_do("crecover:%d" % i, "подобрал")


## Отойти подальше, но не дальше, чем бросок.
func _back_off() -> void:
	if _mine():
		var far: int = CombatGrid.cells(THROW_FROM, c)
		_go(func(cell: Vector2i) -> int: return mini(_nearest(cell), far) - _danger(cell))


func _rest() -> bool:
	return _mine() and _act(REST, "отдышался")


# --- манеры ------------------------------------------------------------------------

func _turn_still() -> void:
	pass


## Держит дистанцию: бросок, второй — если правила дают, и назад.
func _turn_throw() -> void:
	if _held():
		return
	if not _throw_best():
		_collect()
		var far: int = CombatGrid.cells(THROW_FROM, c)
		_go(func(cell: Vector2i) -> int:
			var clear: bool = _foes().any(func(uid: String) -> bool: return CombatStrikes.can_hit_from(c, cell, Combat.pos(c, uid)))
			return (50 if clear else 0) - absi(_nearest(cell) - far))
		_throw_best()
	_throw_best()
	_back_off()


## Лезет вплотную с той стороны, где нож возьмёт больше.
func _turn_melee() -> void:
	if _held():
		return
	_collect()
	if not _stab_best():
		_go(func(cell: Vector2i) -> int:
			var top: int = 0
			for uid: String in _foes():
				top = maxi(top, _stab_worth(uid, cell))
			return top * 100 - _nearest(cell))
		_stab_best()
	_stab_best()


## Ищет врага, у которого за спиной преграда: толкнул — добил. Нет такого — толкает к ней.
func _turn_push() -> void:
	if _held():
		return
	_collect()
	_go(func(cell: Vector2i) -> int:
		var top: int = 0
		for uid: String in _foes():
			top = maxi(top, _push_gain(uid, cell))
		return top * 100 - _nearest(cell))
	var target: String = _best(func(uid: String) -> int:
		return 1 + _push_gain(uid, _me()) if CombatPush.can_push(uid) else 0)
	if target != "":
		_act(PUSH_ARG % target, "толчок")
	_stab_best()


## Ждёт удара лицом к врагу и бьёт того, кто открылся.
func _turn_dodge() -> void:
	if _held():
		return
	_collect()
	var opened: Array[String] = _foes().filter(func(uid: String) -> bool: return CombatOpen.state(c, uid) != "")
	_go(func(cell: Vector2i) -> int:
		var top: int = 0
		for uid: String in opened:
			top = maxi(top, _stab_worth(uid, cell))
		return top * 100 - maxi(_nearest(cell), 2))
	if not opened.is_empty():
		_stab_best()
	var near: String = _best(func(uid: String) -> int: return 100 - Rules.dist(_me(), Combat.pos(c, uid)))
	if near != "":
		_face(Combat.pos(c, near))


## Полон сил — дерётся вблизи, иначе бежит и отдыхает.
func _turn_rest() -> void:
	if _held():
		return
	if _power() >= CombatForce.FULL - 1:
		_turn_melee()
	else:
		_go(func(cell: Vector2i) -> int: return _nearest(cell))
		_rest()


## Бежит к ближнему краю поля, до которого успеет раньше врагов; рывок — если он есть.
func _turn_flee() -> void:
	if _held():
		return
	if _outside(_me()):
		_go_out()
		return
	var goal: Vector2i = _exit()
	var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, goal) if goal != _me() else ([] as Array[Vector2i])
	if path.is_empty():
		_go(func(cell: Vector2i) -> int: return _nearest(cell))
		return
	# Без сил он открыт: последнюю точку — только на то, чтобы уйти совсем.
	var need: int = CombatForce.dashes_for(c, path.size())
	for _i: int in need if need >= 0 else _power() - 1:
		_do("cdash", "рывок")
	var at: Vector2i = path[mini(path.size(), CombatNoah.noah_cells_left()) - 1] if CombatNoah.noah_cells_left() > 0 else _me()
	if _mine() and at != _me():
		_do("cmove:%d,%d" % [at.x, at.y])


## Бежит, а за краем, когда скрылся из виду, — крадётся: не видно издалека и не слышно (#694).
func _turn_slip() -> void:
	var lost: bool = _outside(_me()) and not Combat.enemy_sees_noah(c) and not CombatChase.track(c)
	if lost != WorldState.sneak:
		_do("sneak:%s" % ("on" if lost else "off"))
	_turn_flee()


## Дерётся по обстановке; ранен или почти без сил — уходит.
func _turn_late() -> void:
	if WorldState.noah_wounds > 0 or _power() <= CombatForce.N["low"]:
		_turn_slip()
	else:
		_turn_smart()


## Убегает, пока враги не выдохнутся; бьёт и бросает только в открытых.
func _turn_wait() -> void:
	if _held():
		return
	for i: int in 2:
		var best: Array = []
		var top: int = 0
		var ways: Dictionary = _ways()
		for cell: Vector2i in ways:
			for uid: String in _foes():
				if CombatOpen.state(c, uid) == "" and CombatOpen.why(c, uid, Combat.NOAH, cell) == "":
					continue
				var s: int = maxi(_throw_worth(uid, cell), _stab_worth(uid, cell)) * 10 - _danger(cell) * 30 - int(ways[cell])
				if s > top:
					top = s
					best = [cell, uid]
		if best.is_empty() or not Combat.action_ready(c) or bool(c["acted"]) and _power() <= CombatForce.N["second"]:
			break
		if best[0] != _me():
			_do("cmove:%d,%d" % [best[0].x, best[0].y])
		if not _mine() or _me() != best[0]:
			return
		if _throw_worth(best[1], _me()) >= _stab_worth(best[1], _me()):
			_throw(best[1], Combat.KNIFE_ITEM)
		else:
			_act("cstab:" + best[1], "удар")
		if not _mine():
			return
	_collect()
	_go(func(cell: Vector2i) -> int: return mini(_nearest(cell), 9) - _danger(cell) * 20)
	if not bool(c["acted"]) and _power() < CombatForce.FULL:
		_rest()


## Уже за краем: прочь от врагов, куда угодно.
func _go_out() -> void:
	var best: Vector2i = _me()
	for cell: Vector2i in CombatNoah.noah_reach():
		if _outside(cell) and _nearest(cell) > _nearest(best):
			best = cell
	if best != _me():
		_do("cmove:%d,%d" % [best.x, best.y])


func _exit() -> Vector2i:
	var rect: Rect2i = Rules.ctx()["zone_rects"][str(c["zone"])]
	var from: Vector2i = CombatGrid.from_world(rect.position, c) - Vector2i.ONE
	var to: Vector2i = CombatGrid.from_world(rect.end, c) + Vector2i.ONE
	var best: Vector2i = _me()
	var top: int = LOWEST
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var cell: Vector2i = Vector2i(x, y)
			if (x != from.x and x != to.x and y != from.y and y != to.y) or not _outside(cell) or not CombatGrid.walkable(cell, c):
				continue
			var way: int = Rules.dist(_me(), cell)
			var s: int = mini(_nearest(cell) - way, 3) * 100 - way
			if s > top and not Combat.unit_path(c, Combat.NOAH, cell).is_empty():
				top = s
				best = cell
	return best


## Перебирает удары, броски, толчки, предметы поля и вещи со всех клеток, до которых дойдёт, и берёт лучшее;
## остаток шагов — туда, где меньше достанут. Нечего делать несколько ходов подряд — уходит.
func _turn_smart() -> void:
	if _held():
		return
	if idle >= PATIENCE:
		_turn_flee()
		return
	_collect()
	var acted: bool = false
	for i: int in 3:
		var plan: Dictionary = _best_plan()
		if plan.is_empty():
			break
		var cell: Vector2i = plan["cell"]
		if cell != _me():
			_do("cmove:%d,%d" % [cell.x, cell.y])
		if not _mine() or _me() != cell or not _carry_out(plan):
			break
		acted = true
	if not acted and _bait():
		idle = 0
	else:
		idle = 0 if acted else idle + 1
		_back_off()
	if not acted and _power() < CombatForce.FULL:
		_rest()


## Бить нечего, а силы есть: встать так, чтобы достал один и вблизи, и увернуться — промахи утомляют и
## открывают. true — такое место есть.
func _bait() -> bool:
	if not dodges or _power() < 2 * CombatForce.N["dodge_new"] - (CombatForce.N["rest"] if not bool(c["acted"]) else 0):
		return false
	var score: Callable = func(cell: Vector2i) -> int:
		var near: int = 0
		var far: int = 0
		for uid: String in _foes():
			if _reaches(uid, cell) and not _shielded(uid, cell):
				if CombatStrikes.shoots(c, uid):
					far += 1
				else:
					near += 1
		return (10 if near == 1 else -5 * near) - 20 * far
	if int(_ways().keys().map(score).max()) <= 0:
		return false
	_go(score)
	var close: String = _best(func(uid: String) -> int: return 100 - Rules.dist(_me(), Combat.pos(c, uid)))
	if close != "":
		_face(Combat.pos(c, close))
	return true


func _carry_out(plan: Dictionary) -> bool:
	match str(plan["how"]):
		"stab":
			return _act("cstab:%s" % plan["what"], "удар")
		"push":
			return _act(PUSH_ARG % plan["what"], "толчок")
		"field":
			return _act("cuse:%s" % plan["what"], "предмет поля")
		"throw":
			return _throw(str(plan["what"]), Combat.KNIFE_ITEM)
		"aim":
			_face(Combat.pos(c, str(plan["what"])))
			return _act("cthrow:%s,precise,%s" % [plan["what"], "hit" if _hit() else "miss"], "точный бросок")
	return _throw(str(plan["what"]), str(plan["how"]))


## Лучшее действие и клетка, с которой его сделать: {how, what, cell}. Пусто — ничего стоящего.
func _best_plan() -> Dictionary:
	var best: Dictionary = {}
	var top: int = 0
	if not _mine() or not Combat.action_ready(c) or bool(c["acted"]) and _power() <= CombatForce.N["second"]:
		return best  # последние силы — не на удар: останется открыт
	var ways: Dictionary = _ways()
	var second: bool = _power() >= CombatForce.N["second"]
	var danger: Dictionary = {}
	for cell: Vector2i in ways:
		danger[cell] = _danger(cell)
	var calm: int = int(danger.values().min())
	for cell: Vector2i in ways:
		# Лишняя опасность: сколько врагов достанет Ноя, когда он сделает дело и отойдёт на остаток шагов.
		var left: int = CombatNoah.noah_cells_left() - int(ways[cell])
		var after: int = int(danger[cell])
		for other: Vector2i in ways:
			if Rules.dist(cell, other) <= left:
				after = mini(after, int(danger[other]))
		var risk: int = (after - calm) * RISK * (1 + WorldState.noah_wounds / Combat.WOUND_HALVES)
		for option: Array in _options(cell, second):
			var s: int = (int(option[0]) - risk) * 10 - int(ways[cell])
			if int(option[0]) > 0 and s > top:
				top = s
				best = {"how": option[1], "what": option[2], "cell": cell}
	return best


## Что можно сделать из клетки: [[польза, как, чем или кого]].
func _options(cell: Vector2i, second: bool) -> Array[Array]:
	var out: Array[Array] = []
	for uid: String in _foes():
		out.append([_stab_worth(uid, cell), "stab", uid])
		out.append([_throw_worth(uid, cell) * 9 / 10, "throw", uid])
		if second and _throw_worth(uid, cell) <= STOPPED and int(WorldState.items["knives"]) > 1 \
				and CombatStrikes.can_hit_from(c, cell, Combat.pos(c, uid)) and CombatStrikes.throw_zone(uid, "precise") > 0.0:
			out.append([_worth(uid, 1) * aim / 200, "aim", uid])  # откроет — вторым действием добавит
		if Combat.handles(PUSH) and _push_gain(uid, cell) > 0 and (second or CombatPush.outcome(c, uid, cell)["free"]):
			out.append([_worth(uid, 2) * 9 / 10 + _push_gain(uid, cell), "push", uid])
		for item: String in CombatStrikes.throwables():
			if item != Combat.KNIFE_ITEM and CombatStrikes.can_hit_from(c, cell, Combat.pos(c, uid)):
				var gain: int = 9 if CombatStrikes.item_effect(item) == "oil" else 8
				if second and CombatStrikes.item_effect(item) != "oil" and Rules.dist(cell, Combat.pos(c, uid)) <= CombatNoah.noah_cells_left() + 1:
					# Камень отвернёт, дым спрячет: вторым действием — удар по открытому.
					gain = maxi(gain, _worth(uid, CombatOpen.wounds("light", str(c["units"][uid]["armor"]), true)) * 8 / 10)
				out.append([gain + (4 if _reaches(uid, _me()) else 0), item, uid])
	for fa: Dictionary in Combat.field_actions():
		if Grid.metres(CombatGrid.world(cell, c), fa["cell"]) > 1:
			continue
		var n: int = 0
		for id: String in Combat.unit_ids(c):
			if Combat.active(c, id) and Combat.field_cells(fa["object"], fa["action"], cell).has(Combat.pos(c, id)):
				n += 1 if Combat.opponents(c, Combat.NOAH, id) else -1
		out.append([n * (10 if str(fa["area"]) == "embers" else 7), "field", "%s,%s" % [fa["object"], fa["action"]]])
	return out


## Удар по Ною ждёт ответа: уйти — лучше за спину врагу, прочь от остальных и туда, где замах достанет чужого.
## Последние силы на незнакомый удар не тратит: останется открыт перед следующим.
func _answer_blow() -> void:
	var by: String = CombatDodge.striker()
	var best: Vector2i = _me()
	var top: int = LOWEST
	if dodges and (_power() > CombatDodge.cost(c, by) or WorldState.noah_wounds > 0):
		for cell: Vector2i in CombatDodge.cells(c, by):
			var s: int = 0
			for uid: String in _foes():
				if Rules.dist(cell, Combat.pos(c, uid)) == 1:
					s += 2 if Combat.side_of(Combat.pos(c, uid), Combat.unit_dir(c, uid), cell) == "back" else -1
			if s > top:
				top = s
				best = cell
	if best == _me():
		_do(DODGE_NO)
	else:
		_do(DODGE_ARG % [best.x, best.y], "увернулся")


# --- бои без Ноя ---------------------------------------------------------------------

static func _pairs(which: String) -> Array[String]:
	if which == "main":
		return MAIN_PAIRS
	var out: Array[String] = []
	if which == "all":
		for i: int in KITS.size():
			for j: int in range(i, KITS.size()):
				out.append(KITS[i] + ":" + KITS[j])
	else:
		out.assign(_split(which))
	return out


static func duel_head() -> Array[String]:
	return ["Бой", "Первые", "Вторые", "Взяли первые", "Взяли вторые", "Застрял", "Ходы"]


static func duel_rows(opts: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	for size: String in _split(opts["sizes"]):
		for pair: String in _pairs(str(opts["pairs"])):
			var kits: PackedStringArray = pair.split(":")
			var count: Dictionary = {}
			var turns: int = 0
			for run: int in int(opts["runs"]):
				var r: Array = _duel(int(size), kits[0], kits[1], run, int(opts["turns"]))
				count[r[0]] = int(count.get(r[0], 0)) + 1
				turns += int(r[1])
			out.append(["%s×%s" % [size, size], _kit(kits[0]), _kit(kits[1]), count.get("a", 0), count.get("b", 0),
					count.get("", 0), "%.1f" % (float(turns) / int(opts["runs"]))])
	return out


static func _kit(kit: String) -> String:
	return "%s, %s" % [KIT_WORDS[kit.get_slice("/", 0)], "тяжёлое" if kit.get_slice("/", 1) == "heavy" else "нож"]


## Два строя друг против друга, все друг друга видели. Прогоны меняют расстояние, сдвиг строя и кто начинает.
## Возвращает [кто взял: a, b или пусто, ходов].
static func _duel(size: int, kit_a: String, kit_b: String, run: int, limit: int) -> Array:
	_set_up(DUEL_FIGHT)
	var grid: Dictionary = {"subdivision": CombatGrid.GRID}
	var middle: Vector2i = _open_ground(CombatGrid.from_world(WorldState.noah_cell(), grid), grid)
	var units: Dictionary = {}
	for i: int in size:
		units["a%d" % i] = _fighter("ours", middle + Vector2i(-2 - run % 3, i), 0, kit_a)
		units["b%d" % i] = _fighter("enemy", middle + Vector2i(2, i + run / 3 % 2), 4, kit_b)
	var fight: Dictionary = Combat.normalize({"id": DUEL_ID, "subdivision": CombatGrid.GRID, "units": units, "phase": "world",
			"noah": false, "zone": Combat.combats[DUEL_FIGHT]["zone"], "attacker": "ours" if run / 6 % 2 == 0 else "enemy"})
	WorldState.combat = fight
	for a: String in Combat.unit_ids(fight):
		for b: String in Combat.unit_ids(fight):
			if Combat.opponents(fight, a, b):
				(fight["units"][a]["seen"] as Dictionary)[b] = [Combat.pos(fight, b).x, Combat.pos(fight, b).y]
	var turns: int = 0
	while turns < limit and _standing(fight, "ours") > 0 and _standing(fight, "enemy") > 0:
		if turns > 0:
			CombatFatigue.tire(fight)
			fight["turn"] = int(fight["turn"]) + 1
		turns += 1
		Combat.begin_turn(fight)
		Combat.run_queue(fight, WorldState.step)
	var up: Array[int] = [_standing(fight, "ours"), _standing(fight, "enemy")]
	WorldState.combat = {}
	return ["" if up[0] > 0 and up[1] > 0 else ("a" if up[0] > 0 else "b"), turns]


## Ближайшая к from ровная площадка, где встанут оба строя: 9 на 6 клеток без единой преграды.
static func _open_ground(from: Vector2i, grid: Dictionary) -> Vector2i:
	for r: int in 30:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and _is_open(from + Vector2i(x, y), grid):
					return from + Vector2i(x, y)
	push_error("fight_sim: нет ровного места для боя без Ноя")
	return from


static func _is_open(middle: Vector2i, grid: Dictionary) -> bool:
	for y: int in range(-1, 5):
		for x: int in range(-5, 4):
			if not CombatGrid.walkable(middle + Vector2i(x, y), grid):
				return false
	return true


static func _fighter(side: String, cell: Vector2i, dir: int, kit: String) -> Dictionary:
	return {"name": kit, "side": side, "kind": "human", "x": cell.x, "y": cell.y, "dir": dir, "armor": kit.get_slice("/", 0),
			"weapon": kit.get_slice("/", 1), "wounds_max": 3, "power": 2}


## Сколько бойцов стороны ещё дерётся: на ногах и не бежит.
static func _standing(fight: Dictionary, side: String) -> int:
	var n: int = 0
	for uid: String in Combat.unit_ids(fight):
		if Combat.active(fight, uid) and Combat.unit_side(fight, uid) == side and not CombatAI.breaks(fight, uid):
			n += 1
	return n
