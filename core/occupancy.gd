class_name Occupancy
extends RefCounted
## Одна клетка — один человек (решение автора 19.12, #400). Живой человек, который на месте (out == ""),
## и Ной занимают свою клетку; мёртвые, унесённые и ушедшие — нет. Никто не встаёт на занятую клетку:
## идущий ждёт перед ней; ждёт дольше REROUTE_MINUTES — обходит, если есть обход; занята сама цель —
## остаётся рядом и ждёт. Кто всё же оказался на чужой клетке (перенос: выгнали, вернулся из «ушёл»,
## старое сохранение) — встаёт на ближайшую свободную; Ной остаётся, сдвигается другой.
## В бою клетками ведает бой. Порядок — Ной, затем люди по коду: детерминизм.

const NOAH: String = "noah"
## Сколько минут ждать перед занятой клеткой, прежде чем искать обход.
const REROUTE_MINUTES: int = 1
## Как далеко (метры) искать свободное место при переносе.
const FREE_RADIUS: int = 8


## Кто стоит на клетке (кроме except): "noah", код человека или "".
static func holder(cell: Vector2i, except: String = "") -> String:
	if except != NOAH and WorldState.noah_cell() == cell:
		return NOAH
	for code: String in _codes():
		if code == except:
			continue
		var npc: Dictionary = WorldState.npcs[code]
		if str(npc["out"]) == "" and int(npc["x"]) == cell.x and int(npc["y"]) == cell.y:
			return code
	# Безымянные бойцы остаются на карте и в затишье. Именные уже учтены выше.
	var fight: Dictionary = _encounter()
	if not fight.is_empty():
		for uid: String in Combat.unit_ids(fight):
			if _extra_unit(fight, uid) and CombatGrid.world(Combat.pos(fight, uid), fight) == cell:
				return "unit:" + uid
	return ""


static func _encounter() -> Dictionary:
	return WorldState.quiet_combat if WorldState.combat.is_empty() else WorldState.combat


static func _extra_unit(fight: Dictionary, uid: String) -> bool:
	return str(fight.units[uid].get("npc", "")) == "" and Combat.active(fight, uid)


static func _codes() -> Array:
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	return codes


