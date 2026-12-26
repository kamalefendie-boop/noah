extends Node
## Действия Ноя (раздел 11) и кнопки на месте (раздел 14).
## Действия из данных (actions.json) и встроенные: спрятаться, подслушивать, следить,
## бросить камень, подобрать вещь, тайник. На экране до пяти кнопок в ряд, без листания
## (решено автором 13 декабря 2026); тайник — одна кнопка, по ней выбирают, что положить или взять.

## Для интерфейса: действие закончено.
signal finished(id: String, label: String)
signal stone_landed

const MAX_BUTTONS: int = 5
## Кнопка «Тайник»: не команда мира, а выбор в интерфейсе (cache_choices — команды b:stash / b:unstash).
const CACHE_BUTTON: String = "b:cache"
## Насколько близко надо подойти: к человеку и к предмету — соседняя клетка.
const NEAR: int = 1
## Следить — держаться на таком расстоянии; кнопка «следить» — для тех, кто не дальше FOLLOW_PICK.
static var FOLLOW_DISTANCE: int  # data/tuning.json (аудит В5)
static var FOLLOW_PICK: int  # data/tuning.json (аудит В5)
static var STONE_RANGE: int  # data/tuning.json (аудит В5)
static var STONE_NOISE: int  # data/tuning.json (аудит В5)
## Прицел (только интерфейс): конус перед телом Ноя, куда можно бросить, в градусах
## (tuning.json → stone_cone, #359), и насколько Ной поворачивается за мышью в прицеле (stone_turn, #362).
static var STONE_CONE: int
static var STONE_TURN: int
## Коды данных, которые знает код (проверяются при загрузке, аудит 11.12, О1): вещь для «Бросить
## камень» (items.json) и смерть от проснувшегося, если у человека нет своей wake_kills (deaths.json).
const STONE_ITEM: String = "stone"
## «Ловкость рук» 1: действия с этими глаголами не шумят.
const SLEIGHT_QUIET: Array[String] = ["steal", "plant", "sabotage"]
const WAKE_KILLS_DEFAULT: String = "woke_and_killed"

## Цель-класс: кнопка «действие@цель»; доза в команде: «action:действие@цель#доза» (0–100).
const CLASS_SEP: String = "@"
const DOSE_SEP: String = "#"
## Подсказка на кнопке, когда подходящей строки hint нет (раздел 11, «Мысль Ноя о результате»).
const NO_HINT: String = "Посмотрим, что будет"
const SNEAK_HINT: String = "тихо, но дольше на виду"
## Исходы дозы по мере человека (npcs.json → tolerance; по умолчанию — items.json → dose.tolerance).
const DOSE_OUTCOMES: Array[String] = ["low", "right", "high", "lethal"]

## Код -> {id, base, verb, label, kind (npc/object/zone/self/serve), target, requires, effects,
## duration, noise, suspicious_to, lead, errand, chain_text, dose, hint}
var actions: Dictionary = {}
## Доза: вещь -> {tolerance: [в самый раз, много, слишком], effects: {кто: {исход: [последствия]}}}.
var _dose_effects: Dictionary = {}
## Клетки предметов окружения: код -> Vector2i; подписи.
var object_cells: Dictionary = {}
var object_labels: Dictionary = {}
## Пять действий — рычаги Ноя на лагерь (#440): подмешать, переложить (взять или подбросить),
## испортить, отвлечь, сказать. Одинаковые правила: подсказка с результатом и сроком; след — кто
## видел, тот знает, что это Ной (Relations.act «deed»; «сказать» — через разговоры и молву).
const LEVERS: Array[String] = ["mix", "move", "spoil", "distract", "say"]
## Шумные предметы и пологи (#440; objects.json): bump — на бегу рядом задел: шум такого радиуса;
## noise_on {состояние: радиус} — предмет пришёл в это состояние (уронили) — громкий шум, люди идут
## глянуть; closes — полог места (зона): закрыт — между тем, кто внутри, и тем, кто снаружи, не видно.
var object_bump: Dictionary = {}
var object_noise_on: Dictionary = {}
var object_closes: Dictionary = {}


