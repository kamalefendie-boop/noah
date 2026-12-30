extends RefCounted
## Прогноз хода. Не запускаем команды даже на копии боя: некоторые из них пишут в Head.
## Скрытый боец не оставляет «дыру» в сетке. Как и при внезапном ударе, путь может прерваться.


## Клетки, занятые теми, кого Ной видит.
static func visible_occupied(c: Dictionary) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.noah_sees(uid):
			occupied.append(Combat.pos(c, uid))
	for code: String in WorldState.npcs:
		if WorldState.npcs[code].out == "" and not c.units.has(code) and Perception.can_see("noah", code):
			occupied.append_array(CombatGrid.spots(WorldState.person_cell(code), c))
	return occupied


static func routes() -> Dictionary:
	var paths: Dictionary = {}
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not CombatHolds.holder_in(c).is_empty():
		return paths
	var occupied: Array[Vector2i] = visible_occupied(c)
	var me: Vector2i = CombatGrid.noah()
	var radius: int = Combat.noah_cells_left()
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			var cell: Vector2i = me + Vector2i(x, y)
			if cell == me or not CombatGrid.walkable(cell):
				continue
			var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, cell, true, occupied)
			if not path.is_empty() and CombatNoah.path_cost(c,path) <= int(c.moves):
				paths[cell] = path
	return paths


## Путь рывком (#585, #640): клетка дальше, чем хватает шагов, но остаток можно добрать силами.
## Пусто — рывок не нужен или не поможет.
static func dash_path(cell: Vector2i) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or CombatForce.dashes(c) == 0 or not CombatGrid.walkable(cell):
		return none
	var most: int = (int(c["moves"]) + CombatForce.dashes(c) * CombatForce.dash_steps(c)) / CombatNoah.noah_step_cost()
	if Rules.dist(CombatGrid.noah(c), cell) > most:
		return none
	var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, cell, true, visible_occupied(c))
	var cost := CombatNoah.path_cost(c,path)
	return path if cost > int(c.moves) and cost <= most*CombatNoah.noah_step_cost() else none


## Предмет на поле под клеткой cell, с которым Ной может что-то сделать (#609). Пусто — нет.
static func field_at(cell: Vector2i) -> Dictionary:
	if Combat.is_noah_turn():
		for fa: Dictionary in Combat.field_actions():
			if CombatGrid.world(cell) == fa["cell"]:
				return fa
	return {}


## Откуда до него дотянуться: своя клетка или ближайшая по шагам. (-1, -1) — в этот ход никак.
static func field_stand(fa: Dictionary, ways: Dictionary) -> Vector2i:
	var pours: bool = fa.get("object") == Combat.ARENA_CASK and fa.get("action") == "tip" and fa.get("area") == "oil"
	if bool(fa["near"]) and (not pours or not Combat.field_cells(Combat.ARENA_CASK,"tip",CombatGrid.noah()).is_empty()):
		return CombatGrid.noah()
	var best: Vector2i = Vector2i(-1, -1)
	var least: int = 1 << 20
	for cell: Vector2i in ways:
		var path: Array = ways[cell]
		if path.size() < least and Grid.metres(CombatGrid.world(cell), fa["cell"]) <= 1 \
				and not path.any(func(at: Vector2i) -> bool: return Combat.embers_at(WorldState.combat, at)):
			if pours and Combat.field_cells(Combat.ARENA_CASK,"tip",cell).is_empty():
				continue
			least = path.size()
			best = cell
	return best


