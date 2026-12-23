extends Node
## Поручения (раздел 10): на каждую часть дня. Поручение — пропуск в зоны.
## Бросил (вне пропуска дольше abandon_minutes) — on_abandon: Ноя ищут, растёт подозрение.
## Автопоручение (раздел 10): вид поручения (kind), которое Ной уже делал в этой арке
## (Head.errands_done), можно сделать на автомате — Ной сам идёт в зону и пробывает там;
## игровое время тратится полностью, показ на x5, любое событие рядом его останавливает.

## Для интерфейса: автопоручение кончилось (reason — почему).
signal auto_stopped(reason: String)

## [{id, from, to, text, giver, target, zones, stay, item, bring, on_done, on_abandon}] по времени.
## bring — второй шаг (решение автора 23.12.2026, #490: воду набирают у брода, а хранят в лагере):
## {object, item, low, full, text}. Постоял у цели — вещь поручения стала bring.item (ведро — ведром с водой);
## сделано, когда вылил у предмета object. Начало поручения ставит предмету low (за ночь вычерпали),
## вылил — full. Который шаг идёт, видно по рукам, отдельного состояния нет.
var errands: Array[Dictionary] = []
var abandon_steps: int = 160
## Сделал дело — пропуск ещё столько шагов, чтобы уйти (errands.json → leave_minutes; решение автора
## 21.12.2026, #438: отнёс ведро — уходи, задержался — ты там уже без дела).
var leave_steps: int = 8
## «Бездельника гоняют» (errands.json → idler): через сколько шагов ожидания на виду гонят и с какого
## расстояния окликают; кто гоняет и что кричит — npcs.json → idler_line (код -> реплика).
var idler_steps: int = 80
var idler_distance: int = 3
var idler_lines: Dictionary = {}
## После каких поручений день кончен (errands.json → idler.rest_after — виды): сделал — вечером не ругают.
var idler_rest: Array[String] = []


func load_arc(errors: Array[String]) -> void:
	errands = []
	var data: Dictionary = ArcData.errands_data()
	abandon_steps = int(data.get("abandon_minutes", 20)) * Clock.STEPS_PER_MINUTE
	leave_steps = maxi(0, int(data.get("leave_minutes", 1))) * Clock.STEPS_PER_MINUTE
	var idler: Dictionary = data.get("idler", {})
	idler_steps = maxi(1, int(idler.get("minutes", 10))) * Clock.STEPS_PER_MINUTE
	idler_distance = maxi(1, int(idler.get("distance", Perception.HEAR_FULL)))
	idler_lines = {}
	idler_rest = []
	for kind: Variant in idler.get("rest_after", []):
		idler_rest.append(str(kind))
	for code: String in ArcData.npc_codes():
		var line: Variant = (ArcData.npcs()[code] as Dictionary).get("idler_line", null)
		if line == null:
			continue
		if not line is String or str(line).strip_edges() == "":
			errors.append("npcs.json: %s — idler_line: реплика строкой" % code)
			continue
		idler_lines[code] = str(line)
	var zones: Dictionary = ArcData.zones()
	for e: Variant in data.get("errands", []):
		var ed: Dictionary = e
		var where: String = "errands.json: %s" % ed.get("id", "")
		var from_step: int = Clock.try_parse_time(str(ed.get("from", "")))
		var to_step: int = Clock.try_parse_time(str(ed.get("to", "")))
		if from_step < 0 or to_step <= from_step:
			errors.append("%s — плохое время" % where)
			continue
		var target: String = str(ed.get("target", ""))
		if not zones.has(target):
			errors.append("%s — нет зоны «%s»" % [where, target])
			continue
		for z: Variant in ed.get("zones", []):
			if not zones.has(str(z)):
				errors.append("%s — нет зоны «%s»" % [where, z])
		var giver: String = str(ed.get("giver", ""))
		if giver != "" and not ArcData.npcs().has(giver):
			errors.append("%s — нет человека «%s» (giver)" % [where, giver])
		var item: String = str(ed.get("item", ""))
		if item != "" and not ArcData.items().has(item):
			errors.append("%s — нет вещи «%s»" % [where, item])
		errands.append({
			"id": str(ed.get("id", "")),
			"kind": str(ed.get("kind", ed.get("id", ""))),
			"giver": str(ed.get("giver", "")),
			"from": from_step,
			"to": to_step,
			"text": str(ed.get("text", "")),
			"target": target,
			"zones": ed.get("zones", []),
			"stay": int(ed.get("stay", 1)) * Clock.STEPS_PER_MINUTE,
			"item": item,
			"bring": _bring(ed, where, errors),
			"on_done": Rules.compile_effects(ed.get("on_done", []), where, errors),
			# Раздача («Кухня» 2–3): кому раздают и из какого котла (objects.json).
			"serves": _serves(ed, where, errors),
			"pot": str(ed.get("pot", "")),
			"on_abandon": Rules.compile_effects(ed.get("on_abandon", []), where, errors),
		})
	errands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["from"]) < int(b["from"]))


