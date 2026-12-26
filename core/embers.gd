class_name Embers
extends RefCounted
## Вещи, которые тлеют (#637): items.json → embers {minutes, out}. Попала к Ною — через minutes игровых
## минут погаснет и станет вещью out; та ничего не умеет, пока её не разожгут. Тлеет и в кармане, и на земле.
##
## rekindle:вещь — последствие действия у огня: погасшая у Ноя снова тлеет, полный срок.
## smoke:кто,минуты — последствие: место, где стоит человек (или noah), заволакивает дымом, Ной в
## нём останавливается. Остальное — показ
## (PotSmoke): что делают люди рядом, решают реплики события. Дым боя — отдельно, Combat.

const FIELDS: Array[String] = ["minutes", "out"]

## Вещь -> {steps, out}.
static var _burn: Dictionary = {}


static func register_words() -> void:
	Rules.register_effect_word("smoke", _compile_smoke, _do_smoke)
	Rules.register_effect_word("rekindle", _compile_rekindle, _do_rekindle)


static func load_arc(errors: Array[String]) -> void:
	_burn = {}
	var items: Dictionary = ArcData.items()
	var ids: Array = items.keys()
	ids.sort()
	for id: Variant in ids:
		if not items[id] is Dictionary or not (items[id] as Dictionary).has("embers"):
			continue
		var at: String = "items.json: %s — embers" % id
		if not items[id]["embers"] is Dictionary:
			errors.append("%s: нужен словарь {minutes, out}" % at)
			continue
		var d: Dictionary = items[id]["embers"]
		for k: Variant in d:
			if not FIELDS.has(str(k)):
				errors.append("%s: неизвестное поле «%s»" % [at, k])
		var minutes: int = int(d.get("minutes", 0))
		var out: String = str(d.get("out", ""))
		if minutes <= 0:
			errors.append("%s: minutes — больше нуля" % at)
			continue
		if not items.has(out) or out == str(id):
			errors.append("%s: out — другая вещь из items.json, а не «%s»" % [at, out])
			continue
		if str(items[out].get("slot", "pocket")) != str(items[id].get("slot", "pocket")):
			errors.append("%s: «%s» должна лежать там же, где лежала тлеющая (slot)" % [at, out])
			continue
		_burn[str(id)] = {"steps": minutes * Clock.STEPS_PER_MINUTE, "out": out}


static func on_minute(s: int) -> void:
	var st: EmbersState = EmbersState.of()
	for id: String in _burn:  # порядок кодов — из load_arc
		if not _exists(id):
			st.out_at.erase(id)
		elif not st.out_at.has(id):
			st.out_at[id] = s + int(_burn[id]["steps"])
		elif s >= int(st.out_at[id]):
			_go_out(id, str(_burn[id]["out"]))
			st.out_at.erase(id)
	if not st.smoke.is_empty():
		st.smoke = st.smoke.filter(func(r: Array) -> bool: return s < int(r[2]))


## Сколько игровых минут вещи ещё тлеть; -1 — не тлеет или ещё не считали.
static func minutes_left(id: String) -> int:
	var st: EmbersState = EmbersState.of()
	if not st.out_at.has(id):
		return -1
	@warning_ignore("integer_division")
	return maxi(0, int(st.out_at[id]) - WorldState.step) / Clock.STEPS_PER_MINUTE


static func _exists(id: String) -> bool:
	return WorldState.has_item(id) or WorldState.ground.any(func(g: Array) -> bool: return str(g[2]) == id)


## Погасла там же, где была: в руке, в том же кармане или на той же клетке.
static func _go_out(id: String, out: String) -> void:
	_swap_carried(id, out)
	for g: Variant in WorldState.ground:
		if str((g as Array)[2]) == id:
			(g as Array)[2] = out


## Срок считается заново с ближайшей минуты.
static func _do_rekindle(e: Dictionary) -> void:
	var id: String = str(e["item"])
	EmbersState.of().out_at.erase(id)
	_swap_carried(str((ArcData.items()[id]["embers"] as Dictionary)["out"]), id)


## Вещь при Ное стала другой там же, где лежала.
static func _swap_carried(from: String, to: String) -> void:
	if str(WorldState.items["hands"]) == from:
		WorldState.items["hands"] = to
	var pockets: Array = WorldState.items["pockets"]
	for i: int in pockets.size():
		if str(pockets[i]) == from:
			pockets[i] = to


static func _compile_rekindle(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if not (ArcData.items().get(arg, {}) as Dictionary).has("embers"):
		errors.append("%s — нужно «rekindle:вещь», а у «%s» нет embers в items.json" % [at, arg])
		return {}
	return {"k": "rekindle", "item": arg}


static func _compile_smoke(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var p: PackedStringArray = arg.split(",")
	if p.size() != 2 or not p[1].is_valid_int() or p[1].to_int() <= 0:
		errors.append("%s — нужно «smoke:кто,минуты»" % at)
		return {}
	if p[0] != "noah" and not ArcData.npcs().has(p[0]):
		errors.append("%s — нет такого человека «%s»" % [at, p[0]])
		return {}
	return {"k": "smoke", "who": p[0], "minutes": p[1].to_int()}


static func _do_smoke(e: Dictionary) -> void:
	var cell: Vector2i = WorldState.person_cell(str(e["who"]))
	if str(e["who"]) == "noah":
		WorldState.path.clear()  # в дыму он встаёт: дальше — новым щелчком
	EmbersState.of().smoke.append([cell.x, cell.y, WorldState.step + int(e["minutes"]) * Clock.STEPS_PER_MINUTE])