func load_arc(errors: Array[String]) -> void:
	actions = {}
	object_cells = {}
	object_labels = {}
	_dose_effects = {}
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		var c: Array = od.get("cell", [0, 0])
		object_cells[str(od["id"])] = Vector2i(int(c[0]), int(c[1]))
		object_labels[str(od["id"])] = str(od.get("label", od["id"]))
	object_bump = {}
	object_noise_on = {}
	object_closes = {}
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		var id: String = str(od["id"])
		var states: Array = od.get("states", [])
		if od.has("bump"):
			object_bump[id] = maxi(1, int(od["bump"]))
		if od.has("noise_on"):
			var on: Dictionary = {}
			for st: Variant in (od["noise_on"] as Dictionary):
				if not states.has(str(st)):
					errors.append("objects.json: %s noise_on — нет состояния «%s»" % [id, st])
					continue
				on[str(st)] = int((od["noise_on"] as Dictionary)[st])
			object_noise_on[id] = on
		if od.has("closes"):
			if not ArcData.zones().has(str(od["closes"])):
				errors.append("objects.json: %s closes — нет зоны «%s»" % [id, od["closes"]])
			elif not states.has("closed"):
				errors.append("objects.json: %s closes — нужно состояние «closed»" % id)
			else:
				object_closes[id] = str(od["closes"])
	_load_doses(errors)
	var persons: Dictionary = ArcData.npcs()
	var zones: Dictionary = ArcData.zones()
	if not ArcData.items().has(STONE_ITEM):
		errors.append("items.json: нет вещи «%s» — её бросает встроенное «Бросить камень» (Actions.STONE_ITEM)" % STONE_ITEM)
	for code: String in ArcData.npc_codes():
		if not (persons[code] as Dictionary).has("wake_kills") and not ArcData.has_death_cause(WAKE_KILLS_DEFAULT):
			errors.append("deaths.json: нет причины «%s» — ею убивает недорезанный спящий без своей wake_kills (%s, Actions.WAKE_KILLS_DEFAULT)" % [WAKE_KILLS_DEFAULT, code])
			break
	for a: Variant in ArcData.actions():
		var ad: Dictionary = a
		var id: String = str(ad.get("id", ""))
		var where: String = "actions.json: %s" % id
		if id.is_empty() or actions.has(id) or id.contains(CLASS_SEP) or id.contains(DOSE_SEP):
			errors.append("actions.json: пустой, повторный или с «@»/«#» id «%s»" % id)
			continue
		var verb: String = str(ad.get("verb", ""))
		# Без глагола — действие на месте, которое не глагол (вылечить рану, поесть, лечь спать).
		if verb != "" and not Rules.VERBS.has(verb):
			errors.append("%s — нет такого глагола «%s»" % [where, verb])
			continue
		# Пять действий (решение автора 21.12.2026, #440; «4. Системы → Пять действий»): рычаг Ноя
		# на лагерь — один из LEVERS; у рычага обязательна подсказка с результатом и сроком.
		var lever: String = str(ad.get("lever", ""))
		if lever != "" and not LEVERS.has(lever):
			errors.append("%s — lever бывает %s" % [where, ", ".join(LEVERS)])
			continue
		if lever != "":
			var fallback: bool = false
			for h: Variant in ad.get("hint", []):
				fallback = fallback or ((h as Dictionary).get("if", []) as Array).is_empty()
			if not fallback:
				errors.append("%s — у рычага (lever) нужна подсказка hint без условия: что будет и когда" % where)
		if str(ad.get("deed", "")) != "" and not ArcData.deeds().has(str(ad["deed"])):
			errors.append("%s — deed: нет вида поступка «%s» (deeds.json)" % [where, ad["deed"]])
		var dose: String = str(ad.get("dose", ""))
		if dose != "" and not _dose_effects.has(dose):
			errors.append("%s — dose: у вещи «%s» нет dose в items.json" % [where, dose])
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
		var raw_target: String = str(ad.get("target", ""))
		if raw_target == "self":
			_add(ad, id, "self", "", "", errors)
			continue
		var target: PackedStringArray = raw_target.split(":")
		if target.size() != 2:
			errors.append("%s — цель «%s»: npc:/object:/zone:/serve: и код или *" % [where, raw_target])
			continue
		# Цель — класс и состояние (раздел 11): «npc:*», «object:*» (с target_kind), «serve:*»;
		# у каждой подходящей цели своя кнопка «действие@цель», «@» в условиях — эта цель.
		if target[1] == "*":
			var cands: Array[String] = _candidates(target[0], ad, where, errors)
			if cands.is_empty():
				continue
			for i: int in range(cands.size()):
				var errs: Array[String] = errors if i == 0 else ([] as Array[String])
				_add(ad, id + CLASS_SEP + cands[i], target[0], cands[i], id, errs)
			continue
		var ok: bool = (target[0] == "npc" and persons.has(target[1])) \
				or (target[0] == "object" and object_cells.has(target[1])) \
				or (target[0] == "zone" and zones.has(target[1]))
		if not ok:
			errors.append("%s — цель «%s»: npc:/object:/zone: и существующий код" % [where, raw_target])
			continue
		if dose != "" and target[0] == "zone":
			errors.append("%s — доза сыплется человеку (npc:), в общий котёл (object:) или в миску (serve:)" % where)
			continue
		_add(ad, id, target[0], target[1], "", errors)


## Кандидаты цели-класса: все люди (npc:*, serve:*) или предметы нужного вида (object:* + target_kind).
func _candidates(kind: String, ad: Dictionary, where: String, errors: Array[String]) -> Array[String]:
	var out: Array[String] = []
	match kind:
		"npc", "serve":
			out = ArcData.npc_codes()
		"object":
			var kinds: Array = ad.get("target_kind", []) if ad.get("target_kind") is Array else [ad.get("target_kind", "")]
			for o: Variant in ArcData.objects():
				var od: Dictionary = o
				if kinds.has(str(od.get("kind", ""))):
					out.append(str(od["id"]))
			out.sort()
			if out.is_empty():
				errors.append("%s — object:* — нет предметов вида %s (objects.json → kind)" % [where, kinds])
		_:
			errors.append("%s — класс цели только у npc:*, object:*, serve:*" % where)
	return out


