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
			if not path.is_empty() and path.size() <= radius:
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
	return path if path.size() > Combat.noah_cells_left() and path.size() <= most else none


## Предмет на поле под клеткой cell, с которым Ной может что-то сделать (#609). Пусто — нет.
static func field_at(cell: Vector2i) -> Dictionary:
	if Combat.is_noah_turn():
		for fa: Dictionary in Combat.field_actions():
			if CombatGrid.world(cell) == fa["cell"]:
				return fa
	return {}


## Откуда до него дотянуться: своя клетка или ближайшая по шагам. (-1, -1) — в этот ход никак.
static func field_stand(fa: Dictionary, ways: Dictionary) -> Vector2i:
	if bool(fa["near"]):
		return CombatGrid.noah()
	var best: Vector2i = Vector2i(-1, -1)
	var least: int = 1 << 20
	for cell: Vector2i in ways:
		var path: Array = ways[cell]
		if path.size() < least and Grid.metres(CombatGrid.world(cell), fa["cell"]) <= 1 \
				and not path.any(func(at: Vector2i) -> bool: return Combat.embers_at(WorldState.combat, at)):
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
static func protected_from(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if Perception.zone_flag(CombatGrid.world(cell), "cover") == "":
		return out
	var c: Dictionary = WorldState.combat
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or not Combat.noah_sees(uid) or not Combat.opponents(c, uid, Combat.NOAH):
			continue
		var u: Dictionary = c["units"][uid]
		var from: Vector2i = Combat.pos(c, uid)
		var d: int = Rules.dist(from, cell)
		if str(u["ai"]) == "ranged" and d > CombatGrid.cells(Combat.COVER_CLOSE, c) and d <= CombatGrid.cells(int(u["range"]), c) \
				and CombatGrid.clear(c, from, cell) and not Combat.smoke_between(c, from, cell):
			out.append(from)
	return out


static func movement(path: Array[Vector2i]) -> Dictionary:
	if path.is_empty() or not Combat.is_noah_turn():
		return {}
	var c: Dictionary = WorldState.combat
	var dashes: int = maxi(0, CombatForce.dashes_for(c, path.size()))
	var reactors: Array[String] = _known_reactors(c)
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
			if CombatStrikes.threatens(c, uid, Combat.NOAH, before) and not CombatStrikes.busy(c, uid, Combat.NOAH):
				risks[from] = before
			elif CombatStrikes._has_zone(c, uid) and Rules.dist(from, before) > CombatStrikes.reach(c, uid) \
					and CombatStrikes.threatens(c, uid, Combat.NOAH, cell):
				risks[from] = cell
			else:
				continue
			reactors.erase(uid)
		heading = Rules.dir_towards(before, cell)
		steps.append(cell)
		before = cell
		embers = embers or Combat.embers_at(c, cell)
		if Combat.oil_at(c, cell):
			oil = true
			break
	return {"steps": steps, "heading": heading, "risks": risks, "oil": oil, "embers": embers,
			"cost": steps.size() * CombatNoah.noah_step_cost(),
			"left": 0 if oil else (int(c["moves"]) + dashes * CombatForce.dash_steps(c)) / CombatNoah.noah_step_cost() - steps.size(),
			"dash": false,  # старые слова рывка в action_preview.gd: файл занят (#649), новые — после него
			"dashes": dashes, "force": dashes * CombatForce.N["dash"],
			"cover": Perception.zone_flag(CombatGrid.world(before), "cover") != "", "hide": Combat.hide_spot(before),
			"blocked": protected_from(before)}


static func knife(uid: String, mode: String) -> Dictionary:
	var c: Dictionary = WorldState.combat
	if not Combat.can_throw(uid):
		return {}
	var u: Dictionary = c["units"][uid]
	var pin: bool = mode in ["arm", "leg"]
	var wounds: int = 0 if pin else CombatStrikes.throw_wounds(c, uid)
	var killed: bool = int(u["wounds"]) + wounds >= int(u["wounds_max"])
	var light: bool = CombatStrikes._armor_vs(c, uid, Combat.NOAH) == "light" and int(u["lost"]) == 0
	var can_pin: bool = str(u["armor"]) != "plate"
	return {"wounds": wounds, "killed": killed, "pin": can_pin, "bonus": light and not killed,
			"lost": (pin and can_pin) or (mode == "precise" and light and not killed)}


static func throw_hint(uid: String, plan: Dictionary) -> String:
	var mode: String = plan["part"]
	var info: Dictionary = knife(uid, mode)
	if info.is_empty():
		return ""
	var exact: bool = mode == "precise"
	var result: String = "смертельно" if info["killed"] else ("две раны" if info["wounds"] == 2 else "рана")
	if info["lost"]:
		result += " и потеря действия"
	var lines: PackedStringArray = []
	lines.append(("При попадании · " if float(plan["zone"]) > 0 else "Итог · ") + result)
	if not exact and (info["bonus"] or info["pin"]):
		var key: String = OS.get_keycode_string(Settings.precise_keycode())
		lines.append("[%s]  %s" % [key, "Точный · лишит действия" if info["bonus"] else "Прицелиться в ногу"])
	elif exact:
		if not info["bonus"]:
			lines.append("Урон тот же · полоса уже" if float(plan["zone"]) > 0 else "Урон тот же")
		if info["pin"]:
			lines.append("ПКМ · в ногу — без раны, −1 действие")
	return "\n".join(lines)
