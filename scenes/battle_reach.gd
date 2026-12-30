class_name BattleReach
extends RefCounted
## Кто достанет Ноя на клетке и как подойти к врагу для удара (#511). Только видимые враги и только
## досягаемость — шаги, длина оружия, выстрел. Планов и скрытых бойцов здесь нет: их Ной узнаёт
## памятью боя. У каждого врага — ответ Ноя (#646): хватит ли сил увернуться, если они пойдут по очереди.
## Мир не меняем.
const Forecast = preload("res://scenes/battle_forecast.gd")
## Чем Ной ответит на удар: увернётся; стрела — не увернуться; нечем — нет сил, открыт или некуда.
const DODGE: String = "dodge"
const SHOT: String = "shot"
const NONE: String = "none"
var _key: String = ""
## Боец → {клетка, куда он дойдёт за ход: шагов до неё}.
var _spots: Dictionary = {}
var _answers: Dictionary = {}


## Видимые враги, которые за свой ход дойдут и ударят (или выстрелят), если Ной останется на клетке —
## в порядке хода. spend — сколько сил уйдёт на путь туда, heading — куда он будет смотреть (-1 — как сейчас).
func threats(cell: Vector2i, key: String, spend: int = 0, heading: int = -1) -> Array[Dictionary]:
	var c: Dictionary = WorldState.combat
	if _key != key:
		_key = key
		_spots.clear()
		_answers.clear()
		var order: Array = _by_turn(c, _visible_enemies(c))
		for i: int in order.size():
			_spots[order[i]] = _walk(c, order[i], order.slice(0, i))
	if not _answers.has(cell):
		var out: Array[Dictionary] = []
		for uid: String in _by_turn(c, _spots.keys()):
			var stands: Dictionary = _stands(c, uid, _spots[uid], cell)
			if not stands.is_empty():
				out.append({"uid": uid, "from": Combat.pos(c, uid), "shot": _shoots(c, uid), "stands": stands})
		var foes: Array[String] = _visible_enemies(c, true)
		_answer(c, out, cell, CombatForce.left(c) - spend,
				CombatNoah.stance(c, cell, WorldState.noah_heading if heading < 0 else heading, foes), foes)
		_answers[cell] = out
	return _answers[cell]


## Кто ходит раньше, тот и спросит силы первым.
static func _by_turn(c: Dictionary, ids: Array) -> Array:
	var queue: Array = c["queue"]
	var now: int = int(c["qi"])
	ids.sort_custom(func(a: String, b: String) -> bool:
		return posmod(queue.find(a) - now, queue.size() + 1) < posmod(queue.find(b) - now, queue.size() + 1))
	return ids


## Чем плоха клетка cell, если уйти на неё от удара (#679): кто-то из видимых врагов до хода Ноя придёт в спину —
## «open», ударит, а замаха не увидеть, — «unseen»; пусто — от всех можно уйти. Коды — знаки UiSigns.
static func danger_after(cell: Vector2i) -> String:
	var out: String = ""
	var c: Dictionary = WorldState.combat
	if not CombatDodge.is_asking():
		return out
	var from: Vector2i = Combat.pos(c, CombatDodge.striker())
	var next: Array[String] = CombatNoah.before_noah(c, _visible_enemies(c))
	var heading: int = CombatNoah.after_dodge(c, cell, from, next, _visible_enemies(c, true))
	for i: int in next.size():
		var stands: Dictionary = _stands(c, next[i], _walk(c, next[i], next.slice(0, i)), cell)
		for at: Vector2i in ([] if stands.is_empty() else _likely(c, next[i], stands, cell, heading)):
			if CombatStrikes.side_of(cell, heading, at) == "back":
				return "open"
			if not _shoots(c, next[i]) and not _seen(c, next[i], at, cell, heading):
				out = "unseen"
	return out