## Одна запись действия. Для цели-класса «@» в условиях, последствиях и подсказках — код цели,
## «{name}» в подписи и звене цепочки — её имя.
func _add(ad: Dictionary, id: String, kind: String, target: String, base: String, errors: Array[String]) -> void:
	var where: String = "actions.json: %s" % id
	var label_name: String = ""
	if base != "":
		label_name = object_labels.get(target, target) if kind == "object" else ArcData.npc_name(target)
	var requires: Array = []
	for c: Variant in ad.get("target_if", []):
		requires.append(_sub(str(c), target))
	for c: Variant in ad.get("requires", []):
		requires.append(_sub(str(c), target))
	var effects: Array = []
	for e: Variant in ad.get("effects", []):
		effects.append(_sub(str(e), target))
	var hints: Array[Dictionary] = []
	for h: Variant in ad.get("hint", []):
		var hd: Dictionary = h
		var conds: Array = []
		for c: Variant in hd.get("if", []):
			conds.append(_sub(str(c), target))
		hints.append({"if": Rules.compile_conditions(conds, where + " hint", errors),
				"text": str(hd.get("text", "")).replace("{name}", label_name)})
	var label: String = str(ad.get("label", id)).replace("{name}", label_name)
	if base != "" and not str(ad.get("label", "")).contains("{name}"):
		label = "%s: %s" % [label, label_name]
	actions[id] = {
		"id": id,
		"base": base if base != "" else id,
		"verb": str(ad.get("verb", "")),
		"lever": str(ad.get("lever", "")),
		"label": label,
		"kind": kind,
		"target": target,
		"requires": Rules.compile_conditions(requires, where, errors),
		"effects": Rules.compile_effects(effects, where, errors),
		"duration": maxi(0, int(ad.get("duration", 1))) * Clock.STEPS_PER_MINUTE,
		"noise": int(ad.get("noise", 0)),
		"suspicious_to": ad.get("suspicious_to", []),
		"lead": str(ad.get("lead", "")),
		"errand": str(ad.get("errand", "")),
		# Текст звена цепочки в журнале (раздел 11); пусто — действие в цепочку не пишется.
		"chain_text": str(ad.get("chain_text", "")).replace("{name}", label_name),
		# Доза (концепт, «Навыки» → «Доза»): какую вещь сыплют; сколько — полоса игрока.
		"dose": str(ad.get("dose", "")),
		"hint": hints,
		"deed": str(ad.get("deed", "")),
	}


static func _sub(text: String, target: String) -> String:
	return text.replace("@", target) if target != "" else text


## Мысль Ноя на кнопке (только показ, читает Head): у облегчения — сколько оно снимет сейчас
## (Growth.relief_thought: близость, пакость, большая месть; «Зарезать спящего» — тоже месть).
func thought(id: String) -> String:
	if id.begins_with("b:stab:"):
		return Growth.relief_thought("revenge", id.substr(7))
	var a: Dictionary = actions.get(id, {})
	for e: Dictionary in a.get("effects", [] as Array[Dictionary]):
		match str(e["k"]):
			"closeness":
				return Growth.relief_thought("closeness", str(e["who"]))
			"spite":
				return Growth.relief_thought("spite", str(e["who"]))
			"kill":
				return Growth.relief_thought("revenge", str(e["who"]))
	return ""


func is_suspicious_to(id: String, who: String) -> bool:
	var a: Dictionary = actions.get(id, {})
	return not a.is_empty() and (a["suspicious_to"] as Array).has(who)


func label_of(id: String) -> String:
	if actions.has(id):
		return str(actions[id]["label"])
	return id


# --- что доступно здесь и сейчас -----------------------------------------

## Кнопки на месте: [{id, label}], не больше пяти — первые из available_all(). Листания нет:
## больше пяти — ошибка наполнения (лог сессии пишет buttons_over).
func available() -> Array[Dictionary]:
	var all: Array[Dictionary] = available_all()
	return all.slice(0, MAX_BUTTONS)


## Все действия, доступные здесь и сейчас, по порядку: зацепка, поручение, остальные,
## встроенные (спрятаться, следить, подобрать, тайник) — последними. На экране — первые пять;
## выполнить можно любое из них (повтор пути, бот), не только видимое.
func available_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WorldState.combat.is_empty() or WorldState.busy_action != "" or WorldState.arc_outcome != "":
		return out
	var ranked: Array = []
	for id: Variant in actions:
		var a: Dictionary = actions[id]
		if _can_do(a):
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


## Условия действия из данных здесь и сейчас: цель рядом (человек в мире, предмет, зона, раздача),
## requires (время, вещь в руках, факты…), «Холодные руки» не дают близости.
func _can_do(a: Dictionary) -> bool:
	return _near(a) and Rules.check(a["requires"]) \
			and not (Growth.has_scar("cold_hands") and _is_closeness(a))


func _near(a: Dictionary) -> bool:
	var cell: Vector2i = WorldState.noah_cell()
	match str(a["kind"]):
		"npc":
			var n: Dictionary = WorldState.npcs[a["target"]]
			return str(n["out"]) == "" and Grid.metres(cell, WorldState.person_cell(str(a["target"]))) <= NEAR
		"object":
			return Grid.metres(cell, object_cells[a["target"]]) <= NEAR
		"zone":
			return Rules.in_zone(cell, str(a["target"]))
		"self":
			return true
		"serve":
			# Раздача («Кухня» 3): идёт поручение с раздачей, Ной у его котла, человек в списке.
			var cur: Dictionary = Errands.current()
			if WorldState.errand.is_empty() or WorldState.errand["status"] != "active" \
					or not (cur.get("serves", []) as Array).has(a["target"]):
				return false
			var pot: String = str(cur.get("pot", ""))
			return object_cells.has(pot) and Grid.metres(cell, object_cells[pot]) <= NEAR \
					and str(WorldState.npcs[a["target"]]["out"]) == ""
	return false


