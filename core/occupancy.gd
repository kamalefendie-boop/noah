class_name Occupancy
extends RefCounted
## Одна клетка — один человек (решение автора 19.12, #400). Живой человек, который на месте (out == ""),
## и Ной занимают свою клетку; мёртвые, унесённые и ушедшие — нет. Никто не встаёт на занятую клетку:
## идущий ждёт перед ней; ждёт дольше REROUTE_MINUTES — обходит, если есть обход; занята сама цель —
## остаётся рядом и ждёт. Встретились лоб в лоб — сразу обходит один: Ной, а из людей — первый по коду;
## иначе оба шагали бы в одну сторону без конца (#573). Кто всё же оказался на чужой клетке (перенос:
## выгнали, вернулся из «ушёл», старое сохранение) — встаёт на ближайшую свободную; Ной остаётся,
## сдвигается другой.
## Ной загородил единственный проход (решение автора 23.12, #495): человек просит отойти, а через
## несколько секунд отодвигает его (_ask_noah; слова и минуты — data/passage.json). Наоборот, проход
## загородил человек (решение автора 23.12, #573): кто просто стоит — отходит; занят делом — Ной идёт,
## докуда можно, и думает «не пройти» (_noah_blocked). Запертого выпустит и занятый.
## В бою клетками ведает бой. Порядок — Ной, затем люди по коду: детерминизм.

const NOAH: String = "noah"
## Сколько минут ждать перед занятой клеткой, прежде чем искать обход.
const REROUTE_MINUTES: int = 1
## Как далеко (метры) искать свободное место при переносе.
const FREE_RADIUS: int = 8
const FILE: String = "res://data/passage.json"
## Сколько метров прохода перебрать в поисках места, куда отодвинуть Ноя.
const SHOVE_RADIUS: int = 12
## Идущего дальше стольких метров обход стеной не считает: пока Ной дойдёт, тот уйдёт (#573).
const NEAR_WALKER: int = 3
## Двое ждут друг друга столько минут, и обхода нет ни у кого — меняются местами (#573).
const JAM_MINUTES: int = 5
## Дальше стольких клеток встречному дорогу не уступают — ищут обход.
const ASIDE_CELLS: int = 6
## Осталось меньше стольких клеток — Ноя заперли.
const POCKET: int = 40

static var _passage: Dictionary = {}


static func load_arc(errors: Array[String]) -> void:
	_passage = {}
	var raw: Variant = ArcData.load_json(FILE)
	if not raw is Dictionary or not (raw as Dictionary).get("lines") is Array or ((raw as Dictionary)["lines"] as Array).is_empty():
		errors.append("passage.json — нужен список lines")
		return
	for k: String in ["warn_minutes", "shove_minutes", "yield_minutes"]:
		if int((raw as Dictionary).get(k, 0)) < 1:
			errors.append("passage.json — %s: целое от единицы" % k)
			return
	if not (raw as Dictionary).get("yields") is Array or str((raw as Dictionary).get("blocked_thought", "")) == "":
		errors.append("passage.json — нужны yields (занятия, при которых человек отходит) и blocked_thought")
		return
	var catalog: Dictionary = ArcData.traits_catalog().get("traits", {})
	for l: Variant in raw["lines"]:
		for t: Variant in (l as Dictionary).get("traits", []):
			if not catalog.has(str(t)):
				errors.append("passage.json — нет черты «%s» в traits.json" % t)
		if str((l as Dictionary).get("warn", "")) == "" or str((l as Dictionary).get("shove", "")) == "":
			errors.append("passage.json — у строки нужны warn и shove")
	if not ((raw["lines"] as Array).back() as Dictionary).get("traits", []).is_empty():
		errors.append("passage.json — последняя строка — для всех, без черт")
	_passage = raw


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


