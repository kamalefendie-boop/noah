extends Node
## Распорядки людей (раздел 6). Запись — «с какого по какое время, где, что делает».
## Окно записи — [from, to). Записи с условием (if) сильнее обычных, priority — ещё сильнее;
## при равенстве побеждает та, что раньше в списке.
## Люди ходят по той же сетке и с той же скоростью (шагов на клетку), что и Ной.
## at: "@noah" — идти к Ною и держаться в keep клетках от него (следит, ищет, зовёт);
## every/for — запись действует только первые for минут каждых every минут (проверяет, где он).
## Отношение к Ною (npcs.json → toward_noah, раздел 8–9, приметы): shun — когда Ной ближе
## distance клеток, отходит (крестится); glance — раз в every минут оборачивается на Ноя.

const AT_NOAH: String = "@noah"

## Код человека -> список записей {from, to, zone, do, if, prio, has_if, gait, spot}.
var entries: Dictionary = {}
## Зона -> точки, куда встают люди (Array[Vector2i]).
var spots: Dictionary = {}
## Люди в фиксированном порядке (по коду).
var codes: Array[String] = []
## Отношение к Ною: код -> [{if, do (shun/glance), distance, every, sign}].
var toward: Dictionary = {}


## Ищущий на месте шума оглядывается раз в столько шагов (две секунды на x1).
static var SEARCH_TURN_STEPS: int  # data/tuning.json (аудит В5)

func load_arc(errors: Array[String]) -> void:
	entries = {}
	_windows = {}
	spots = {}
	toward = {}
	codes = ArcData.npc_codes()
	var activities: Dictionary = ArcData.activities()
	for z: Variant in ArcData.zones():
		var zone: Dictionary = ArcData.zones()[z]
		var list: Array[Vector2i] = []
		for c: Variant in zone.get("spots", []):
			var cell: Vector2i = Vector2i(int((c as Array)[0]), int((c as Array)[1]))
			if not Grid.is_walkable(cell):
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
			if zone != AT_NOAH and not spots.has(zone):
				errors.append("%s — нет такой зоны «%s»" % [where, zone])
				continue
			var every: int = int(e.get("every", 0))
			var span: int = int(e.get("for", every))
			if every < 0 or span <= 0 and every > 0 or span > every:
				errors.append("%s — every и for: минуты, for не больше every" % where)
				continue
			var activity: String = str(e.get("do", ""))
			if not activities.has(activity):
				errors.append("%s — нет такого занятия «%s» в activities.json" % [where, activity])
				continue
			var gait: String = str(e.get("gait", "walk"))
			if gait != "walk" and gait != "run":
				errors.append("%s — gait бывает walk или run" % where)
				continue
			var conds: Array[Dictionary] = Rules.compile_world_conditions(e.get("if"), where, errors)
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
				"keep": maxi(1, int(e.get("keep", 3))),
				"every": every * Clock.STEPS_PER_MINUTE,
				"for": span * Clock.STEPS_PER_MINUTE,
			})
			if e.has("face"):
				var point: Array = e.face
				list.back()["face"] = Vector2i(point[0], point[1])
		entries[code] = list
		var rules: Array = []
		var person: Dictionary = ArcData.npcs()[code]
		for r: Variant in person.get("toward_noah", []):
			var rd: Dictionary = r
			var where: String = "npcs.json: %s toward_noah" % code
			var what: String = str(rd.get("do", ""))
			if what != "shun" and what != "glance":
				errors.append("%s — do бывает shun или glance" % where)
				continue
			rules.append({"if": Rules.compile_world_conditions(rd.get("if", []), where, errors), "do": what,
					"distance": maxi(1, int(rd.get("distance", 2))),
					"every": maxi(1, int(rd.get("every", 5))) * Clock.STEPS_PER_MINUTE,
					"sign": str(rd.get("sign", ""))})
		toward[code] = rules


func on_step(s: int) -> void:
	for code: String in codes:
		_update(code, s)
		_toward_noah(code, s)


## Записи, чьё окно времени [from, to) содержит шаг: человек -> [с какого шага, до какого, номера, список].
## Набор меняется только на границах окон, поэтому между ними не перебирается весь распорядок
## (аудит Fable 11 декабря 2026, пачка 2: распорядки — самая дорогая часть шага мира).
var _windows: Dictionary = {}


func _window(code: String, s: int, list: Array) -> PackedInt32Array:
	var w: Variant = _windows.get(code)
	if w != null and is_same((w as Array)[3], list) and int((w as Array)[4]) == list.size() \
			and s >= int((w as Array)[0]) and s < int((w as Array)[1]):
		return (w as Array)[2]
	var lo: int = -(1 << 62)
	var hi: int = 1 << 62
	var idx: PackedInt32Array = PackedInt32Array()
	for i: int in range(list.size()):
		var e: Dictionary = list[i]
		var f: int = int(e["from"])
		var t: int = int(e["to"])
		if s < f:
			hi = mini(hi, f)
		elif s >= t:
			lo = maxi(lo, t)
		else:
			idx.append(i)
			lo = maxi(lo, f)
			hi = mini(hi, t)
	_windows[code] = [lo, hi, idx, list, list.size()]
	return idx