func _builtin() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cell: Vector2i = WorldState.noah_cell()
	# Поручение, которое Ной уже делал, — на автомате (раздел 10); стоит рядом с делами поручения.
	if Errands.can_auto():
		out.append({"id": "b:auto", "label": "На автомате: " + str(Errands.current()["text"]), "rank": 1})
	for i: int in FallenState.of().bodies.size():
		if Combat.can_recover(i):
			var count: int = FallenState.of().bodies[i].knives.size()
			out.append({"id": "b:recover:%d" % i, "label": "Забрать нож" if count == 1 else "Забрать ножи ×%d" % count})
	var lying: Dictionary = {}  # одинаковые вещи на клетке — одна кнопка: иначе вытесняют другие дела (#573)
	for g: Variant in WorldState.ground:
		var e: Array = g
		# Некуда взять (руки или карманы заняты) — кнопки нет: иначе вещь падала бы обратно на землю.
		if int(e[0]) == cell.x and int(e[1]) == cell.y and WorldState.can_take(str(e[2])) \
				and not lying.has(str(e[2])):
			lying[str(e[2])] = true
			out.append({"id": "b:pick:" + str(e[2]), "label": "Подобрать: " + ArcData.item_name(str(e[2]))})
	if WorldState.hidden:
		out.append({"id": "b:unhide", "label": "Выйти из укрытия"})
	elif Perception.zone_flag(cell, "cover") != "":
		out.append({"id": "b:hide", "label": "Спрятаться"})
	# Кнопки «подслушивать» нет: стоит тихо — слышит дальше сам (Perception.listening; аудит 11.12, М6).
	if WorldState.follow != "":
		out.append({"id": "b:unfollow", "label": "Перестать следить"})
	else:
		var best: String = ""
		var best_d: int = FOLLOW_PICK + 1
		for code: String in ArcData.npc_codes():
			var d: int = Grid.metres(cell, WorldState.person_cell(code))
			if d < best_d and d > NEAR and str(WorldState.npcs[code]["out"]) == "" and Perception.can_see("noah", code):
				best = code
				best_d = d
		if best != "":
			out.append({"id": "b:follow:" + best, "label": "Следить: " + ArcData.npc_name(best)})
	# Зарезать спящего (раздел 5, «Обиды и месть»): удар по спящему — две раны, «добить
	# лежащего» — ещё одна; не хватило — проснётся и убьёт Ноя на месте.
	if int(WorldState.items["knives"]) > 0:
		for code: String in ArcData.npc_codes():
			var n: Dictionary = WorldState.npcs[code]
			if str(n["out"]) == "" and int((n["states"] as Dictionary)["awake"]) == 0 \
					and Grid.metres(cell, WorldState.person_cell(code)) <= 1:
				out.append({"id": "b:stab:" + code, "label": "Зарезать спящего: " + ArcData.npc_name(code)})
	# «Травы и раны» 3: по ранам понять, кто и чем убит (facts.json → wounds_of, wounds_if).
	if Head.skill_rank("herbs_wounds") >= 3:
		for code: String in ArcData.npc_codes():
			var n: Dictionary = WorldState.npcs[code]
			if str(n["out"]) == "dead" and Grid.metres(cell, WorldState.person_cell(code)) <= NEAR \
					and not Knowledge.wound_facts(code).is_empty():
				out.append({"id": "b:wounds:" + code, "label": "Осмотреть раны: " + ArcData.npc_name(code)})
	if WorldState.has_item(STONE_ITEM):
		out.append({"id": "b:stone", "label": "Бросить камень (отвлечь)"})
	# «Напасть» (раздел 15, «Бой затихает»): боец затихшего боя, которого Ной видит и достанет.
	for uid: String in Combat.attack_targets():
		out.append({"id": "b:attack:" + uid, "label": "Напасть: " + Combat.quiet_name(uid), "rank": 0})
	out.append_array(Catches.builtin_actions(cell))
	out.append_array(Gossip.builtin_actions(cell))  # подсунуть краденое (#279)
	out.append_array(Troubles.builtin_actions(cell))  # ответить на беду, которая пришла сама (#680)
	if not cache_choices().is_empty():
		out.append({"id": CACHE_BUTTON, "label": "Тайник"})
	return out


## Что можно сделать с тайником здесь: взять лежащее, положить из рук и карманов. Кнопка одна —
## «Тайник», выбор — в интерфейсе; команды прежние (b:unstash:<вещь>, b:stash:<вещь>).
func cache_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WorldState.combat.is_empty() or WorldState.busy_action != "" or WorldState.arc_outcome != "":
		return out
	var stash: String = Perception.zone_flag(WorldState.noah_cell(), "stash")
	if stash == "":
		return out
	for it: Variant in WorldState.stashes.get(stash, []):
		out.append({"id": "b:unstash:" + str(it), "label": "Взять из тайника: " + ArcData.item_name(str(it))})
	if str(WorldState.items["hands"]) != "":
		out.append({"id": "b:stash:" + str(WorldState.items["hands"]), "label": "Спрятать: " + ArcData.item_name(str(WorldState.items["hands"]))})
	for it: Variant in WorldState.items["pockets"]:
		out.append({"id": "b:stash:" + str(it), "label": "Спрятать: " + ArcData.item_name(str(it))})
	return out


# --- прицел камня (#357; решение автора 18.12) --------------------------------

## Бросок в клетку: action:b:stone:x;y. Без цели (action:b:stone) — по-старому, прямо по взгляду.
const STONE_AIM: String = "b:stone:"