static func _known_reactors(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or not Combat.noah_sees(uid) or not Combat.opponents(c, uid, Combat.NOAH):
			continue
		if int(Head.reactions_seen.get(CombatMemory.weapon_kind(c, uid), 0)) > 0 and CombatStrikes.can_react(c, uid):
			out.append(uid)
	return out


## Как в Combat.turn: только если противник ушёл из переднего сектора.
static func turn_risks(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c: Dictionary = WorldState.combat
	var me: Vector2i = CombatGrid.noah()
	if not Combat.is_noah_turn() or cell == me or cell == Vector2i(-1, -1):
		return out
	var dir: int = Rules.dir_towards(me, cell)
	for uid: String in _known_reactors(c):
		var from: Vector2i = Combat.pos(c, uid)
		if CombatStrikes.threatens(c, uid, Combat.NOAH) and not CombatStrikes.busy(c, uid, Combat.NOAH) \
				and CombatStrikes.side_of(me, WorldState.noah_heading, from) == "front" \
				and CombatStrikes.side_of(me, dir, from) != "front":
			out.append(from)
	return out


## Действует только против выстрела из нынешнего положения стрелка. Он может перебежать.
## Прячет укрытие или тот, кто стоит на пути стрелы (#707).
static func protected_from(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cover: bool = Perception.zone_flag(CombatGrid.world(cell), "cover") != ""
	var c: Dictionary = WorldState.combat
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or not Combat.noah_sees(uid) or not Combat.opponents(c, uid, Combat.NOAH):
			continue
		var u: Dictionary = c["units"][uid]
		var from: Vector2i = Combat.pos(c, uid)
		var d: int = Rules.dist(from, cell)
		if str(u["ai"]) == "ranged" and d <= CombatGrid.cells(int(u["range"]), c) \
				and (cover and d > CombatGrid.cells(Combat.COVER_CLOSE, c) or shot_taker(uid, cell) != "") \
				and CombatGrid.clear(c, from, cell) and not Combat.smoke_between(c, from, cell):
			out.append(from)
	return out


## Кто из тех, кого Ной видит, примет на себя стрелу uid, если Ной встанет на cell. Пусто — никто.
static func shot_taker(uid: String, cell: Vector2i) -> String:
	var c: Dictionary = WorldState.combat
	var first: String = CombatStrikes.in_the_way(c, uid, Combat.NOAH, Combat.pos(c, uid), cell)
	return first if first != "" and Combat.noah_sees(first) else ""


## И подсказка, и щелчок учитывают цену опоры. Один шаг по маслу может стоить двух.
static func dashes_for_path(c: Dictionary, path: Array[Vector2i]) -> int:
	if path.is_empty():
		return 0
	var cost: int = CombatNoah.path_cost(c, path)
	return maxi(0, CombatForce.dashes_for(c, cost / CombatNoah.noah_step_cost()))


static func movement(path: Array[Vector2i]) -> Dictionary:
	if path.is_empty() or not Combat.is_noah_turn():
		return {}
	var c: Dictionary = WorldState.combat
	var dashes: int = dashes_for_path(c, path)
	var cost := 0
	var reactors: Array[String] = _known_reactors(c)
	var looks: Dictionary = {}  # куда каждый смотрит после шагов Ноя
	for uid: String in reactors:
		looks[uid] = CombatWatch.walk(c, uid, path)
	var risks: Dictionary = {}
	var before: Vector2i = CombatGrid.noah()
	var steps: Array[Vector2i] = []
	var heading: int = WorldState.noah_heading
	var oil: bool = false
	var embers: bool = false
	for cell: Vector2i in path:
		# Удар при уходе — на старой клетке, при входе в зону — на новой.
		for uid: String in reactors.duplicate():
			var from: Vector2i = Combat.pos(c, uid)
			var done: int = steps.size()
			if CombatStrikes.threatens(c, uid, Combat.NOAH, before, looks[uid][done - 1] if done > 0 else -1) and not CombatStrikes.busy(c, uid, Combat.NOAH):
				risks[from] = before
			elif CombatStrikes._has_zone(c, uid) and Rules.dist(from, before) > CombatStrikes.reach(c, uid) \
					and CombatStrikes.threatens(c, uid, Combat.NOAH, cell, looks[uid][done]):
				risks[from] = cell
			else:
				continue
			reactors.erase(uid)
		var price := Combat.footing(c,before,cell,heading,path.size()>1 and not WorldState.sneak)
		cost += maxi(price,CombatNoah.noah_step_cost())
		heading = Rules.dir_towards(before, cell)
		steps.append(cell)
		before = cell
		embers = embers or Combat.embers_at(c, cell)
		if price < 0 or (price == 1 and Combat.oil_at(c, cell)):
			oil = true
			break
	return {"steps": steps, "heading": heading, "risks": risks, "oil": oil, "embers": embers,
			"cost": cost,
			"left": 0 if oil else (int(c["moves"]) + dashes * CombatForce.dash_steps(c) - cost) / CombatNoah.noah_step_cost(),
			"dashes": dashes, "force": dashes * CombatForce.N["dash"],
			"cover": Perception.zone_flag(CombatGrid.world(before), "cover") != "", "hide": Combat.hide_spot(before),
			"blocked": protected_from(before)}


## Чем кончится бросок ножа: обычный — раны по таблице, и живой в свой ход не бьёт; точный — враг открыт.
static func knife(uid: String, mode: String) -> Dictionary:
	var c: Dictionary = WorldState.combat
	if not Combat.can_throw(uid, Combat.KNIFE_ITEM, mode):
		return {}
	var wounds: int = 0 if mode == "precise" else CombatStrikes.throw_wounds(c, uid)
	var killed: bool = wounds >= Combat.wounds_left(c, uid)
	return {"wounds": wounds, "killed": killed, "lost": mode != "precise" and not killed, "open": mode == "precise"}


static func throw_hint(uid: String, plan: Dictionary) -> String:
	var info: Dictionary = knife(uid, str(plan["part"]))
	if info.is_empty():
		return ""
	if info["open"]:
		return "Попал — открыт · мимо — нож зря"
	return "Итог · " + ("смертельно" if info["killed"] else ("рана, " if int(info["wounds"]) > 0 else "") + "в свой ход не бьёт")