static func _bring(ed: Dictionary, where: String, errors: Array[String]) -> Dictionary:
	var src: Dictionary = ed.get("bring", {})
	if src.is_empty():
		return {}
	var out: Dictionary = {}
	for key: String in ["object", "item", "low", "full", "text"]:
		out[key] = str(src.get(key, ""))
		if out[key] == "":
			errors.append("%s — bring: нет «%s»" % [where, key])
	if not ArcData.items().has(out["item"]):
		errors.append("%s — bring: нет вещи «%s»" % [where, out["item"]])
	if str(ed.get("item", "")) == "":
		errors.append("%s — bring без item: нечего наполнять" % where)
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		if str(od["id"]) != out["object"]:
			continue
		for key: String in ["low", "full"]:
			if not (od.get("states", []) as Array).has(out[key]):
				errors.append("%s — bring: у «%s» нет состояния «%s»" % [where, out["object"], out[key]])
		return out
	errors.append("%s — bring: нет предмета «%s» (objects.json)" % [where, out["object"]])
	return out


static func _serves(ed: Dictionary, where: String, errors: Array[String]) -> Array:
	var out: Array = []
	for w: Variant in ed.get("serves", []):
		if not ArcData.npcs().has(str(w)):
			errors.append("%s — serves: нет человека «%s»" % [where, w])
			continue
		out.append(str(w))
	var pot: String = str(ed.get("pot", ""))
	if pot != "":
		var found: bool = false
		for o: Variant in ArcData.objects():
			found = found or str((o as Dictionary)["id"]) == pot
		if not found:
			errors.append("%s — pot: нет предмета «%s» (objects.json)" % [where, pot])
		elif out.is_empty():
			errors.append("%s — pot без serves: некому раздавать" % where)
	return out


func find(id: String) -> Dictionary:
	for e: Dictionary in errands:
		if e["id"] == id:
			return e
	return {}


func at_step(s: int) -> Dictionary:
	for e: Dictionary in errands:
		if s >= int(e["from"]) and s < int(e["to"]):
			return e
	return {}


## Текущее поручение (данные) или пусто.
func current() -> Dictionary:
	return find(str(WorldState.errand.get("id", "")))


## Второй шаг поручения: набрал и несёт к предмету.
func bringing() -> bool:
	if WorldState.errand.get("status", "") != "active":
		return false
	var e: Dictionary = current()
	return not e.is_empty() and _bringing(e)


static func _bringing(e: Dictionary) -> bool:
	return not (e["bring"] as Dictionary).is_empty() and str(WorldState.items["hands"]) == str(e["bring"]["item"])


## Клетка предмета, к которому несут (есть только у поручений с bring).
func bring_cell() -> Vector2i:
	return Actions.object_cells[str(current()["bring"]["object"])]


func _at_goal(e: Dictionary, cell: Vector2i) -> bool:
	if _bringing(e):
		return Grid.metres(cell, bring_cell()) <= Actions.NEAR
	return Rules.in_zone(cell, str(e["target"]))


## Зоны-пропуск текущего поручения: пока оно идёт, и ещё leave_steps после того, как сделано.
func pass_zones() -> Array:
	if WorldState.errand.is_empty() or WorldState.errand["status"] == "abandoned":
		return []
	if WorldState.errand["status"] == "done" \
			and WorldState.step >= int(WorldState.errand.get("done_at", 0)) + leave_steps:
		return []
	var e: Dictionary = current()
	if e.is_empty():
		return []
	var out: Array = (e["zones"] as Array).duplicate()
	out.append(e["target"])
	return out