## Ближайшая к cell проходимая свободная клетка (сама cell, если свободна): по кольцам, в кольце —
## по порядку. Сначала — в тех же местах (зонах), что и cell (в ту же палатку, а не за стену), потом где
## угодно. Нет такой — cell.
## prefer — если подходит и не дальше найденной (тот, кто уже стоит рядом), остаётся на месте.
static func free_near(cell: Vector2i, except: String = "", taken: Array[Vector2i] = [], prefer: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	var rects: Array[Rect2i] = []
	var all: Dictionary = Rules.ctx()["zone_rects"]
	for z: Variant in all:
		if (all[z] as Rect2i).has_point(cell):
			rects.append(all[z])
	for same: bool in ([true, false] if not rects.is_empty() else [false]):
		for r: int in range(0, Grid.cells(FREE_RADIUS) + 1):
			for c: Vector2i in _ring(cell, r):
				if same and not rects.any(func(rc: Rect2i) -> bool: return rc.has_point(c)):
					continue
				if Grid.is_walkable(c) and not taken.has(c) and holder(c, except) == "":
					if prefer != c and Rules.dist(prefer, cell) == r and Grid.is_walkable(prefer) \
							and not taken.has(prefer) and holder(prefer, except) == "" \
							and (not same or rects.any(func(rc: Rect2i) -> bool: return rc.has_point(prefer))):
						return prefer
					return c
	return cell


static func _ring(center: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r == 0:
		out.append(center)
		return out
	for y: int in range(-r, r + 1):
		for x: int in range(-r, r + 1):
			if maxi(absi(x), absi(y)) == r:
				out.append(center + Vector2i(x, y))
	return out


## Путь в обход занятых клеток (без начальной клетки). Нет обхода — пусто.
static func detour(from: Vector2i, to: Vector2i, who: String) -> Array[Vector2i]:
	var marked: Array[Vector2i] = []
	for c: Vector2i in _occupied_cells(who):
		if c != to and Grid.astar.is_in_boundsv(c) and not Grid.astar.is_point_solid(c):
			Grid.astar.set_point_solid(c, true)
			marked.append(c)
	var found: Array[Vector2i] = Grid.astar.get_id_path(from, to)
	for c: Vector2i in marked:
		Grid.astar.set_point_solid(c, false)
	var out: Array[Vector2i] = []
	for i: int in range(1, found.size()):
		out.append(found[i])
	return out


static func _occupied_cells(except: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if except != NOAH:
		out.append(WorldState.noah_cell())
	for code: String in _codes():
		var npc: Dictionary = WorldState.npcs[code]
		if code != except and str(npc["out"]) == "":
			out.append(Vector2i(int(npc["x"]), int(npc["y"])))
	var fight: Dictionary = _encounter()
	if not fight.is_empty():
		for uid: String in Combat.unit_ids(fight):
			if _extra_unit(fight, uid):
				out.append(CombatGrid.world(Combat.pos(fight, uid), fight))
	return out


## Может ли кто шагнуть на next сейчас. Нет — что делать: "wait" (стоять), "stop" (цель занята —
## остаться рядом), "detour" (ждал долго — обойти). Отметку ожидания ведёт сам.
static func check(who: String, next: Vector2i, is_last: bool, s: int) -> String:
	var waits: Dictionary = OccupancyState.of().waits
	if holder(next, who) == "":
		waits.erase(who)
		return "go"
	if not waits.has(who):
		waits[who] = s
	if is_last:
		return "wait"
	if s - int(waits[who]) >= REROUTE_MINUTES * Clock.STEPS_PER_MINUTE:
		waits[who] = s
		return "detour"
	return "wait"


## Шаг Ноя по пути — с правилом клетки: true — можно делать обычный шаг Ноя;
## false — стоит или путь поправлен. Реестр систем зовёт перед шагом Ноя.
static func noah_may_step(s: int) -> bool:
	if not WorldState.combat.is_empty() or WorldState.path.is_empty() or s < WorldState.next_cell_step:
		return true
	var next: Vector2i = WorldState.path[0]
	var final: Vector2i = WorldState.path[WorldState.path.size() - 1]
	# Остался шаг, а конец пути занят — Ной идёт на ближайшую свободную клетку рядом (в ту же
	# палатку, к человеку сбоку); он уже там — останавливается. Решает у самой цели: пока шёл,
	# занятое могло освободиться.
	if WorldState.path.size() == 1 and holder(final, NOAH) != "":
		var here: Vector2i = WorldState.noah_cell()
		var alt: Vector2i = free_near(final, NOAH, [], here)
		var way: Array[Vector2i] = []
		if alt != here:
			way = detour(here, alt, NOAH)
		if way.is_empty():
			WorldState.path.clear()
			OccupancyState.of().waits.erase(NOAH)
			return false
		WorldState.path = way
		next = way[0]
		final = alt
	match check(NOAH, next, WorldState.path.size() == 1, s):
		"go":
			return true
		"detour":
			var way: Array[Vector2i] = detour(WorldState.noah_cell(), final, NOAH)
			if not way.is_empty():
				WorldState.path = way
				WorldState.move_started_step = s
				WorldState.next_cell_step = s + Grid.noah_steps_per_cell()
				return false
	_hold_noah(s)
	return false


## Ной стоит перед занятой клеткой: фигурка не едет (начало и конец перехода — следующий шаг).
static func _hold_noah(s: int) -> void:
	WorldState.move_started_step = s + 1
	WorldState.next_cell_step = s + 1


## Человек по распорядку перед первой клеткой пути: "go" — шагать; "hold" — стоять (путь, если надо,
## поправлен); "arrive" — пришёл: его место занято, а он уже рядом — встаёт здесь.
## Место занято — встаёт на ближайшее свободное рядом (двоих на одно место распорядок не ставит).
## Проход занят тем, кто стоит, и обхода нет, — стоящий человек сторонится (Ной не сторонится).
static func npc_step(code: String, npc: Dictionary, s: int, steps_per_cell: int) -> String:
	var path: Array = npc["path"]
	var here: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var next: Vector2i = _cell(path[0])
	var last: Vector2i = _cell(path[path.size() - 1])
	if path.size() == 1 and holder(last, code) != "":
		var alt: Vector2i = free_near(last, code, [], here)
		if alt == here:
			OccupancyState.of().waits.erase(code)
			npc["path"] = []
			return "arrive"
		if alt != last:
			var way: Array[Vector2i] = detour(here, alt, code)
			if not way.is_empty():
				_set_npc_path(npc, way, s, steps_per_cell)
				OccupancyState.of().waits.erase(code)
				return "hold"
	match check(code, next, false, s):
		"go":
			return "go"
		"detour":
			var way: Array[Vector2i] = detour(here, _cell(path[path.size() - 1]), code)
			if not way.is_empty():
				_set_npc_path(npc, way, s, steps_per_cell)
				return "hold"
			_step_aside(holder(next, code), path)
	npc["move_started_step"] = s + 1
	npc["next_cell_step"] = s + 1
	return "hold"


static func _cell(a: Variant) -> Vector2i:
	return Vector2i(int((a as Array)[0]), int((a as Array)[1]))


static func _set_npc_path(npc: Dictionary, way: Array[Vector2i], s: int, steps_per_cell: int) -> void:
	var p: Array = []
	for c: Vector2i in way:
		p.append([c.x, c.y])
	npc["path"] = p
	npc["move_started_step"] = s
	npc["next_cell_step"] = s + steps_per_cell


## Стоящий человек уступает проход: на ближайшую свободную клетку не на пути ждущего; распорядок
## потом вернёт его на место. Идущий не сторонится (он и так уйдёт), Ной — тоже.
static func _step_aside(who: String, way: Array) -> void:
	if who == NOAH or not WorldState.npcs.has(who):
		return
	var npc: Dictionary = WorldState.npcs[who]
	if not (npc["path"] as Array).is_empty():
		return
	var at: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var keep_off: Array[Vector2i] = []
	for c: Variant in way:
		keep_off.append(_cell(c))
	for r: int in range(1, Grid.cells(2) + 1):
		for c: Vector2i in _ring(at, r):
			if Grid.is_walkable(c) and not keep_off.has(c) and holder(c, who) == "":
				npc["x"] = c.x
				npc["y"] = c.y
				npc["entry"] = -3
				return


## Развести тех, кто оказался на одной клетке: Ной остаётся, люди по коду — первый остаётся,
## остальные встают на ближайшую свободную и выбирают путь заново. Шаг из реестра систем: разводит и
## перенос посреди жизни, и начало арки из данных, и старое сохранение — с первого шага.
static func separate(s: int = 0) -> void:
	if not WorldState.combat.is_empty():
		return
	var seen: Dictionary = {WorldState.noah_cell(): NOAH}
	var people: Array = _codes()
	var moving := int(not WorldState.path.is_empty())
	for code: String in people:
		var npc: Dictionary = WorldState.npcs[code]
		if str(npc["out"]) != "":
			continue
		var cell: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
		if not seen.has(cell):
			if not (npc.path as Array).is_empty():
				moving += 1
			seen[cell] = code
			continue
		var taken: Array[Vector2i] = []
		for c: Vector2i in seen:
			taken.append(c)
		var to: Vector2i = free_near(cell, code, taken)
		npc["x"] = to.x
		npc["y"] = to.y
		npc["path"] = []
		npc["entry"] = -3  # распорядок выбирается заново — путь от нового места
		seen[to] = code
	if moving > 1:
		_order_steps(s, people)


## Два пути могут встретиться между клетками, даже если цели свободны.
## Уже начатый переход имеет приоритет. При одновременном старте первым
## идёт Ной, затем жители по коду. Сдвигаем оба срока, сохраняя скорость шага.
static func _order_steps(s: int, people: Array) -> void:
	var goals: Dictionary[Vector2i, int] = {}
	var middles: Dictionary[Vector2i, int] = {}
	for starting: bool in [false, true]:
		if not WorldState.path.is_empty() and (WorldState.move_started_step == s) == starting:
			var delay := _delay(WorldState.noah_cell(), WorldState.path[0], WorldState.move_started_step,
					WorldState.next_cell_step, s, goals, middles)
			if delay > 0:
				WorldState.move_started_step += delay
				WorldState.next_cell_step += delay
		for code: String in people:
			var npc: Dictionary = WorldState.npcs[code]
			if npc.out != "" or npc.path.is_empty() or (int(npc.move_started_step) == s) != starting:
				continue
			var delay := _delay(WorldState.person_cell(code), _cell(npc.path[0]), int(npc.move_started_step),
					int(npc.next_cell_step), s, goals, middles)
			if delay > 0:
				npc.move_started_step += delay
				npc.next_cell_step += delay


static func _delay(from: Vector2i, to: Vector2i, start: int, end: int, s: int,
		goals: Dictionary[Vector2i, int], middles: Dictionary[Vector2i, int]) -> int:
	if start > s or end <= s or end <= start:
		return 0
	# Двойная середина диагонали остаётся целочисленной.
	var middle := from + to
	var diagonal := from.x != to.x and from.y != to.y
	var until := int(goals.get(to, s))
	if diagonal:
		until = maxi(until, int(middles.get(middle, s)))
	if until > s:
		return until - start
	goals[to] = end
	if diagonal:
		middles[middle] = end
	return 0
