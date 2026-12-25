class_name Offstage
extends RefCounted
## Выбывшие за кадром (#628). Человека схватили или он ушёл (out:кто=captive|gone) — в мире его нет, где он
## шёл, никто не видел. Последствие bring:<кто>,<зона> возвращает его сразу на место: он стоит в этой зоне,
## дальше ведёт распорядок. Мёртвых не возвращает; кто и так на месте, того не трогает.


static func register_words() -> void:
	Rules.register_effect_word("bring", _compile_bring, _do_bring)


static func _compile_bring(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var p: PackedStringArray = arg.split(",")
	if p.size() != 2:
		errors.append("%s — нужно «bring:кто,зона»" % at)
		return {}
	if not ArcData.npcs().has(p[0]):
		errors.append("%s — нет такого человека «%s»" % [at, p[0]])
		return {}
	if not ArcData.zones().has(p[1]):
		errors.append("%s — нет такой зоны «%s»" % [at, p[1]])
		return {}
	return {"k": "bring", "who": p[0], "zone": p[1]}


static func _do_bring(e: Dictionary) -> void:
	var npc: Dictionary = WorldState.npcs[e["who"]]
	if str(npc["out"]) in ["", "dead"]:
		return
	var cell: Vector2i = _free_spot(str(e["zone"]))
	npc["out"] = ""
	npc["x"] = cell.x
	npc["y"] = cell.y
	npc["path"] = []
	npc["goto"] = []
	npc["move_started_step"] = WorldState.step
	npc["next_cell_step"] = WorldState.step
	npc["entry"] = -3  # распорядок выбирается заново


## Первая точка зоны, где никто не стоит; все заняты — первая.
static func _free_spot(zone: String) -> Vector2i:
	var list: Array = Schedules.spots[zone]
	for spot: Vector2i in list:
		var busy: bool = spot == WorldState.noah_cell()
		for code: String in WorldState.npcs:
			busy = busy or (str(WorldState.npcs[code]["out"]) == "" and WorldState.person_cell(code) == spot)
		if not busy:
			return spot
	return list[0]
