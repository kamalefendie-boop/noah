class_name BattleReach
extends RefCounted
## Кто достанет Ноя на клетке и как подойти к врагу для удара (#511). Только видимые враги и только
## досягаемость — шаги, длина оружия, выстрел. Планов и скрытых бойцов здесь нет: их Ной узнаёт
## памятью боя. Мир не меняем.
const Forecast = preload("res://scenes/battle_forecast.gd")
var _key: String = ""
## Боец → клетки, куда он дойдёт за ход.
var _spots: Dictionary = {}
var _answers: Dictionary = {}


## Видимые враги, которые за свой ход дойдут и ударят (или выстрелят), если Ной останется на клетке.
func threats(cell: Vector2i, key: String) -> Array[Dictionary]:
	var c: Dictionary = WorldState.combat
	if _key != key:
		_key = key
		_spots.clear()
		_answers.clear()
		for uid: String in _visible_enemies(c):
			_spots[uid] = _walk(c, uid)
	if not _answers.has(cell):
		var out: Array[Dictionary] = []
		for uid: String in _spots:
			if _hits(c, uid, _spots[uid], cell):
				out.append({"uid": uid, "from": Combat.pos(c, uid), "shot": _shoots(c, uid)})
		_answers[cell] = out
	return _answers[cell]


## Видит ли Ной хоть одного врага: без них «никто не достанет» говорить нечестно.
func sees_enemies() -> bool:
	return not _spots.is_empty()


static func _visible_enemies(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.noah_sees(uid) and Combat.opponents(c, uid, Combat.NOAH) \
				and not Combat.civilian(c, uid) and int(c["units"][uid]["lost"]) == 0:
			out.append(uid)
	return out


static func _shoots(c: Dictionary, uid: String) -> bool:
	return str(c["units"][uid]["ai"]) == "ranged"


## Обход в ширину от бойца: тот же шаг, что в бою, — без срезания углов. Клетка Ноя свободна: он уйдёт.
static func _walk(c: Dictionary, uid: String) -> Array[Vector2i]:
	var taken: Dictionary = {}
	for cell: Vector2i in Forecast.visible_occupied(c):
		taken[cell] = true
	var start: Vector2i = Combat.pos(c, uid)
	taken.erase(start)
	var out: Array[Vector2i] = [start]
	var seen: Dictionary = {start: true}
	var edge: Array[Vector2i] = [start]
	for step: int in CombatFatigue.moves(c, uid):
		var next: Array[Vector2i] = []
		for at: Vector2i in edge:
			for d: Vector2i in WorldState.DIRS:
				var cell: Vector2i = at + d
				if seen.has(cell) or taken.has(cell) or not CombatGrid.walkable(cell, c):
					continue
				if d.x != 0 and d.y != 0 and (_shut(c, taken, at + Vector2i(d.x, 0)) or _shut(c, taken, at + Vector2i(0, d.y))):
					continue
				seen[cell] = true
				next.append(cell)
		out.append_array(next)
		edge = next
	return out


static func _shut(c: Dictionary, taken: Dictionary, cell: Vector2i) -> bool:
	return taken.has(cell) or not CombatGrid.walkable(cell, c)


static func _hits(c: Dictionary, uid: String, spots: Array[Vector2i], cell: Vector2i) -> bool:
	var shot: bool = _shoots(c, uid)
	var far: int = CombatGrid.cells(int(c["units"][uid]["range"]), c) if shot else CombatStrikes.reach(c, uid)
	if shot and Perception.zone_flag(CombatGrid.world(cell, c), "cover") != "":
		far = mini(far, CombatGrid.cells(Combat.COVER_CLOSE, c))
	for from: Vector2i in spots:
		var d: int = Rules.dist(from, cell)
		if d < 1 or d > far:
			continue
		if d > 1 and (not CombatGrid.clear(c, from, cell) or shot and Combat.smoke_between(c, from, cell)):
			continue
		return true
	return false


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
		if bool(c["acted"]) and not path.is_empty():
			continue  # второе действие — за все шаги: ударить можно только с места (#575)
		var risks: Dictionary = move.get("risks", {})
		var score: Array = [-risks.size(), wounds, -path.size()]
		if best.is_empty() or score > best_score:
			best_score = score
			best = {"uid": uid, "cell": cell, "path": path, "wounds": wounds, "risks": risks,
					"side": CombatStrikes.side_of(target, Combat.unit_dir(c, uid), cell),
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
