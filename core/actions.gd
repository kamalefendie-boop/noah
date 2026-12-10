extends Node
## Действия Ноя (раздел 11) и кнопки на месте (раздел 14).
## Действия из данных (actions.json) и встроенные: спрятаться, подслушивать, следить,
## бросить камень, подобрать вещь, тайник. На экране не больше трёх кнопок.

## Для интерфейса: действие закончено.
signal finished(id: String, label: String)

const MAX_BUTTONS: int = 3
## Насколько близко надо подойти: к человеку и к предмету — соседняя клетка.
const NEAR: int = 1
## Следить — держаться на таком расстоянии; кнопка «следить» — для тех, кто не дальше FOLLOW_PICK.
const FOLLOW_DISTANCE: int = 3
const FOLLOW_PICK: int = 6
const STONE_RANGE: int = 6
const STONE_NOISE: int = 6

## Код -> {id, verb, label, kind (npc/object/zone), target, requires, effects, duration, noise, suspicious_to, lead}
var actions: Dictionary = {}
## Клетки предметов окружения: код -> Vector2i; подписи.
var object_cells: Dictionary = {}
var object_labels: Dictionary = {}


func load_arc(errors: Array[String]) -> void:
	actions = {}
	object_cells = {}
	object_labels = {}
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		var c: Array = od.get("cell", [0, 0])
		object_cells[str(od["id"])] = Vector2i(int(c[0]), int(c[1]))
		object_labels[str(od["id"])] = str(od.get("label", od["id"]))
	var persons: Dictionary = ArcData.npcs()
	var zones: Dictionary = ArcData.zones()
	for a: Variant in ArcData.actions():
		var ad: Dictionary = a
		var id: String = str(ad.get("id", ""))
		var where: String = "actions.json: %s" % id
		if id.is_empty() or actions.has(id):
			errors.append("actions.json: пустой или повторный id «%s»" % id)
			continue
		var verb: String = str(ad.get("verb", ""))
		# Без глагола — действие на месте, которое не глагол (вылечить рану, поесть, лечь спать).
		if verb != "" and not Rules.VERBS.has(verb):
			errors.append("%s — нет такого глагола «%s»" % [where, verb])
			continue
		var target: PackedStringArray = str(ad.get("target", "")).split(":")
		if str(ad.get("target", "")) == "self":
			target = PackedStringArray(["self", ""])
		var ok: bool = (target[0] == "self") or target.size() == 2 and (
				(target[0] == "npc" and persons.has(target[1]))
				or (target[0] == "object" and object_cells.has(target[1]))
				or (target[0] == "zone" and zones.has(target[1])))
		if not ok:
			errors.append("%s — цель «%s»: npc:/object:/zone: и существующий код" % [where, ad.get("target", "")])
			continue
		for who: Variant in ad.get("suspicious_to", []):
			if not persons.has(str(who)):
				errors.append("%s — suspicious_to: нет человека «%s»" % [where, who])
		var lead: String = str(ad.get("lead", ""))
		if lead != "":
			var found: bool = false
			for l: Variant in ArcData.leads():
				found = found or str((l as Dictionary).get("id", "")) == lead
			if not found:
				errors.append("%s — нет зацепки «%s» (leads.json)" % [where, lead])
		actions[id] = {
			"id": id,
			"verb": verb,
			"label": str(ad.get("label", id)),
			"kind": target[0],
			"target": target[1],
			"requires": Rules.compile_conditions(ad.get("requires", []), where, errors),
			"effects": Rules.compile_effects(ad.get("effects", []), where, errors),
			"duration": maxi(0, int(ad.get("duration", 1))) * Clock.STEPS_PER_MINUTE,
			"noise": int(ad.get("noise", 0)),
			"suspicious_to": ad.get("suspicious_to", []),
			"lead": str(ad.get("lead", "")),
			"errand": str(ad.get("errand", "")),
			# Текст звена цепочки в журнале (раздел 11); пусто — действие в цепочку не пишется.
			"chain_text": str(ad.get("chain_text", "")),
		}