## Ответы по очереди: силы тратятся, а увернувшись, Ной стоит уже на соседней клетке и смотрит иначе (#679):
## следующему обещаем ответ, если хоть откуда-то он есть. Правила — CombatDodge.
func _answer(c: Dictionary, list: Array[Dictionary], cell: Vector2i, force: int, heading: int, foes: Array[String]) -> void:
	var stuck: bool = str(CombatOpen.state(c, Combat.NOAH)) not in ["", "spent"]
	var smoky: bool = Combat.smoke_between(c, cell, cell)
	var places: Dictionary = {cell: heading}  # где Ной может стоять к этому удару и куда смотреть
	var moved: Dictionary = {}
	for i: int in list.size():
		var t: Dictionary = list[i]
		var uid: String = t["uid"]
		t["answer"] = SHOT if t["shot"] else NONE
		if t["shot"] or stuck:
			continue
		var kinds: Array = _kinds(c, uid)
		var known: bool = not smoky and kinds.all(CombatDodge.knows)
		var cost: int = CombatForce.N["dodge_known" if known else "dodge_new"]
		if force < cost:
			continue
		var next: Array[String] = []
		next.assign(list.slice(i + 1).map(func(o: Dictionary) -> String: return o["uid"]))
		var after: Dictionary = {}
		var maybe: bool = false  # обещать нельзя, но уйти, может, и придётся — и силы уйдут
		for at: Vector2i in places:
			var stands: Dictionary = t["stands"] if at == cell else _stands(c, uid, _spots[uid], at)
			if stands.is_empty():
				after[at] = places[at]  # сюда он не достанет
				continue
			var spots: Array = _likely(c, uid, stands, at, places[at])
			var good: Array = spots.filter(_dodges.bind(c, uid, at, int(places[at])))
			maybe = maybe or not good.is_empty()
			if good.size() == spots.size():  # откуда бы он ни ударил
				if next.is_empty():
					after[at] = places[at]  # следующих нет — где он встанет, уже неважно
					break
				var from: Vector2i = spots[0]
				moved[uid] = from
				for to: Vector2i in _rooms(c, uid, from, at):
					if not after.has(to):
						after[to] = CombatNoah.after_dodge(c, to, from, next, foes, moved)
		if maybe or not after.is_empty():
			force -= cost
		if after.is_empty():
			continue
		places = after
		t["answer"] = DODGE


## Какие удары может нанести боец: свои у сильного (какой именно — не говорим), иначе по оружию.
static func _kinds(c: Dictionary, uid: String) -> Array:
	var own: Array = c["units"][uid].get("blows", [])
	return own if not own.is_empty() else [CombatMemory.weapon_kind(c, uid)]


## Откуда враг скорее ударит: место он берёт ближайшее (CombatAI._best_spot), обходчик — ближайшее из тех, где
## Ной его не видит.
static func _likely(c: Dictionary, uid: String, stands: Dictionary, cell: Vector2i, heading: int) -> Array:
	var pool: Array = stands.keys()
	if str(c["units"][uid]["style"]) == "flanker":
		var unseen: Array = pool.filter(func(from: Vector2i) -> bool: return not CombatGrid.sees(c, cell, heading, from))
		if not unseen.is_empty():
			pool = unseen
	var least: int = pool.map(func(from: Vector2i) -> int: return int(stands[from])).min()
	return pool.filter(func(from: Vector2i) -> bool: return int(stands[from]) == least)


## Увернётся ли, если бьют с from: замах виден, не в спину и есть куда уйти.
static func _dodges(from: Vector2i, c: Dictionary, uid: String, cell: Vector2i, heading: int) -> bool:
	return CombatStrikes.side_of(cell, heading, from) != "back" \
			and _seen(c, uid, from, cell, heading) and not _rooms(c, uid, from, cell).is_empty()


## Увидит ли Ной замах с from, стоя на cell лицом по heading: рядом и не за спиной — видно всегда.
static func _seen(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i, heading: int) -> bool:
	if Combat.bush_conceals(c, Combat.NOAH, uid, cell, from):
		return false
	return Rules.dist(cell, from) <= 1 or CombatGrid.sees(c, cell, heading, from) and not Combat.smoke_between(c, cell, from)