## Номер действующей записи распорядка или -1.
func active_entry(code: String, s: int) -> int:
	var best: int = -1
	var best_key: int = -1
	var list: Array = entries.get(code, [])
	for i: int in _window(code, s, list):
		var e: Dictionary = list[i]
		var every: int = int(e.get("every", 0))
		if every > 0 and (s - int(e["from"])) % every >= int(e.get("for", every)):
			continue
		if not Rules.check(e["if"]):
			continue
		var key: int = int(e["prio"]) * 2 + (1 if bool(e["has_if"]) else 0)
		if best < 0 or key > best_key:
			best = i
			best_key = key
	return best


## Куда человек пойдёт следующим по распорядку (знание в мире, раздел 8): первая запись после
## текущей, у которой другая клетка, в пределах суток (шаг по 5 минут). Нет — (-1, -1). Только показ.
## Условия записей с time: / daypart: проверяются на тот будущий момент, а не на сейчас (аудит 11.12, О6);
## остальное (флаги, состояния) — как в мире сейчас: будущего мира никто не знает.
func next_cell(code: String, s: int) -> Vector2i:
	var list: Array = entries.get(code, [])
	var cur: int = active_entry(code, s)
	var here: Vector2i = target_cell(code, list[cur]) if cur >= 0 else Vector2i(-1, -1)
	var probe: int = 5 * Clock.STEPS_PER_MINUTE
	var t: int = s + probe
	var out: Vector2i = Vector2i(-1, -1)
	while t <= s + Clock.STEPS_PER_DAY:
		Rules.probe_step = t
		var idx: int = active_entry(code, t)
		Rules.probe_step = -1
		if idx >= 0 and idx != cur and str((list[idx] as Dictionary)["zone"]) != AT_NOAH:
			var cell: Vector2i = target_cell(code, list[idx])
			if cell != here:
				out = cell
				break
		t += probe
	return out


func target_cell(code: String, entry: Dictionary) -> Vector2i:
	if str(entry["zone"]) == AT_NOAH:
		return WorldState.noah_cell()  # keep — в _route_to_noah
	var list: Array = spots.get(entry["zone"], [])
	if list.is_empty():
		return Vector2i(0, 0)  # ошибка данных уже сообщена при загрузке
	var idx: int = int(entry["spot"])
	if idx < 0:
		idx = codes.find(code)
	return list[idx % list.size()]


func _update(code: String, s: int) -> void:
	var npc: Dictionary = WorldState.npcs[code]
	if str(npc["out"]) != "" or WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code):
		return
	# Свалился от сонной травы (последствие knock_out): спит, где стоял; распорядок ждёт.
	if int(npc["knocked_until"]) > 0:
		if s < int(npc["knocked_until"]):
			return
		npc["knocked_until"] = 0
		(npc["states"] as Dictionary)["awake"] = 1
		npc["activity"] = "idle"
		npc["entry"] = -3  # проснулся — распорядок выбирается заново
	# Проверить шум: пока не вышло время, человек идёт к месту шума, распорядок ждёт.
	var goto: Array = npc["goto"]
	if not goto.is_empty():
		if s < int(goto[2]):
			if int(npc["entry"]) != -2:
				npc["entry"] = -2
				npc["activity"] = "walk"
				_route(npc, Vector2i(int(goto[0]), int(goto[1])), s)
			_advance(npc, s, code)
			# Дошёл — ищет: оглядывается по сторонам, пока не выйдет время (скрытность, «идут проверить»).
			if (npc["path"] as Array).is_empty() and s % SEARCH_TURN_STEPS == 0:
				npc["dir"] = posmod(int(npc["dir"]) + 3, 8)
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
			if str(e["zone"]) == AT_NOAH:
				_route_to_noah(npc, e, s)
			else:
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
	elif idx >= 0 and str(entries[code][idx]["zone"]) == AT_NOAH and s % Clock.STEPS_PER_MINUTE == 0:
		_route_to_noah(npc, entries[code][idx], s)  # Ной ушёл — догнать
	_advance(npc, s, code)


## Запись «@noah»: подойти к Ною на keep клеток и смотреть на него; путь — раз в минуту.
func _route_to_noah(npc: Dictionary, e: Dictionary, s: int) -> void:
	var here: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var noah: Vector2i = WorldState.noah_cell()
	var keep: int = int(e.get("keep", 3))
	if Grid.metres(here, noah) <= keep:
		var path: Array = npc["path"]
		if path.size() > 1:
			path.resize(1)
		if path.is_empty():
			npc["activity"] = e["do"]
			npc["dir"] = Rules.dir_towards(here, noah)
		return
	_route(npc, noah, s)
	var path: Array = npc["path"]
	# Остановиться за keep клеток до Ноя (переход, который уже начался, остаётся).
	while path.size() > 1:
		var last: Array = path[path.size() - 1]
		if Grid.metres(Vector2i(int(last[0]), int(last[1])), noah) > keep:
			break
		path.remove_at(path.size() - 1)
	npc["activity"] = "walk" if not path.is_empty() else e["do"]