## Мысль Ноя на кнопке (только показ, читает Head): у облегчения — сколько оно снимет сейчас
## (Development.relief_thought: близость, пакость, большая месть; «Зарезать спящего» — тоже месть).
func thought(id: String) -> String:
	if id.begins_with("b:stab:"):
		return Development.relief_thought("revenge", id.substr(7))
	var a: Dictionary = actions.get(id, {})
	for e: Dictionary in a.get("effects", [] as Array[Dictionary]):
		match str(e["k"]):
			"closeness":
				return Development.relief_thought("closeness", str(e["who"]))
			"spite":
				return Development.relief_thought("spite", str(e["who"]))
			"kill":
				return Development.relief_thought("revenge", str(e["who"]))
	return ""


func is_suspicious_to(id: String, who: String) -> bool:
	var a: Dictionary = actions.get(id, {})
	return not a.is_empty() and (a["suspicious_to"] as Array).has(who)


func label_of(id: String) -> String:
	if actions.has(id):
		return str(actions[id]["label"])
	return id


# --- что доступно здесь и сейчас -----------------------------------------

## Кнопки на месте: [{id, label}], не больше трёх — первая страница available_all().
func available() -> Array[Dictionary]:
	var all: Array[Dictionary] = available_all()
	return all.slice(0, MAX_BUTTONS)


## Все действия, доступные здесь и сейчас, по порядку: зацепка, поручение, остальные,
## встроенные (спрятаться, подслушать, следить, подобрать) — последними. На экране — по три,
## остальные листаются (Tab); выполнить можно любое из них, не только видимое.
func available_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WorldState.combat.is_empty() or WorldState.busy_action != "" or WorldState.arc_outcome != "":
		return out
	var ranked: Array = []
	for id: Variant in actions:
		var a: Dictionary = actions[id]
		if (str(a["verb"]) == "" or Head.has_verb(str(a["verb"]))) and _near(a) and Rules.check(a["requires"]) \
				and not (Development.has_scar("cold_hands") and _is_closeness(a)):
			var rank: int = 2
			if str(a["lead"]) != "" and Knowledge.is_lead_open(str(a["lead"])):
				rank = 0
			elif str(a["errand"]) != "" and str(WorldState.errand.get("id", "")).begins_with(str(a["errand"])):
				rank = 1
			ranked.append([rank, str(id), {"id": str(id), "label": str(a["label"])}])
	# Встроенные (спрятаться, подслушать, следить, подобрать) — после действий из данных:
	# на месте важнее то, что можно сделать именно здесь.
	for b: Dictionary in _builtin():
		ranked.append([int(b.get("rank", 3)), str(b["id"]), {"id": b["id"], "label": b["label"]}])
	ranked.sort_custom(func(x: Array, y: Array) -> bool:
		return int(x[0]) < int(y[0]) or (int(x[0]) == int(y[0]) and str(x[1]) < str(y[1])))
	for r: Variant in ranked:
		out.append((r as Array)[2])
	return out


func _near(a: Dictionary) -> bool:
	var cell: Vector2i = WorldState.noah_cell()
	match str(a["kind"]):
		"npc":
			var n: Dictionary = WorldState.npcs[a["target"]]
			return str(n["out"]) == "" and Rules.dist(cell, WorldState.person_cell(str(a["target"]))) <= NEAR
		"object":
			return Rules.dist(cell, object_cells[a["target"]]) <= NEAR
		"zone":
			return Rules.in_zone(cell, str(a["target"]))
		"self":
			return true
	return false