## Куда уйти с cell, если бьют с from. Условия — как в CombatDodge.cells.
static func _rooms(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var taken: Array[Vector2i] = Forecast.visible_occupied(c)
	taken.erase(Combat.pos(c, uid))
	taken.append(from)
	var under: Array[Vector2i] = CombatBlows.widest(c, uid, from, cell)
	for d: Vector2i in WorldState.DIRS:
		var to: Vector2i = cell + d
		if taken.has(to) or under.has(to) or not CombatGrid.walkable(to, c) or Combat.oil_at(c, to) or Combat.embers_at(c, to) \
				or CombatDodge.leaves(c, cell, to):
			continue
		var corners: Array[Vector2i] = [cell + Vector2i(d.x, 0), cell + Vector2i(0, d.y)]
		if d.x == 0 or d.y == 0 or corners.all(func(k: Vector2i) -> bool: return CombatGrid.walkable(k, c) and not taken.has(k)):
			out.append(to)
	return out


## Видит ли Ной хоть одного врага: без них «никто не достанет» говорить нечестно.
func sees_enemies() -> bool:
	return not _spots.is_empty()


## hurt — вместе с теми, кто ранен и в этот ход не ударит.
static func _visible_enemies(c: Dictionary, hurt: bool = false) -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.noah_sees(uid) and Combat.opponents(c, uid, Combat.NOAH) \
				and not Combat.civilian(c, uid) and (hurt or int(c["units"][uid]["lost"]) == 0):
			out.append(uid)
	return out


static func _shoots(c: Dictionary, uid: String) -> bool:
	return str(c["units"][uid]["ai"]) == "ranged"


## Обход в ширину от бойца: тот же шаг, что в бою, — без срезания углов. Клетка Ноя свободна: он уйдёт.
## before — кто ходит раньше: не дотягивается с места — отойдёт и освободит дорогу (#678).
static func _walk(c: Dictionary, uid: String, before: Array) -> Dictionary:
	var taken: Dictionary = {}
	for cell: Vector2i in Forecast.visible_occupied(c):
		taken[cell] = true
	for o: String in before:
		if not Combat.down(c, o) and not Combat.in_reach(c, o, Combat.pos(c, o), Combat.NOAH):
			taken.erase(Combat.pos(c, o))
	var start: Vector2i = Combat.pos(c, uid)
	taken.erase(start)
	var out: Dictionary = {start: 0}
	if _shoots(c, uid):
		return out  # перебежавший стрелок в этот ход не стреляет
	var edge: Array[Vector2i] = [start]
	for step: int in CombatFatigue.moves(c, uid):
		var next: Array[Vector2i] = []
		for at: Vector2i in edge:
			for d: Vector2i in WorldState.DIRS:
				var cell: Vector2i = at + d
				if out.has(cell) or taken.has(cell) or not CombatGrid.walkable(cell, c):
					continue
				if d.x != 0 and d.y != 0 and (_shut(c, taken, at + Vector2i(d.x, 0)) or _shut(c, taken, at + Vector2i(0, d.y))):
					continue
				out[cell] = step + 1
				next.append(cell)
		edge = next
	return out


static func _shut(c: Dictionary, taken: Dictionary, cell: Vector2i) -> bool:
	return taken.has(cell) or not CombatGrid.walkable(cell, c)


## С каких клеток он достанет Ноя на cell. Копью вплотную не размахнуться (CombatStrikes.nearest_reach).
static func _stands(c: Dictionary, uid: String, spots: Dictionary, cell: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	var shot: bool = _shoots(c, uid)
	var far: int = CombatGrid.cells(int(c["units"][uid]["range"]), c) if shot else CombatStrikes.reach(c, uid)
	if shot and Perception.zone_flag(CombatGrid.world(cell, c), "cover") != "":
		far = mini(far, CombatGrid.cells(Combat.COVER_CLOSE, c))
	var near: int = 1 if shot else CombatStrikes.nearest_reach(c, uid)
	for from: Vector2i in spots:
		var d: int = Rules.dist(from, cell)
		if d < near or d > far:
			continue
		if d > 1 and (not CombatGrid.clear(c, from, cell) or shot and Combat.smoke_between(c, from, cell)):
			continue
		if shot and _own_in_the_way(c, uid, from, cell):
			continue
		out[from] = spots[from]
	return out


## Свой на пути стрелы (#707): с этого места стрелок в Ноя не попадёт. О тех, кого Ной не видит, молчим.
static func _own_in_the_way(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i) -> bool:
	var first: String = CombatStrikes.in_the_way(c, uid, Combat.NOAH, from, cell)
	return first != "" and not Combat.opponents(c, uid, first) and Combat.noah_sees(first)


## Лучшее место для удара ножом: сперва без известных ответных ударов, потом больше ран, потом короче.
## at — встать именно сюда. Пусто — не подойти или нож не возьмёт.
static func approach(uid: String, routes: Dictionary, at: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not c["units"].has(uid) or not Combat.action_ready(c) or Combat.holder() != "" \
			or int(WorldState.items["knives"]) <= 0 or not Combat.active(c, uid) or not Combat.noah_sees(uid) \
			or not CombatStrikes.enemy_of_noah(uid):
		return {}
	var target: Vector2i = Combat.pos(c, uid)
	var me: Vector2i = CombatGrid.noah(c)
	var best: Dictionary = {}
	var best_score: Array = []
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = target + d
		if at != Vector2i(-1, -1) and cell != at:
			continue
		if cell != me and not routes.has(cell):
			continue
		var wounds: int = CombatStrikes.noah_blow(c, uid, cell)
		if wounds <= 0:
			continue
		var path: Array[Vector2i] = []
		if cell != me:
			path = routes[cell]
		var move: Dictionary = {} if path.is_empty() else Forecast.movement(path)
		if not move.is_empty() and bool(move["oil"]):
			continue
		if not CombatStrikes.may_strike(c, uid, cell):
			continue
		var risks: Dictionary = move.get("risks", {})
		var score: Array = [-risks.size(), wounds, -path.size()]
		if best.is_empty() or score > best_score:
			best_score = score
			best = {"uid": uid, "cell": cell, "path": path, "wounds": wounds, "risks": risks,
					"side": CombatStrikes.side_of(target, CombatWatch.facing(c, uid, cell, path), cell),
					"killed": int(c["units"][uid]["wounds"]) + wounds >= int(c["units"][uid]["wounds_max"])}
	return best


static func approach_words(plan: Dictionary) -> String:
	var side: String = {"front": "спереди", "side": "сбоку", "back": "сзади"}[plan["side"]]
	var result: String = "смертельно" if plan["killed"] else ["", "рана", "две раны", "три раны"][clampi(int(plan["wounds"]), 0, 3)]
	return "Подойти, удар %s · %s" % [side, result]


## Почему Ной не дойдёт до клетки. Пусто — дойдёт. О скрытых бойцах не проговаривается.
static func refusal(cell: Vector2i, routes: Dictionary) -> String:
	var c: Dictionary = WorldState.combat
	if routes.has(cell) or cell == CombatGrid.noah(c):
		return ""
	if Combat.holder() != "":
		return "Ноя держат"
	if not CombatGrid.walkable(cell, c):
		return "Туда не пройти"
	var taken: Array[Vector2i] = Forecast.visible_occupied(c)
	if taken.has(cell):
		return "Занято"
	if Combat.noah_cells_left() <= 0:
		return "Шагов не осталось"
	var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, cell, true, taken)
	if path.is_empty():
		return "Туда не дойти"
	return "Далеко: %d, а шагов %d" % [path.size(), Combat.noah_cells_left()]