## Код действия броска в клетку.
static func stone_id(target: Vector2i) -> String:
	return "%s%d;%d" % [STONE_AIM, target.x, target.y]


## Клетка из кода броска; не разобрать — DeathMark.NO_CELL.
static func stone_target(id: String) -> Vector2i:
	var raw: String = id.trim_prefix(STONE_AIM)
	var xy: PackedStringArray = raw.split(";")
	if xy.size() != 2 or not xy[0].is_valid_int() or not xy[1].is_valid_int():
		return DeathMark.NO_CELL
	return Vector2i(xy[0].to_int(), xy[1].to_int())


## Долетит ли камень (правило мира): не дальше STONE_RANGE, на проходимую клетку и по прямой без
## препятствий. Конус перед телом — правило прицела (stone_cells), тело — только показ (#362).
func stone_reach(target: Vector2i) -> bool:
	var from: Vector2i = WorldState.noah_cell()
	if target == from or Grid.metres(from, target) > STONE_RANGE or not Grid.is_walkable(target):
		return false
	return Perception.line_clear(from, target)


## Клетка в конусе прицела вокруг угла aim (рад, от оси x сетки к оси y). Только интерфейс.
static func in_stone_cone(off: Vector2i, aim: float) -> bool:
	if off == Vector2i.ZERO:
		return false
	return absf(angle_difference(aim, atan2(float(off.y), float(off.x)))) <= deg_to_rad(STONE_CONE * 0.5) + 0.001