func _builtin() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cell: Vector2i = WorldState.noah_cell()
	# Поручение, которое Ной уже делал, — на автомате (раздел 10); стоит рядом с делами поручения.
	if Errands.can_auto():
		out.append({"id": "b:auto", "label": "На автомате: " + str(Errands.current()["text"]), "rank": 1})
	for g: Variant in WorldState.ground:
		var e: Array = g
		if int(e[0]) == cell.x and int(e[1]) == cell.y:
			out.append({"id": "b:pick:" + str(e[2]), "label": "Подобрать: " + ArcData.item_name(str(e[2]))})
	if Head.has_verb("hide"):
		if WorldState.hidden:
			out.append({"id": "b:unhide", "label": "Выйти из укрытия"})
		elif Perception.zone_flag(cell, "cover") != "":
			out.append({"id": "b:hide", "label": "Спрятаться"})
	if Head.has_verb("eavesdrop"):
		out.append({"id": "b:eavesdrop", "label": "Перестать подслушивать" if WorldState.eavesdrop else "Подслушивать"})
	if Head.has_verb("follow"):
		if WorldState.follow != "":
			out.append({"id": "b:unfollow", "label": "Перестать следить"})
		else:
			var best: String = ""
			var best_d: int = FOLLOW_PICK + 1
			for code: String in ArcData.npc_codes():
				var d: int = Rules.dist(cell, WorldState.person_cell(code))
				if d < best_d and d > NEAR and str(WorldState.npcs[code]["out"]) == "" and Perception.can_see("noah", code):
					best = code
					best_d = d
			if best != "":
				out.append({"id": "b:follow:" + best, "label": "Следить: " + ArcData.npc_name(best)})
	# Зарезать спящего (раздел 5, «Обиды и месть»): удар по спящему — две раны, «добить
	# лежащего» — ещё одна; не хватило — проснётся и убьёт Ноя на месте.
	if Head.has_verb("fight") and int(WorldState.items["knives"]) > 0:
		for code: String in ArcData.npc_codes():
			var n: Dictionary = WorldState.npcs[code]
			if str(n["out"]) == "" and int((n["states"] as Dictionary)["awake"]) == 0 \
					and Rules.dist(cell, WorldState.person_cell(code)) <= 1:
				out.append({"id": "b:stab:" + code, "label": "Зарезать спящего: " + ArcData.npc_name(code)})
	if Head.has_verb("distract") and WorldState.has_item("stone"):
		out.append({"id": "b:stone", "label": "Бросить камень (отвлечь)"})
	out.append_array(Catches.builtin_actions(cell))
	var stash: String = Perception.zone_flag(cell, "stash")
	if stash != "":
		for it: Variant in WorldState.stashes.get(stash, []):
			out.append({"id": "b:unstash:" + str(it), "label": "Взять из тайника: " + ArcData.item_name(str(it))})
		if str(WorldState.items["hands"]) != "":
			out.append({"id": "b:stash:" + str(WorldState.items["hands"]), "label": "Спрятать: " + ArcData.item_name(str(WorldState.items["hands"]))})
		for it: Variant in WorldState.items["pockets"]:
			out.append({"id": "b:stash:" + str(it), "label": "Спрятать: " + ArcData.item_name(str(it))})
	return out


# --- выполнение -----------------------------------------------------------

## «Холодные руки»: к Ною больше не подходят — тихих моментов (последствие closeness) на месте нет.
static func _is_closeness(a: Dictionary) -> bool:
	for e: Variant in a["effects"]:
		if str((e as Dictionary).get("k", "")) == "closeness":
			return true
	return false


## Команда action:<код>. Недоступное сейчас действие ничего не делает (вернёт false).
func start(id: String, s: int) -> bool:
	var ok: bool = false
	for b: Dictionary in available_all():
		if b["id"] == id:
			ok = true
	if not ok:
		return false
	if id.begins_with("b:"):
		_builtin_do(id.substr(2))
		return true
	var a: Dictionary = actions[id]
	WorldState.path.clear()
	WorldState.follow = ""
	WorldState.hidden = false  # делать что-то и прятаться одновременно нельзя
	var noise: int = int(a["noise"])
	if a["verb"] == "steal" and Head.skill_rank("sleight") >= 1:
		noise = 0  # ловкость рук: кража без звука
	Perception.make_noise(WorldState.noah_cell(), noise, false, true)
	if int(a["duration"]) == 0:
		_finish(id)
		return true
	WorldState.busy_action = id
	WorldState.busy_until = s + int(a["duration"])
	return true