## Отношение к Ною (npcs.json → toward_noah), раз в минуту, у тех, кто на ногах и не в бою.
func _toward_noah(code: String, s: int) -> void:
	if s % Clock.STEPS_PER_MINUTE != 0 or (toward.get(code, []) as Array).is_empty():
		return
	var npc: Dictionary = WorldState.npcs[code]
	if str(npc["out"]) != "" or int((npc["states"] as Dictionary)["awake"]) == 0 \
			or WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code):
		return
	var here: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	var noah: Vector2i = WorldState.noah_cell()
	var d: int = Grid.metres(here, noah)
	for r: Variant in toward[code]:
		var rule: Dictionary = r
		if not Rules.check(rule["if"]):
			continue
		match str(rule["do"]):
			"glance":
				# Чаще смотрит в сторону Ноя: раз в every минут оборачивается, если он в пределах взгляда.
				if (s / Clock.STEPS_PER_MINUTE) % (int(rule["every"]) / Clock.STEPS_PER_MINUTE) == 0 \
						and d > 0 and d <= Perception.view_range(noah) and Perception.line_clear(here, noah):
					npc["dir"] = Rules.dir_towards(here, noah)
					_sign(npc, str(rule["sign"]), s)
			"shun":
				# Крестится и отходит: Ной ближе distance клеток — уйти от него на пару клеток дальше.
				if d <= int(rule["distance"]) and (npc["goto"] as Array).is_empty():
					var away: Vector2i = _away_from(here, noah, int(rule["distance"]) + 2)
					if away != here:
						npc["goto"] = [away.x, away.y, s + 3 * Clock.STEPS_PER_MINUTE]
						_sign(npc, str(rule["sign"]), s)


## Клетка в стороне от Ноя на n клеток дальше (последняя проходимая по прямой от него).
func _away_from(here: Vector2i, noah: Vector2i, n: int) -> Vector2i:
	var v: Vector2i = here - noah
	var step_dir: Vector2i = Vector2i(signi(v.x), signi(v.y))
	if step_dir == Vector2i.ZERO:
		step_dir = Vector2i(1, 0)
	var best: Vector2i = here
	for i: int in range(1, Grid.cells(n) + 1):
		var c: Vector2i = here + step_dir * i
		if not Grid.is_walkable(c):
			break
		best = c
	return best


## Видимая примета над человеком (только показ; в мире — чтобы показ был детерминирован).
func _sign(npc: Dictionary, text: String, s: int) -> void:
	if text != "":
		npc["sign"] = text
		npc["sign_until"] = s + 2 * Clock.STEPS_PER_MINUTE


func _steps_per_cell(npc: Dictionary) -> int:
	return Grid.steps_per_cell(str(npc["gait"]))


## Путь к цели. Переход, который уже начался, доводится до конца; кто стоит перед занятой клеткой, ещё
## не шагнул — путь от своей (#573: иначе двое в проходе ждали друг друга).
func _route(npc: Dictionary, target: Vector2i, s: int) -> void:
	var path: Array = npc["path"]
	var moving: bool = not path.is_empty() and Occupancy.stepping(
			Vector2i(int(path[0][0]), int(path[0][1])), int(npc["move_started_step"]), int(npc["next_cell_step"]))
	var start: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	if moving:
		start = Vector2i(int((path[0] as Array)[0]), int((path[0] as Array)[1]))
	var found: Array[Vector2i] = Grid.astar.get_id_path(start, target)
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
	# Одна клетка — один человек (#400): занято — стоит, долго — обходит, цель занята — ждёт рядом.
	match Occupancy.npc_step(code, npc, s, _steps_per_cell(npc)):
		"hold":
			return
		"arrive":
			_arrived(npc, code)
			return
	path = npc["path"]
	var nxt: Array = path.pop_front()
	var from: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
	npc["x"] = int(nxt[0])
	npc["y"] = int(nxt[1])
	npc["dir"] = Rules.dir_towards(from, Vector2i(int(nxt[0]), int(nxt[1])))
	if not path.is_empty():
		npc["move_started_step"] = s
		npc["next_cell_step"] = s + _steps_per_cell(npc)
	else:
		_arrived(npc, code)


## Путь кончился: занятие записи распорядка или, после шума, стоит.
func _arrived(npc: Dictionary, code: String) -> void:
	if int(npc["entry"]) >= 0:
		_arrive(npc, entries[code][int(npc["entry"])])
	elif int(npc["entry"]) == -2:
		npc["activity"] = "idle"


func _arrive(npc: Dictionary, e: Dictionary) -> void:
	npc["activity"] = e["do"]
	if e.has("face"):
		var here := Vector2i(npc.x, npc.y)
		if here != e.face:
			npc.dir = Rules.dir_towards(here, e.face)
	if str(e["do"]) == "sleep":
		(npc["states"] as Dictionary)["awake"] = 0