## Куда долетит камень в прицеле с углом aim — по строкам, слева направо.
func stone_cells(aim: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var from: Vector2i = WorldState.noah_cell()
	for y: int in range(from.y - Grid.cells(STONE_RANGE), from.y + Grid.cells(STONE_RANGE) + 1):
		for x: int in range(from.x - Grid.cells(STONE_RANGE), from.x + Grid.cells(STONE_RANGE) + 1):
			var c: Vector2i = Vector2i(x, y)
			if in_stone_cone(c - from, aim) and stone_reach(c):
				out.append(c)
	return out


## Угол прицела: за мышью (want), но не дальше STONE_TURN от опоры base — куда смотрело тело (рад).
static func aim_angle(base: float, want: float) -> float:
	var turn: float = deg_to_rad(STONE_TURN)
	return base + clampf(angle_difference(base, want), -turn, turn)


## Куда упадёт камень при щелчке по клетке: сама клетка, если долетит, иначе ближайшая доступная;
## некуда — DeathMark.NO_CELL. Только для прицела: в команду уходит уже итоговая клетка.
func stone_landing(cell: Vector2i, cells: Array[Vector2i]) -> Vector2i:
	if cells.has(cell):
		return cell
	var best: Vector2i = DeathMark.NO_CELL
	var best_d: int = 0
	for c: Vector2i in cells:
		var d: int = (c - cell).length_squared()
		if best == DeathMark.NO_CELL or d < best_d:
			best = c
			best_d = d
	return best


## Доступно ли действие сейчас: кнопка на месте или выбор в тайнике (сама кнопка «Тайник» — нет).
func can_start(id: String) -> bool:
	if id == CACHE_BUTTON:
		return false
	var list: Array[Dictionary] = cache_choices() if id.begins_with("b:stash:") or id.begins_with("b:unstash:") \
			else available_all()
	for b: Dictionary in list:
		if b["id"] == id:
			return true
	return false


# --- выполнение -----------------------------------------------------------

## «Холодные руки»: к Ною больше не подходят — тихих моментов (последствие closeness) на месте нет.
static func _is_closeness(a: Dictionary) -> bool:
	for e: Variant in a["effects"]:
		if str((e as Dictionary).get("k", "")) == "closeness":
			return true
	return false


## Команда action:<код>[#доза]. Недоступное сейчас действие ничего не делает (вернёт false).
## Тихо или быстро (раздел 11): крадётся — действие вдвое дольше и без шума; иначе — duration
## и шум noise из данных. «Ловкость рук»: 1 — кража без звука, 2 — подбросить на ходу.
func start(cmd_id: String, s: int) -> bool:
	var id: String = cmd_id.get_slice(DOSE_SEP, 0)
	var amount: int = -1
	if cmd_id.contains(DOSE_SEP):
		var raw: String = cmd_id.get_slice(DOSE_SEP, 1)
		if not raw.is_valid_int():
			return false
		amount = clampi(raw.to_int(), 0, 100)
	if id.begins_with(STONE_AIM):
		var target: Vector2i = stone_target(id)
		if not can_start("b:stone") or not stone_reach(target):
			return false
	elif not can_start(id):
		return false
	if id.begins_with("b:"):
		_builtin_do(id.substr(2))
		return true
	var a: Dictionary = actions[id]
	if str(a["dose"]) != "" and amount < 0:
		amount = 0  # дозу не указали — «рука дрогнула, недосыпал»
	var verb: String = str(a["verb"])
	# «Ловкость рук» 2 «На ходу»: красть и подбрасывать, не останавливаясь — путь не сбрасывается.
	var on_the_move: bool = (verb == "steal" or verb == "plant") and Head.skill_rank("sleight") >= 2
	if not on_the_move:
		WorldState.path.clear()
		WorldState.follow = ""
	WorldState.hidden = false  # делать что-то и прятаться одновременно нельзя
	var noise: int = 0 if WorldState.sneak or on_the_move else int(a["noise"])
	if SLEIGHT_QUIET.has(verb) and Head.skill_rank("sleight") >= 1:
		noise = 0  # «Ловкость рук» 1 «Тихие руки»: кража, подкладывание и порча — без звука
	Perception.make_noise(WorldState.noah_cell(), noise, false, true)
	WorldState.busy_arg = amount if str(a["dose"]) != "" else -1
	var duration: int = int(a["duration"]) * (2 if WorldState.sneak else 1)
	if duration == 0 or on_the_move:
		_finish(id)
		return true
	WorldState.busy_action = id
	WorldState.busy_until = s + duration
	Trace.write("action_started", [s])
	return true


func _builtin_do(what: String) -> void:
	var parts: PackedStringArray = what.split(":", true, 1)
	var arg: String = parts[1] if parts.size() > 1 else ""
	var cell: Vector2i = WorldState.noah_cell()
	match parts[0]:
		"recover":
			if arg.is_valid_int():
				Combat.recover_knives(arg.to_int())
		"hide":
			WorldState.path.clear()
			WorldState.hidden = true
		"unhide":
			WorldState.hidden = false
		"follow":
			WorldState.follow = arg
		"unfollow":
			WorldState.follow = ""
		"stone":
			WorldState.take_item(STONE_ITEM)
			var target: Vector2i = cell
			if arg != "":
				target = stone_target(STONE_AIM + arg)  # прицел (#357): клетка уже проверена в start
				WorldState.noah_dir = Rules.dir_towards(cell, target)  # бросил — смотрит туда (#362)
			else:
				# Старая команда без цели (записи до #357, бот): прямо по взгляду до препятствия.
				var dir: Vector2i = WorldState.DIRS[WorldState.noah_dir]
				for i: int in range(Grid.cells(STONE_RANGE)):
					var nxt: Vector2i = target + dir
					if not Grid.is_walkable(nxt):
						break
					target = nxt
			WorldState.ground.append([target.x, target.y, STONE_ITEM])
			stone_landed.emit()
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
			Rescues.note_acted(arg)
			_stab_sleeper(arg)
		"attack":
			Combat.attack(arg)
		"pay":
			Rescues.note_acted(arg)
			Catches.pay(arg)
		"bribe":
			Rescues.note_acted(arg)
			Catches.bribe(arg)
		"frame":
			Rescues.note_acted(arg)
			Gossip.frame(arg)
		"trouble":
			Troubles.answer(arg)
		"auto":
			Errands.start_auto()
		"wounds":
			for f: String in Knowledge.wound_facts(arg):
				Knowledge.learn(f)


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
	DeathMark.mark(str(nd.get("wake_kills", WAKE_KILLS_DEFAULT)), WorldState.person_cell(code), code)


## Действие дошло до конца. Перед завершением его условия проверяются заново (решение автора,
## аудит 11 декабря 2026, К2): цель ушла, время вышло, вещи нет в руках — сорвалось без последствий.
func on_step(s: int) -> void:
	if WorldState.busy_action != "" and s >= WorldState.busy_until:
		var id: String = WorldState.busy_action
		if actions.has(id) and _can_do(actions[id]):
			_finish(id)
		else:
			interrupt()


func _finish(id: String) -> void:
	var amount: int = maxi(0, WorldState.busy_arg)
	WorldState.busy_action = ""
	WorldState.busy_until = 0
	WorldState.busy_arg = -1
	var a: Dictionary = actions[id]
	# Звено цепочки: действие Ноя (он его видел — сам делал).
	var link: String = Knowledge.chain_begin("a:" + id, Rules.condition_keys(a["requires"]), Rules.cause_link)
	var outer: String = Rules.cause_link
	Rules.cause_link = link
	if ["npc", "serve"].has(str(a["kind"])):
		Rescues.note_acted(str(a["target"]))  # Ной действовал на человека — журнал Отклика (#141)
	var lit: Array[bool] = Senses.object_lights_lit()
	var was: Dictionary = WorldState.objects.duplicate()
	Rules.apply(a["effects"])
	Perception.lights_changed(lit, WorldState.step)  # погасил огонь — кто видел, идёт глянуть (#440)
	_object_noises(was)
	if str(a["dose"]) != "":
		_pour(a, amount)
	Rules.cause_link = outer
	Knowledge.chain_end(link, true)
	# Отношения (#125): кража и поступок с пометкой — сдвиг у тех, кто видел.
	if str(a["verb"]) == "steal":
		Relations.act("theft", str(a["target"]) if str(a["kind"]) == "npc" else "", [], _got(a["effects"]))
	if str(a["deed"]) != "" or (str(a["lever"]) != "" and str(a["lever"]) != "say" and str(a["verb"]) != "steal"):
		Relations.act("deed")  # след рычага: кто видел — знает, что это Ной (кража — своим поступком выше)
	if str(a["deed"]) != "" and not RunState.building and not RunState.simulating:
		Head.note_deed(str(a["deed"]))
	finished.emit(id, str(a["label"]))


## Что Ной взял этим действием — код вещи или пусто (кража, #612).
static func _got(effects: Array[Dictionary]) -> String:
	for e: Dictionary in effects:
		if str(e["k"]) == "item_give":
			return str(e["name"])
	return ""


## Предмет пришёл в шумное состояние (objects.json → noise_on: уронил посуду) — громкий шум, люди идут
## глянуть, как на камень (#440). По коду предмета.
func _object_noises(was: Dictionary) -> void:
	var ids: Array = object_noise_on.keys()
	ids.sort()
	for id: Variant in ids:
		var now: String = str(WorldState.objects.get(id, ""))
		var on: Dictionary = object_noise_on[id]
		if now != str(was.get(id, "")) and on.has(now):
			Perception.make_noise(object_cells[id], int(on[now]), true, true)


## Прерванное действие не даёт последствий.
func interrupt() -> void:
	WorldState.busy_action = ""
	WorldState.busy_until = 0
	WorldState.busy_arg = -1


# --- доза и переносимость (концепт, «Навыки» → «Доза»; раздел 11, «Переносимость») ----------

## items.json → dose у вещи: tolerance (мера по умолчанию: в самый раз, много, слишком много — на
## шкале 0–100), low / right / high / lethal (что бывает с человеком; «@» — он), noticed (вкус
## выдал: без «Кухни» 1). Последствия собираются на каждого человека один раз при загрузке.
func _load_doses(errors: Array[String]) -> void:
	var items: Dictionary = ArcData.items()
	var codes: Array[String] = ArcData.npc_codes()
	for it: Variant in items:
		var dd: Variant = (items[it] as Dictionary).get("dose")
		if dd == null:
			continue
		var d: Dictionary = dd
		var where: String = "items.json: %s.dose" % it
		var tol: Array = _tolerance_list(d.get("tolerance", []), where, errors)
		var per: Dictionary = {}
		for i: int in range(codes.size()):
			var errs: Array[String] = errors if i == 0 else ([] as Array[String])
			var out: Dictionary = {}
			var keys: Array[String] = DOSE_OUTCOMES.duplicate()
			keys.append("noticed")
			for key: String in keys:
				var list: Array = []
				for e: Variant in d.get(key, []):
					list.append(str(e).replace("@", codes[i]))
				out[key] = Rules.compile_effects(list, "%s.%s" % [where, key], errs)
			per[codes[i]] = out
		_dose_effects[str(it)] = {"tolerance": tol, "effects": per}
	for code: String in codes:
		var t: Dictionary = ArcData.npcs()[code].get("tolerance", {})
		for it: Variant in t:
			var where: String = "npcs.json: %s.tolerance.%s" % [code, it]
			if str(it) == "wine":
				if not t[it] is Array or (t[it] as Array).size() != 2:
					errors.append("%s — нужно [порций до пьян, порций до в стельку]" % where)
			elif not _dose_effects.has(str(it)):
				errors.append("%s — у вещи нет dose в items.json" % where)
			else:
				_tolerance_list(t[it], where, errors)


static func _tolerance_list(v: Variant, where: String, errors: Array[String]) -> Array:
	var out: Array = []
	if v is Array and (v as Array).size() == 3:
		for x: Variant in v:
			out.append(int(x))
	if out.size() != 3 or not (out[0] < out[1] and out[1] < out[2]):
		errors.append("%s — tolerance: три растущих числа 0–100 (в самый раз, много, слишком много)" % where)
		return [35, 65, 90]
	return out


## Мера человека для вещи: [в самый раз, много, слишком много] на шкале 0–100.
func tolerance(who: String, item: String) -> Array:
	var t: Dictionary = ArcData.npcs().get(who, {}).get("tolerance", {})
	if t.has(item):
		return _tolerance_list(t[item], "", [] as Array[String])
	return _dose_effects.get(item, {}).get("tolerance", [35, 65, 90])


## Какую вещь сыплет действие (пусто — это не доза).
func dose_of(id: String) -> String:
	return str(actions.get(id.get_slice(DOSE_SEP, 0), {}).get("dose", ""))


## Деления на шкале для полосы: видны с «Травами и ранами» 2 и только когда сыплют одному
## человеку (кружка, миска). Пусто — делений нет: Ной не знает меры.
func dose_marks(id: String) -> Array:
	var a: Dictionary = actions.get(id.get_slice(DOSE_SEP, 0), {})
	if a.is_empty() or str(a["dose"]) == "" or Head.skill_rank("herbs_wounds") < 2 \
			or not ["npc", "serve"].has(str(a["kind"])):
		return []
	return tolerance(str(a["target"]), str(a["dose"]))


## Сыпанул: человеку — сразу (вкус выдаёт без «Кухни» 1); в общий котёл или бочку — копится
## в предмете; в миску раздачи — копится у человека до раздачи.
func _pour(a: Dictionary, amount: int) -> void:
	var item: String = str(a["dose"])
	var target: String = str(a["target"])
	match str(a["kind"]):
		"npc":
			# «Пьёт» (#440): подмешанное в питьё выпьет и не заметит.
			apply_dose(target, item, amount, Head.skill_rank("cooking") < 1 and not Faces.has_trait(target, "drinks"))
		"object":
			_add_dose(WorldState.vessel_doses, target, item, amount)
		"serve":
			_add_dose(WorldState.bowls, target, item, amount)


static func _add_dose(table: Dictionary, key: String, item: String, amount: int) -> void:
	if not table.has(key):
		table[key] = {}
	(table[key] as Dictionary)[item] = int((table[key] as Dictionary).get(item, 0)) + amount


## Доза дошла до человека: копится в нём (две щепоти — как одна большая), исход — по его мере.
## Ничего не сыпал (доза 0, «рука дрогнула») — ничего и не дошло: ни исхода, ни вкуса (аудит 11.12, К6).
func apply_dose(who: String, item: String, amount: int, noticed: bool) -> void:
	if amount <= 0:
		return
	var n: Dictionary = WorldState.npcs[who]
	if str(n["out"]) != "" or not _dose_effects.has(item):
		return
	var doses: Dictionary = n["doses"]
	doses[item] = int(doses.get(item, 0)) + amount
	var total: int = int(doses[item])
	var tol: Array = tolerance(who, item)
	var outcome: String = "low"
	for i: int in range(3):
		if total >= int(tol[i]):
			outcome = DOSE_OUTCOMES[i + 1]
	var fx: Dictionary = (_dose_effects[item]["effects"] as Dictionary)[who]
	if noticed:
		Rules.apply(fx["noticed"])
	Rules.apply(fx[outcome])


## Исход дозы этой вещи у человека сейчас (по сумме доз): low / right / high / lethal, "" — не давали.
## Читает бой: доза из мирной фазы доходит до боя (items.json → dose → combat).
func dose_tier(who: String, item: String) -> String:
	if not WorldState.npcs.has(who) or not _dose_effects.has(item):
		return ""
	var total: int = int((WorldState.npcs[who]["doses"] as Dictionary).get(item, 0))
	if total <= 0:
		return ""
	var tol: Array = tolerance(who, item)
	var outcome: String = "low"
	for i: int in range(3):
		if total >= int(tol[i]):
			outcome = DOSE_OUTCOMES[i + 1]
	return outcome


## Последствие drink_from:кто,предмет — поел или выпил из общего котла (бочки).
func drink_from(who: String, vessel: String) -> void:
	var d: Dictionary = WorldState.vessel_doses.get(vessel, {})
	var items: Array = d.keys()
	items.sort()
	for it: Variant in items:
		apply_dose(who, str(it), int(d[it]), false)


## Раздача ужина сделана (Errands, поручение с serves): каждому — из котла и его миску.
## Котёл и миски после раздачи пусты.
func serve(errand: Dictionary) -> void:
	var pot: String = str(errand.get("pot", ""))
	var who_list: Array = (errand.get("serves", []) as Array).duplicate()
	who_list.sort()
	for w: Variant in who_list:
		var who: String = str(w)
		if pot != "":
			drink_from(who, pot)
		var bowl: Dictionary = WorldState.bowls.get(who, {})
		var items: Array = bowl.keys()
		items.sort()
		for it: Variant in items:
			apply_dose(who, str(it), int(bowl[it]), false)
	if pot != "":
		WorldState.vessel_doses.erase(pot)
	WorldState.bowls.clear()


## Последствие wine:кто — порция вина; пьянеет по своей мере (npcs.json → tolerance.wine:
## сколько порций до «пьян» и до «в стельку»; по умолчанию 1 и 2).
func add_wine(who: String) -> void:
	var n: Dictionary = WorldState.npcs[who]
	var doses: Dictionary = n["doses"]
	doses["wine"] = int(doses.get("wine", 0)) + 1
	var steps: Array = ArcData.npcs().get(who, {}).get("tolerance", {}).get("wine", [1, 2])
	var level: int = 0
	for i: int in range(2):
		if int(doses["wine"]) >= int(steps[i]):
			level = i + 1
	var states: Dictionary = n["states"]
	states["drunk"] = maxi(int(states["drunk"]), level)


# --- мысль Ноя о результате (раздел 11) --------------------------------------------------

## Подсказка на кнопке при наведении: первая строка hint с выполненными условиями (Ной
## предсказывает только то, что уже видел), иначе «Посмотрим, что будет». Только показ.
## Какие из пяти рычагов есть у цели («object:<код>», «zone:<код>», «npc:<код>»), по порядку LEVERS —
## для значка у предмета издалека (показ, #442). Есть ли кнопка сейчас, не проверяется.
func levers_on(target: String) -> Array[String]:
	var kind: String = target.get_slice(":", 0)
	var code: String = target.get_slice(":", 1)
	var found: Dictionary = {}
	for a: Dictionary in actions.values():
		var k: String = "npc" if str(a["kind"]) == "serve" else str(a["kind"])
		if k == kind and str(a["target"]) == code and str(a["lever"]) != "":
			found[str(a["lever"])] = true
	var out: Array[String] = []
	for l: String in LEVERS:
		if found.has(l):
			out.append(l)
	return out


## Какой из пяти рычагов (LEVERS) это действие, или "" — для значка на кнопке (показ).
func lever_of(id: String) -> String:
	return str(actions.get(id.get_slice(DOSE_SEP, 0), {}).get("lever", ""))


func hint(id: String) -> String:
	if id.begins_with("b:frame:"):
		var who: String = id.substr(8)
		var use: String = Faces.lever_use(who, "move")
		return use if use != "" else NO_HINT
	var a: Dictionary = actions.get(id.get_slice(DOSE_SEP, 0), {})
	var text: String = NO_HINT
	for h: Dictionary in a.get("hint", [] as Array[Dictionary]):
		if Rules.check(h["if"]):
			text = str(h["text"])
			break
	# Узнанная черта цели говорит, как сработает именно на нём (#440).
	if str(a.get("lever", "")) != "" and ["npc", "serve"].has(str(a.get("kind", ""))):
		var trait_use: String = Faces.lever_use(str(a["target"]), str(a["lever"]))
		if trait_use != "":
			text = trait_use + "\n" + text
	if WorldState.sneak and int(a.get("duration", 0)) > 0:
		text += "\n" + SNEAK_HINT
	return text