func on_step(s: int) -> void:
	if Catches.is_outcast():
		WorldState.idler_since = -1  # изгоя бездельником не гоняют
		_drop_for_outcast()
		return
	if s % Clock.STEPS_PER_MINUTE == 0:
		_idler(s)
	var e: Dictionary = at_step(s)
	var cur_id: String = str(WorldState.errand.get("id", ""))
	if str(e.get("id", "")) != cur_id:
		_finish_current()
		if not e.is_empty():
			_begin(e)
			# Ожидание, которому осталось меньше минуты, кончится и само.
			if WorldState.wait_until - s > Clock.STEPS_PER_MINUTE and _wait_began != s:
				stop_auto("errand")  # зовут на дело — ждать дальше нельзя (#537)
	if WorldState.errand.is_empty() or WorldState.errand["status"] != "active":
		if WorldState.auto_errand:
			stop_auto("done")  # ожидание («Подождать до…») поручение не прерывает
		return
	var cur: Dictionary = current()
	var cell: Vector2i = WorldState.noah_cell()
	if _at_goal(cur, cell):
		if Body.asleep():
			return  # спит на месте — дело не делается, но и не брошено
		var pouring: bool = _bringing(cur)
		var fetching: bool = not pouring and not (cur["bring"] as Dictionary).is_empty()
		if fetching and not str(WorldState.items["hands"]) in ["", str(cur["item"])]:
			return  # руки заняты другим — набирать не во что
		WorldState.errand["stay"] = int(WorldState.errand["stay"]) + 1
		if int(WorldState.errand["stay"]) >= (Clock.STEPS_PER_MINUTE if pouring else int(cur["stay"])):
			if fetching:
				WorldState.items["hands"] = cur["bring"]["item"]
				WorldState.errand["stay"] = 0
				return
			if pouring:
				WorldState.items["hands"] = cur["item"]
				WorldState.objects[cur["bring"]["object"]] = cur["bring"]["full"]
			WorldState.errand["status"] = "done"
			WorldState.errand["done_at"] = s
			_remember_done(cur)
			stop_auto("done")
			if not (cur["serves"] as Array).is_empty():
				Actions.serve(cur)
			Rules.apply(cur["on_done"])
		return
	if WorldState.auto_errand and WorldState.path.is_empty() and WorldState.busy_action == "":
		var spots: Array = [bring_cell()] if _bringing(cur) else Schedules.spots.get(cur["target"], [])
		if not spots.is_empty():
			var to: Vector2i = spots[0]
			Body.route(to, s)
	for z: Variant in cur["zones"]:
		if Rules.in_zone(cell, str(z)):
			return
	WorldState.errand["away"] = int(WorldState.errand["away"]) + 1
	if int(WorldState.errand["away"]) >= abandon_steps:
		WorldState.errand["status"] = "abandoned"
		Rules.apply(cur["on_abandon"])


## Отметка в голове: этот вид поручения Ной уже делал (пассивный прогон голову не трогает).
func _remember_done(e: Dictionary) -> void:
	if RunState.building or RunState.simulating:
		return
	if not Head.errands_done.has(str(e["kind"])):
		Head.errands_done.append(str(e["kind"]))
		Head.dirty = true


## Можно ли сейчас сделать поручение на автомате.
func can_auto() -> bool:
	if WorldState.auto_errand or WorldState.errand.is_empty() or WorldState.errand["status"] != "active":
		return false
	var cur: Dictionary = current()
	return not cur.is_empty() and Head.errands_done.has(str(cur["kind"]))


func start_auto() -> void:
	if can_auto():
		Trace.write("errand_mode", ["auto_errand"])
		WorldState.auto_errand = true
		WorldState.follow = ""
		WorldState.hidden = false


## Можно ли сейчас подождать до следующей части дня (раздел 10): не в бою, не в разговоре,
## не во сне и не на автопоручении.
func can_wait() -> bool:
	return WorldState.wait_until < 0 and not WorldState.auto_errand and WorldState.combat.is_empty() \
			and WorldState.dialogue.is_empty() and not Body.asleep()


## Раньше какого шага остановить ожидание: в обучении — к началу следующего дела (ставит Prologue, #513).
## Функция (шаг) -> шаг или -1.
var wait_limit: Callable = Callable()


## До какого шага проматывает «Подождать».
func wait_target(s: int) -> int:
	var until: int = Clock.next_day_part_step(s)
	var limit: int = int(wait_limit.call(s)) if wait_limit.is_valid() else -1
	return limit if limit > s and limit < until else until


## Шаг последней команды «ждать»: поручение, начавшееся в тот же шаг, ожидание не рвёт — игрок его видел.
var _wait_began: int = -1


func start_wait(s: int) -> void:
	if can_wait():
		_wait_began = s
		Trace.write("errand_mode", ["wait"])
		WorldState.wait_until = wait_target(s)
		WorldState.follow = ""


