extends Node
## Распорядки людей (раздел 6). Запись — «с какого по какое время, где, что делает».
## Окно записи — [from, to). Записи с условием (if) сильнее обычных, priority — ещё сильнее;
## при равенстве побеждает та, что раньше в списке.
## Люди ходят по той же сетке и с той же скоростью (шагов на клетку), что и Ной.

## Код человека -> список записей {from, to, zone, do, if, prio, has_if, gait, spot}.
var entries: Dictionary = {}
## Зона -> точки, куда встают люди (Array[Vector2i]).
var spots: Dictionary = {}
## Люди в фиксированном порядке (по коду).
var codes: Array[String] = []


func load_arc(errors: Array[String]) -> void:
	entries = {}
	spots = {}
	codes = ArcData.npc_codes()
	var activities: Dictionary = ArcData.activities()
	for z: Variant in ArcData.zones():
		var zone: Dictionary = ArcData.zones()[z]
		var list: Array[Vector2i] = []
		for c: Variant in zone.get("spots", []):
			var cell: Vector2i = Vector2i(int((c as Array)[0]), int((c as Array)[1]))
			if not World.is_walkable(cell):
				errors.append("zones.json: %s — точка %s занята или вне карты" % [z, cell])
			list.append(cell)
		if list.is_empty():
			errors.append("zones.json: %s — нет ни одной точки (spots)" % z)
		spots[str(z)] = list
	var data: Dictionary = ArcData.schedules()
	for code: Variant in data:
		if not codes.has(str(code)):
			errors.append("schedules.json: нет такого человека «%s» в npcs.json" % code)
	for code: String in codes:
		var list: Array[Dictionary] = []
		var src: Array = data.get(code, [])
		for i: int in range(src.size()):
			var e: Dictionary = src[i]
			var where: String = "schedules.json: %s #%d" % [code, i]
			var from_step: int = Clock.try_parse_time(str(e.get("from", "")))
			var to_step: int = Clock.try_parse_time(str(e.get("to", "")))
			if from_step < 0 or to_step <= from_step:
				errors.append("%s — плохое время from/to" % where)
				continue
			var zone: String = str(e.get("at", ""))
			if not spots.has(zone):
				errors.append("%s — нет такой зоны «%s»" % [where, zone])
				continue
			var activity: String = str(e.get("do", ""))
			if not activities.has(activity):
				errors.append("%s — нет такого занятия «%s» в activities.json" % [where, activity])
				continue
			var gait: String = str(e.get("gait", "walk"))
			if gait != "walk" and gait != "run":
				errors.append("%s — gait бывает walk или run" % where)
				continue
			var conds: Array[Dictionary] = Rules.compile_conditions(e.get("if"), where, errors)
			list.append({
				"from": from_step,
				"to": to_step,
				"zone": zone,
				"do": activity,
				"if": conds,
				"has_if": not conds.is_empty(),
				"prio": int(e.get("priority", 0)),
				"gait": gait,
				"spot": int(e.get("spot", -1)),
			})
		entries[code] = list


func on_step(s: int) -> void:
	for code: String in codes:
		_update(code, s)


## Номер действующей записи распорядка или -1.
func active_entry(code: String, s: int) -> int:
	var best: int = -1
	var best_key: int = -1
	var list: Array = entries.get(code, [])
	for i: int in range(list.size()):
		var e: Dictionary = list[i]
		if s < int(e["from"]) or s >= int(e["to"]):
			continue
		if not Rules.check(e["if"]):
			continue
		var key: int = int(e["prio"]) * 2 + (1 if bool(e["has_if"]) else 0)
		if best < 0 or key > best_key:
			best = i
			best_key = key
	return best


func target_cell(code: String, entry: Dictionary) -> Vector2i:
	var list: Array = spots[entry["zone"]]
	var idx: int = int(entry["spot"])
	if idx < 0:
		idx = codes.find(code)
	return list[idx % list.size()]


func _update(code: String, s: int) -> void:
	var npc: Dictionary = WorldState.npcs[code]
	if str(npc["out"]) != "" or WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code):
		return
	# Проверить шум: пока не вышло время, человек идёт к месту шума, распорядок ждёт.
	var goto: Array = npc["goto"]
	if not goto.is_empty():
		if s < int(goto[2]):
			if int(npc["entry"]) != -2:
				npc["entry"] = -2
				npc["activity"] = "walk"
				_route(npc, Vector2i(int(goto[0]), int(goto[1])), s)
			_advance(npc, s, code)
			return
		npc["goto"] = []
		npc["entry"] = -3
	var idx: int = active_entry(code, s)
	if idx != int(npc["entry"]):
		if str(npc["activity"]) == "sleep":
			(npc["states"] as Dictionary)["awake"] = 1
		npc["entry"] = idx
		if idx >= 0:
			var e: Dictionary = entries[code][idx]
			npc["gait"] = e["gait"]
			_route(npc, target_cell(code, e), s)
			if (npc["path"] as Array).is_empty():
				_arrive(npc, e)
			else:
				npc["activity"] = "walk"
		else:
			npc["activity"] = "idle"
			var path: Array = npc["path"]
			if path.size() > 1:
				path.resize(1)  # дойти до ближайшей клетки и встать
	_advance(npc, s, code)


func _steps_per_cell(npc: Dictionary) -> int:
	return int(World.STEPS_PER_CELL[str(npc["gait"])])


## Путь к цели. Переход, который уже начался, доводится до конца.
func _route(npc: Dictionary, target: Vector2i, s: int) -> void:
	var path: Array = npc["path"]
	var moving: bool = not path.is_empty()
	var start: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	if moving:
		start = Vector2i(int((path[0] as Array)[0]), int((path[0] as Array)[1]))
	var found: Array[Vector2i] = World.grid.get_id_path(start, target)
	var new_path: Array = []
	if moving:
		new_path.append([start.x, start.y])
	for j: int in range(1, found.size()):
		new_path.append([found[j].x, found[j].y])
	npc["path"] = new_path
	if not moving and not new_path.is_empty():
		npc["move_started_step"] = s
		npc["next_cell_step"] = s + _steps_per_cell(npc)


func _advance(npc: Dictionary, s: int, code: String) -> void:
	var path: Array = npc["path"]
	if path.is_empty() or s < int(npc["next_cell_step"]):
		return
	var nxt: Array = path.pop_front()
	var from: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	npc["x"] = int(nxt[0])
	npc["y"] = int(nxt[1])
	npc["dir"] = Rules.dir_towards(from, Vector2i(int(nxt[0]), int(nxt[1])))
	if not path.is_empty():
		npc["move_started_step"] = s
		npc["next_cell_step"] = s + _steps_per_cell(npc)
	elif int(npc["entry"]) >= 0:
		_arrive(npc, entries[code][int(npc["entry"])])
	elif int(npc["entry"]) == -2:
		npc["activity"] = "idle"


func _arrive(npc: Dictionary, e: Dictionary) -> void:
	npc["activity"] = e["do"]
	if str(e["do"]) == "sleep":
		(npc["states"] as Dictionary)["awake"] = 0