func _builtin_do(what: String) -> void:
	var parts: PackedStringArray = what.split(":", true, 1)
	var arg: String = parts[1] if parts.size() > 1 else ""
	var cell: Vector2i = WorldState.noah_cell()
	match parts[0]:
		"hide":
			WorldState.path.clear()
			WorldState.hidden = true
		"unhide":
			WorldState.hidden = false
		"eavesdrop":
			WorldState.eavesdrop = not WorldState.eavesdrop
		"follow":
			WorldState.follow = arg
		"unfollow":
			WorldState.follow = ""
		"stone":
			WorldState.take_item("stone")
			var dir: Vector2i = WorldState.DIRS[WorldState.noah_dir]
			var target: Vector2i = cell
			for i: int in range(STONE_RANGE):
				var nxt: Vector2i = target + dir
				if not World.is_walkable(nxt):
					break
				target = nxt
			WorldState.ground.append([target.x, target.y, "stone"])
			Perception.make_noise(target, STONE_NOISE, true, true)
		"pick":
			for i: int in range(WorldState.ground.size()):
				var e: Array = WorldState.ground[i]
				if int(e[0]) == cell.x and int(e[1]) == cell.y and str(e[2]) == arg:
					WorldState.ground.remove_at(i)
					WorldState.give_item(arg)
					break
		"stash":
			var zone: String = Perception.zone_flag(cell, "stash")
			WorldState.take_item(arg)
			if not WorldState.stashes.has(zone):
				WorldState.stashes[zone] = []
			(WorldState.stashes[zone] as Array).append(arg)
		"unstash":
			var zone: String = Perception.zone_flag(cell, "stash")
			(WorldState.stashes[zone] as Array).erase(arg)
			WorldState.give_item(arg)
		"stab":
			_stab_sleeper(arg)
		"pay":
			Catches.pay(arg)
		"bribe":
			Catches.bribe(arg)
		"auto":
			Errands.start_auto()


## Удар ножом по спящему. Хватило ран — убит (Ной убил: жестокость, месть по обиде);
## нет — проснулся и убивает Ноя (npcs.json → wake_kills, иначе woke_and_killed).
func _stab_sleeper(code: String) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var nd: Dictionary = ArcData.npcs()[code]
	n["wounds"] = int(n["wounds"]) + 2 + (1 if Head.skill_rank("knife_close") >= 1 else 0)
	if int(n["wounds"]) >= int(nd.get("wounds_max", 3)):
		Rules.apply(Rules.compile_effects(["kill:" + code], "зарезать", [] as Array[String]))
		return
	(n["states"] as Dictionary)["awake"] = 1
	(n["states"] as Dictionary)["mood"] = "angry"
	Development.add_grudge(code, "mortal")  # он убил Ноя, даже если у причины смерти нет убийцы
	LoopManager.die(str(nd.get("wake_kills", "woke_and_killed")))


func on_step(s: int) -> void:
	if WorldState.busy_action != "" and s >= WorldState.busy_until:
		_finish(WorldState.busy_action)


func _finish(id: String) -> void:
	WorldState.busy_action = ""
	WorldState.busy_until = 0
	var a: Dictionary = actions[id]
	# Звено цепочки: действие Ноя (он его видел — сам делал).
	var link: String = Knowledge.chain_begin("a:" + id, Rules.condition_keys(a["requires"]), Rules.cause_link)
	var outer: String = Rules.cause_link
	Rules.cause_link = link
	Rules.apply(a["effects"])
	Rules.cause_link = outer
	Knowledge.chain_end(link, true)
	finished.emit(id, str(a["label"]))


## Прерванное действие не даёт последствий.
func interrupt() -> void:
	WorldState.busy_action = ""
	WorldState.busy_until = 0