## Путь в обход занятых клеток (без начальной клетки). Нет обхода — пусто. Стеной считаются все, кто
## стоит, и идущие неподалёку вместе с клеткой, куда они уже шагают. idle_too — не считать стеной и тех
## вдали, кто просто стоит: дойдёт до них — отойдут. partial — докуда можно, если цель закрыта.
static func detour(from: Vector2i, to: Vector2i, who: String, idle_too: bool = false, partial: bool = false) -> Array[Vector2i]:
	var marked: Array[Vector2i] = []
	for c: Vector2i in _occupied_cells(who, from, idle_too):
		if c != to and Grid.astar.is_in_boundsv(c) and not Grid.astar.is_point_solid(c):
			Grid.astar.set_point_solid(c, true)
			marked.append(c)
	var found: Array[Vector2i] = Grid.astar.get_id_path(from, to, partial)
	for c: Vector2i in marked:
		Grid.astar.set_point_solid(c, false)
	var out: Array[Vector2i] = []
	for i: int in range(1, found.size()):
		out.append(found[i])
	if out.size() == 1 and holder(to, who) != "":
		out.clear()  # до занятой цели — один шаг: это не обход
	return out


static func _occupied_cells(except: String, from: Vector2i, idle_too: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if except != NOAH:
		out.append(WorldState.noah_cell())
		if under_way(NOAH):
			out.append(WorldState.path[0])
	for code: String in _codes():
		var npc: Dictionary = WorldState.npcs[code]
		if code == except or str(npc["out"]) != "":
			continue
		var at: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
		var walks: bool = not (npc["path"] as Array).is_empty()
		if Grid.metres(from, at) > NEAR_WALKER and (walks or idle_too and _would_yield(code)):
			continue
		out.append(at)
		if walks and under_way(code):
			out.append(_cell(npc["path"][0]))
	var fight: Dictionary = _encounter()
	if not fight.is_empty():
		for uid: String in Combat.unit_ids(fight):
			if _extra_unit(fight, uid):
				out.append(CombatGrid.world(Combat.pos(fight, uid), fight))
	return out


## Переход на следующую клетку уже идёт: путь есть, шаг начат и клетка свободна. Кто стоит перед
## занятой клеткой, ещё не шагнул — новый путь у него от своей клетки (#573).
static func under_way(who: String) -> bool:
	if who == NOAH:
		return not WorldState.path.is_empty() \
				and stepping(WorldState.path[0], WorldState.move_started_step, WorldState.next_cell_step)
	var npc: Dictionary = WorldState.npcs[who]
	return not (npc["path"] as Array).is_empty() \
			and stepping(_cell(npc["path"][0]), int(npc["move_started_step"]), int(npc["next_cell_step"]))


static func stepping(next: Vector2i, started: int, ends: int) -> bool:
	return ends > started and holder(next) == ""


## На клетке — прохожий: место занято ненадолго, и вставать рядом незачем (#573: человек оставался за
## границей своего места на час). Ждут его не дольше JAM_MINUTES.
static func _passing(cell: Vector2i, who: String, s: int) -> bool:
	var other: String = holder(cell, who)
	var walks: bool = not WorldState.path.is_empty() if other == NOAH \
			else WorldState.npcs.has(other) and not (WorldState.npcs[other]["path"] as Array).is_empty()
	return walks and s - int(OccupancyState.of().waits.get(who, s)) < JAM_MINUTES * Clock.STEPS_PER_MINUTE


## Обход для того, кто ждёт перед занятой клеткой. Лоб в лоб в узком месте вместо крюка вокруг палатки —
## отойти с дороги встречного, пропустить и идти дальше своей.
static func _around(who: String, here: Vector2i, final: Vector2i, other: String) -> Array[Vector2i]:
	var way: Array[Vector2i] = detour(here, final, who)
	if not _gives_way(who, other):
		return way
	var keep_off: Array[Vector2i] = [WorldState.person_cell(other)]
	for c: Variant in WorldState.npcs[other]["path"]:
		keep_off.append(_cell(c))
	var aside: Array[Vector2i] = _way_aside(here, keep_off, who)
	if aside.is_empty() or aside.size() > ASIDE_CELLS:
		return way
	var on: Array[Vector2i] = Grid.astar.get_id_path(aside[aside.size() - 1], final)
	if on.is_empty() or not way.is_empty() and way.size() <= aside.size() + on.size() + ASIDE_CELLS:
		return way
	aside.append_array(on.slice(1))
	return aside


## Новая команда или новое дело: прежнее ожидание не в счёт.
static func forget(who: String) -> void:
	OccupancyState.of().waits.erase(who)


## Лоб в лоб: стоящий впереди идёт на мою клетку. Обходит сразу один из двоих — я?
static func _gives_way(who: String, other: String) -> bool:
	if other == NOAH or not WorldState.npcs.has(other):
		return false
	return _faces(other, WorldState.noah_cell() if who == NOAH else WorldState.person_cell(who)) \
			and (who == NOAH or who < other)


## Идёт и следующим шагом хочет на эту клетку.
static func _faces(who: String, cell: Vector2i) -> bool:
	var line: Array = WorldState.npcs[who]["path"]
	return not line.is_empty() and _cell(line[0]) == cell


## Может ли кто шагнуть на next сейчас: "go". Нет — что делать: "wait" (стоять) или "detour" (обойти:
## ждал долго или встречный, которому уступать). Отметку ожидания ведёт сам.
static func check(who: String, next: Vector2i, s: int) -> String:
	var waits: Dictionary = OccupancyState.of().waits
	if holder(next, who) == "":
		waits.erase(who)
		return "go"
	if not waits.has(who):
		waits[who] = s
	var other: String = holder(next, who)
	if (other == NOAH or WorldState.npcs.has(other)) and under_way(other):
		return "wait"  # уже уходит с этой клетки
	var waited: int = s - int(waits[who])
	if waited == 0:
		return "detour" if _gives_way(who, other) else "wait"
	return "detour" if waited % (REROUTE_MINUTES * Clock.STEPS_PER_MINUTE) == 0 else "wait"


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
	if WorldState.path.size() == 1 and holder(final, NOAH) != "" and not _passing(final, NOAH, s):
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
	match check(NOAH, next, s):
		"go":
			return true
		"detour":
			var way: Array[Vector2i] = _around(NOAH, WorldState.noah_cell(), final, holder(next, NOAH))
			if not way.is_empty():
				WorldState.path = way
				WorldState.move_started_step = s
				WorldState.next_cell_step = s + Grid.noah_steps_per_cell()
				forget(NOAH)
				return false
			if s > int(OccupancyState.of().waits.get(NOAH, s)):
				_noah_blocked(holder(next, NOAH), final, s)
				if WorldState.path.is_empty() or WorldState.next_cell_step > s:
					return false
	_hold_noah(s)
	return false


## Обхода нет, впереди человек. Идёт — уйдёт сам, Ной ждёт. Просто стоит — отходит. Занят — Ной доходит,
## докуда можно, и останавливается с мыслью; но если без этого прохода ему не выбраться, отходит и занятый.
static func _noah_blocked(who: String, final: Vector2i, s: int) -> void:
	var here: Vector2i = WorldState.noah_cell()
	var person: bool = WorldState.npcs.has(who)
	if person and _faces(who, here) and OccupancyState.of().waits.has(who):
		_squeeze_past(who, s)
		return
	if person and not (WorldState.npcs[who]["path"] as Array).is_empty() \
			and s - int(OccupancyState.of().waits.get(NOAH, s)) < JAM_MINUTES * Clock.STEPS_PER_MINUTE:
		return
	if person and _would_yield(who) and _walk_aside(who, WorldState.path, s):
		return
	var way: Array[Vector2i] = detour(here, final, NOAH, true)
	if way.is_empty() and person and _locked_in(here, WorldState.path[0]) and _walk_aside(who, WorldState.path, s):
		return
	if way.is_empty():
		way = detour(here, final, NOAH, true, true)
		if not way.is_empty() and Grid.metres(way[way.size() - 1], final) >= Grid.metres(here, final):
			way = []  # ближе не подойти — и топтаться незачем
		_say_blocked(s)
	WorldState.path = way
	WorldState.move_started_step = s
	WorldState.next_cell_step = s + Grid.noah_steps_per_cell()
	forget(NOAH)


## Лоб в лоб в проходе на одного, и отступить некуда обоим: протиснулись — поменялись клетками, и каждый
## идёт дальше своей дорогой.
static func _squeeze_past(who: String, s: int) -> void:
	var npc: Dictionary = WorldState.npcs[who]
	var here: Vector2i = WorldState.noah_cell()
	WorldState.noah_x = int(npc["x"])
	WorldState.noah_y = int(npc["y"])
	npc["x"] = here.x
	npc["y"] = here.y
	WorldState.path.remove_at(0)
	(npc["path"] as Array).pop_front()
	WorldState.move_started_step = s
	WorldState.next_cell_step = s + Grid.noah_steps_per_cell()
	npc["move_started_step"] = s
	npc["next_cell_step"] = s + Grid.steps_per_cell(str(npc["gait"]))
	if (npc["path"] as Array).is_empty():
		npc["entry"] = -3  # пришёл — распорядок возьмётся заново
	OccupancyState.of().asked.erase(who)
	forget(NOAH)
	forget(who)


## «Не пройти» — мыслью, но не чаще раза в JAM_MINUTES: слежка и автопоручение прокладывают путь заново.
## Дело «на автомате» на этом останавливается: дальше решает игрок.
static func _say_blocked(s: int) -> void:
	Errands.stop_auto("blocked")
	var asked: Dictionary = OccupancyState.of().asked
	if s - int(asked.get(NOAH, -100000)) < JAM_MINUTES * Clock.STEPS_PER_MINUTE:
		return
	asked[NOAH] = s
	if not RunState.building and not RunState.simulating:
		Head.noah_thought.emit("blocked", str(_passage.get("blocked_thought", "")))


## Отойдёт ли, чтобы пропустить: на ногах, никуда не идёт, не гонится и просто стоит (passage.json → yields).
static func _would_yield(who: String) -> bool:
	var npc: Dictionary = WorldState.npcs[who]
	return _can_step_aside(npc) and (_passage.get("yields", []) as Array).has(str(npc["activity"]))


static func _can_step_aside(npc: Dictionary) -> bool:
	return int((npc["states"] as Dictionary)["awake"]) == 1 and (npc["path"] as Array).is_empty() \
			and int(npc["chase"]) == 0 and int(npc["knocked_until"]) <= WorldState.step


## Отойти ногами на ближайшую свободную клетку не на этом пути и постоять там yield_minutes; потом
## распорядок вернёт на место. Некуда — false.
static func _walk_aside(who: String, line: Array[Vector2i], s: int) -> bool:
	var npc: Dictionary = WorldState.npcs[who]
	if not _can_step_aside(npc):
		return false
	var keep_off: Array[Vector2i] = [WorldState.noah_cell()]
	keep_off.append_array(line)
	var way: Array[Vector2i] = _way_aside(WorldState.person_cell(who), keep_off, who)
	if way.is_empty():
		return false
	var steps: int = Grid.steps_per_cell(str(npc["gait"]))
	var until: int = s + way.size() * steps + int(_passage.get("yield_minutes", 1)) * Clock.STEPS_PER_MINUTE
	var goal: Vector2i = way[way.size() - 1]
	if not (npc["goto"] as Array).is_empty():
		until = maxi(until, int(npc["goto"][2]))
	npc["goto"] = [goal.x, goal.y, until]
	npc["entry"] = -2
	npc["activity"] = "walk"
	_set_npc_path(npc, way, s, steps)
	return true


## Ноя заперли: без клетки door вокруг него меньше POCKET проходимых клеток.
static func _locked_in(here: Vector2i, door: Vector2i) -> bool:
	var seen: Dictionary[Vector2i, bool] = {here: true, door: true}
	var line: Array[Vector2i] = [here]
	while not line.is_empty():
		var at: Vector2i = line.pop_front()
		for d: Vector2i in WorldState.DIRS:
			var to: Vector2i = at + d
			if seen.has(to) or not Grid.is_walkable(to):
				continue
			if d.x != 0 and d.y != 0 and not (Grid.is_walkable(at + Vector2i(d.x, 0)) and Grid.is_walkable(at + Vector2i(0, d.y))):
				continue
			seen[to] = true
			line.append(to)
			if seen.size() > POCKET:
				return false
	return true


## Ной стоит перед занятой клеткой: фигурка не едет (начало и конец перехода — следующий шаг).
static func _hold_noah(s: int) -> void:
	WorldState.move_started_step = s + 1
	WorldState.next_cell_step = s + 1


## Человек по распорядку перед первой клеткой пути: "go" — шагать; "hold" — стоять (путь, если надо,
## поправлен); "arrive" — пришёл: его место занято, а он уже рядом — встаёт здесь.
## Место занято — встаёт на ближайшее свободное рядом (двоих на одно место распорядок не ставит).
## Проход занят тем, кто стоит, и обхода нет, — стоящий человек сторонится, а Ноя просят и отодвигают.
static func npc_step(code: String, npc: Dictionary, s: int, steps_per_cell: int) -> String:
	var path: Array = npc["path"]
	var here: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var next: Vector2i = _cell(path[0])
	var last: Vector2i = _cell(path[path.size() - 1])
	if path.size() == 1 and holder(last, code) != "" and not _passing(last, code, s):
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
	match check(code, next, s):
		"go":
			OccupancyState.of().asked.erase(code)
			return "go"
		"detour":
			var way: Array[Vector2i] = _around(code, here, _cell(path[path.size() - 1]), holder(next, code))
			if not way.is_empty():
				OccupancyState.of().asked.erase(code)
				_set_npc_path(npc, way, s, steps_per_cell)
				forget(code)
				return "hold"
			var other: String = holder(next, code)
			if other == NOAH:
				if WorldState.path.is_empty() or WorldState.path[0] != here:
					_ask_noah(code, npc, s)  # идёт навстречу — разойдутся сами (_noah_blocked)
			elif _jammed(code, other, s):
				_swap(code, other)
				return "hold"
			else:
				_step_aside(other, path, s)
	npc["move_started_step"] = s + 1
	npc["next_cell_step"] = s + 1
	return "hold"


## Оба ждут друг друга и разойтись негде: лоб в лоб — через минуту, в очереди — через JAM_MINUTES.
static func _jammed(code: String, other: String, s: int) -> bool:
	var waits: Dictionary = OccupancyState.of().waits
	if not WorldState.npcs.has(other) or not waits.has(other) or not waits.has(code) \
			or (WorldState.npcs[other]["path"] as Array).is_empty():
		return false
	var minutes: int = REROUTE_MINUTES if _faces(other, WorldState.person_cell(code)) else JAM_MINUTES
	return mini(s - int(waits[code]), s - int(waits[other])) >= minutes * Clock.STEPS_PER_MINUTE


## Протиснулись: поменялись клетками, путь каждый выберет заново.
static func _swap(a: String, b: String) -> void:
	var at: Vector2i = WorldState.person_cell(a)
	var to: Vector2i = WorldState.person_cell(b)
	for pair: Array in [[a, to], [b, at]]:
		var npc: Dictionary = WorldState.npcs[pair[0]]
		npc["x"] = (pair[1] as Vector2i).x
		npc["y"] = (pair[1] as Vector2i).y
		npc["path"] = []
		npc["entry"] = -3
		forget(pair[0])


static func _cell(a: Variant) -> Vector2i:
	return Vector2i(int((a as Array)[0]), int((a as Array)[1]))


static func _set_npc_path(npc: Dictionary, way: Array[Vector2i], s: int, steps_per_cell: int) -> void:
	var p: Array = []
	for c: Vector2i in way:
		p.append([c.x, c.y])
	npc["path"] = p
	npc["move_started_step"] = s
	npc["next_cell_step"] = s + steps_per_cell


## Ной стоит в единственном проходе (#495): сначала просьба, через shove_minutes — отодвинут. Застывшего
## после возврата не трогают. Просьба, о которой давно не вспоминали (человек уходил другой дорогой), не
## считается — просит заново.
static func _ask_noah(code: String, npc: Dictionary, s: int) -> void:
	if _passage.is_empty() or s < WorldState.noah_frozen_until or not WorldState.combat.is_empty():
		return
	var asked: Dictionary = OccupancyState.of().asked
	var patience: int = int(_passage["shove_minutes"]) * Clock.STEPS_PER_MINUTE
	if not asked.has(code) or s - int(asked[code]) > patience * 2:
		asked[code] = s
		npc["dir"] = Rules.dir_towards(WorldState.person_cell(code), WorldState.noah_cell())
		_say(code, "warn")
		return
	if s - int(asked[code]) < patience:
		return
	asked.erase(code)
	_say(code, "shove")
	_shove_noah(code, npc, s)


static func _say(code: String, key: String) -> void:
	var own: Array[String] = Faces.traits_of(Faces.subject_of(code))
	for l: Variant in _passage["lines"]:
		if ((l as Dictionary).get("traits", []) as Array).all(func(t: Variant) -> bool: return own.has(str(t))):
			Perception.overhear([{"id": "passage_%s_%s" % [key, code], "who": code, "text": str(l[key]), "fact": ""}])
			return


## Отодвинуть: Ной отходит на ближайшую клетку не на пути человека — ногами, в обход никого. Спящего
## оттаскивают, не будя. Отойти некуда (тупик) — меняются местами. Дело и укрытие прерваны.
static func _shove_noah(code: String, npc: Dictionary, s: int) -> void:
	var from: Vector2i = WorldState.noah_cell()
	var keep_off: Array[Vector2i] = [WorldState.person_cell(code)]
	for c: Variant in npc["path"]:
		keep_off.append(_cell(c))
	Actions.interrupt()
	WorldState.hidden = false
	WorldState.follow = ""
	var way: Array[Vector2i] = _way_aside(from, keep_off, NOAH)
	if way.is_empty():
		var to: Vector2i = WorldState.person_cell(code)
		WorldState.path.clear()
		WorldState.noah_x = to.x
		WorldState.noah_y = to.y
		npc["x"] = from.x
		npc["y"] = from.y
		(npc["path"] as Array).pop_front()
		if (npc["path"] as Array).is_empty():
			npc["entry"] = -3  # пришёл — распорядок возьмётся заново
	elif Body.asleep():
		WorldState.path.clear()
		WorldState.noah_x = way.back().x
		WorldState.noah_y = way.back().y
	else:
		WorldState.gait = "run"
		WorldState.path = way
		WorldState.move_started_step = s
		WorldState.next_cell_step = s + Grid.noah_steps_per_cell()


## Короткий путь who от from до ближайшей свободной клетки не из keep_off — по проходимым и незанятым
## (не сквозь стену). Дороги нет — пусто.
static func _way_aside(from: Vector2i, keep_off: Array[Vector2i], who: String) -> Array[Vector2i]:
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var line: Array[Vector2i] = [from]
	while not line.is_empty():
		var at: Vector2i = line.pop_front()
		if at != from and not keep_off.has(at):
			var out: Array[Vector2i] = []
			while at != from:
				out.push_front(at)
				at = came[at]
			return out
		for d: Vector2i in WorldState.DIRS:
			var to: Vector2i = at + d
			if came.has(to) or not Grid.is_walkable(to) or holder(to, who) != "" or Grid.metres(from, to) > SHOVE_RADIUS:
				continue
			# Угол занятой клетки не срезают — как в сетке.
			if d.x != 0 and d.y != 0 and not (Grid.is_walkable(at + Vector2i(d.x, 0)) and Grid.is_walkable(at + Vector2i(0, d.y))):
				continue
			came[to] = at
			line.append(to)
	return []


## Стоящий человек уступает проход: на ближайшую свободную клетку не на пути ждущего; распорядок
## потом вернёт его на место. Идущий не сторонится (он и так уйдёт); о Ное — _ask_noah. Кто на ногах —
## отходит шагом (#573), спящего сдвигают.
static func _step_aside(who: String, way: Array, s: int) -> void:
	if who == NOAH or not WorldState.npcs.has(who):
		return
	var npc: Dictionary = WorldState.npcs[who]
	if not (npc["path"] as Array).is_empty():
		return
	var at: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var keep_off: Array[Vector2i] = []
	for c: Variant in way:
		keep_off.append(_cell(c))
	if _walk_aside(who, keep_off, s):
		return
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