## Остановить автопоручение или ожидание: событие рядом, команда игрока, поручение кончилось,
## ожидание дошло до своего часа («waited») или началось новое поручение («errand»).
## «Бездельника гоняют» (раздел 5, «Пропуск знакомого»): Ной ждёт («Подождать до…») на виду у того,
## кто гоняет бездельников (npcs.json → idler_line), — не в месте своего поручения, не прячась, не дальше
## idler.distance клеток. Пробыл так idler.minutes — тот окликает: ожидание прерывается (причина shooed),
## реплика — как услышанная. Мини-поручений и наказания нет. Раз в минуту, в шаге мира.
func _idler(s: int) -> void:
	var who: String = _idler_watcher() if WorldState.wait_until >= 0 else ""
	if who == "":
		WorldState.idler_since = -1
		return
	if WorldState.idler_since < 0:
		WorldState.idler_since = s
		return
	if s - WorldState.idler_since < idler_steps:
		return
	WorldState.idler_since = -1
	Relations.act("idle", "", [who])  # отношения (#125)
	# Одними и теми же словами окликает раз за жизнь: дальше косится, но ждать не мешает (#561).
	if WorldState.heard_lines.has("idler_" + who):
		return
	stop_auto("shooed")
	var n: Dictionary = WorldState.npcs[who]
	n["dir"] = Rules.dir_towards(WorldState.person_cell(who), WorldState.noah_cell())
	Perception.overhear([{"id": "idler_" + who, "who": who, "text": idler_lines[who], "fact": ""}])


## Работа на сегодня кончена — отдыхать не запрещено (решение автора 23.12.2026, #554): последнее дело
## вечера сделано или уже ночь. Начатое и не сделанное дело отдыхом не считается никогда.
func _day_is_over() -> bool:
	var status: String = str(WorldState.errand.get("status", ""))
	if status == "active":
		return false
	if status == "done" and idler_rest.has(str(current().get("kind", ""))):
		return true
	return Clock.day_part(WorldState.step) in ["night", "deep_night"]


## Кто сейчас видит, как Ной бездельничает (первый по коду), или "".
func _idler_watcher() -> String:
	if idler_lines.is_empty() or WorldState.hidden or Body.asleep() or not WorldState.combat.is_empty() \
			or _day_is_over():
		return ""
	var cell: Vector2i = WorldState.noah_cell()
	if not WorldState.errand.is_empty() and str(WorldState.errand.get("status", "")) == "active":
		for z: Variant in pass_zones():
			if Rules.in_zone(cell, str(z)):
				return ""  # в месте своего поручения — при деле
	var codes: Array = idler_lines.keys()
	codes.sort()
	for c: Variant in codes:
		var code: String = str(c)
		if Perception.present(code) and Grid.metres(WorldState.person_cell(code), cell) <= idler_distance \
				and Perception.can_see(code, "noah"):
			return code
	return ""


func stop_auto(reason: String) -> void:
	if not WorldState.auto_errand and WorldState.wait_until < 0:
		return
	WorldState.auto_errand = false
	WorldState.wait_until = -1
	auto_stopped.emit(reason)


func _begin(e: Dictionary) -> void:
	WorldState.errand = {"id": e["id"], "status": "active", "away": 0, "stay": 0}
	if str(e["item"]) != "" and str(WorldState.items["hands"]) == "":
		WorldState.items["hands"] = e["item"]
	var bring: Dictionary = e["bring"]
	if not bring.is_empty():
		WorldState.objects[bring["object"]] = bring["low"]


## В руках вещь этого поручения — пустая или уже наполненная.
static func _holds(e: Dictionary) -> bool:
	var hands: String = str(WorldState.items["hands"])
	return hands != "" and (hands == str(e["item"]) or _bringing(e))


## Время поручения кончилось: брошенное — последствия; вещь поручения уходит из рук.
func _finish_current() -> void:
	if WorldState.errand.is_empty():
		return
	var cur: Dictionary = current()
	if not cur.is_empty():
		if WorldState.errand["status"] == "active":
			WorldState.errand["status"] = "abandoned"
			Rules.apply(cur["on_abandon"])
		if _holds(cur):
			WorldState.items["hands"] = ""
	WorldState.errand = {}


## Изгою поручений не дают (ревью наград R9): нет пропуска и еды за поручение. Начатое
## поручение снимается без on_abandon — от изгоя ничего не ждут и его не ищут.
func _drop_for_outcast() -> void:
	if not WorldState.errand.is_empty():
		var cur: Dictionary = current()
		if not cur.is_empty() and _holds(cur):
			WorldState.items["hands"] = ""
		WorldState.errand = {}
	if WorldState.auto_errand:
		stop_auto("done")


## Пассивный Ной: в начале поручения идёт в его зону, к середине срока несёт обратно (bring). Шаг -> [команды].
func passive_commands() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in errands:
		var spots: Array = Schedules.spots.get(e["target"], [])
		if spots.is_empty():
			continue
		var cell: Vector2i = spots[0]
		out[int(e["from"])] = ["move:%d,%d" % [cell.x, cell.y]]
		if not (e["bring"] as Dictionary).is_empty():
			var back: Vector2i = Actions.object_cells[str(e["bring"]["object"])]
			@warning_ignore("integer_division")
			out[(int(e["from"]) + int(e["to"])) / 2] = ["move:%d,%d" % [back.x, back.y]]
	return out
