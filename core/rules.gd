class_name Rules
extends RefCounted
## Язык условий и последствий (раздел 7 спецификации). Один формат для распорядков,
## событий, реакций, действий и диалогов.
##
## Строки из данных разбираются один раз при загрузке (compile_*) в словари.
## Опечатка — несуществующий флаг, человек, зона, событие — ошибка при загрузке,
## а не молчаливое «ложь». Проверка и применение — check() / apply()
## (снаружи их зовут как World.check() / World.apply()).

## «near:a,b» — двое в пределах стольких клеток (по Чебышёву: диагональ = 1).
const NEAR_CELLS: int = 3

## Состояния людей (раздел 12): форма — в StateSchema (нижний слой).
const STATES: Dictionary = StateSchema.NPC_STATES

## Виды, которые есть в языке, но появятся на следующих шагах.
const LATER_CONDITIONS: Dictionary = {}
const LATER_EFFECTS: Dictionary = {}
## Все глаголы Ноя (раздел 11 и 14). errand и talk открыты всегда.
const VERBS: Array[String] = ["errand", "talk", "hide", "eavesdrop", "follow", "fight", "knives",
		"steal", "plant", "sabotage", "distract", "use_item"]
## Части дня (раздел 6): условие «daypart:night».
const DAYPARTS: Array[String] = ["morning", "noon", "evening", "night", "deep_night"]
const OPS: Array[String] = [">=", "<=", "==", "!=", ">", "<"]

static var _ctx: Dictionary = {}
## Реестр слов, которые выполняют системы мира (раздел 3 «Слои», шаг 3, #152): вид -> функция.
## Разбор и проверка по данным — здесь; выполнение — у систем (RuleWords.register).
static var _checks: Dictionary = {}
static var _effects: Dictionary = {}
## Слова, у которых обязан быть исполнитель в реестре (проверяет test_rule_words).
const SYSTEM_CHECKS: Array[String] = ["grudge", "stage", "relief", "hungry", "sleepy", "exhausted", "asleep",
		"wounded", "knows", "heard", "trust", "fear", "seen", "role", "alive", "unrest", "order", "plan"]
const SYSTEM_EFFECTS: Array[String] = ["learn", "start_combat", "start_brawl", "noise", "grudge", "spite",
		"closeness", "kill", "event", "event_in", "wound", "item_drop", "wake", "wine", "caught", "away",
		"drink_from", "eat", "sleep", "arc_end", "rumor", "cure", "trust", "fear", "role"]


static func register_check(kind: String, test: Callable) -> void:
	_checks[kind] = test


static func register_effect(kind: String, act: Callable) -> void:
	_effects[kind] = act


static func has_check(kind: String) -> bool:
	return (_checks.get(kind, Callable()) as Callable).is_valid()


static func has_effect(kind: String) -> bool:
	return (_effects.get(kind, Callable()) as Callable).is_valid()


## Сравнение для слов систем (stage>=… и подобные).
static func compare(a: Variant, op: String, b: Variant) -> bool:
	return _compare(a, op, b)
## Цепочки (раздел 11): звено, чьи последствия сейчас применяются (Knowledge.chain_begin).
## Пусто — последствия ничьи (поимка, бой, отладка): причину они не пишут.
static var cause_link: String = ""


static func clear_cache() -> void:
	_ctx = {}


## Коды, которые существуют в данных арки: люди, зоны, флаги, счётчики, события, смерти.
static func ctx() -> Dictionary:
	if _ctx.is_empty():
		var events: Dictionary = {}
		for e: Variant in ArcData.events():
			events[str((e as Dictionary).get("id", ""))] = true
		var persons: Dictionary = {"noah": true}
		for code: String in ArcData.npc_codes():
			persons[code] = true
		var counters: Dictionary = {"witchcraft": true}
		for c: Variant in ArcData.declared_counters():
			counters[str(c)] = true
		var zones: Dictionary = ArcData.zones()
		var zone_rects: Dictionary = {}
		for z: Variant in zones:
			var r: Array = (zones[z] as Dictionary).get("rect", [0, 0, 0, 0])
			zone_rects[str(z)] = Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
		var facts: Dictionary = {}
		var guesses: Dictionary = {}
		for f: Variant in ArcData.facts():
			facts[str((f as Dictionary)["id"])] = true
		for d: Variant in ArcData.deductions():
			facts[str((d as Dictionary)["id"])] = true
			guesses[str((d as Dictionary)["id"])] = true
		var objects: Dictionary = {}
		for o: Variant in ArcData.objects():
			objects[str((o as Dictionary)["id"])] = (o as Dictionary).get("states", [])
		var variants: Dictionary = {}
		for v: Variant in ArcData.variants():
			variants[str(v)] = (ArcData.variants()[v] as Dictionary).get("options", [])
		var stage_ids: Dictionary = {}
		var stage_list: Array = ArcData.stress_data().get("stages", [])
		for i: int in range(stage_list.size()):
			stage_ids[str((stage_list[i] as Dictionary)["id"])] = i
		_ctx = {
			"persons": persons,
			"out_reasons": ArcData.out_reasons(),
			"variants": variants,
			"stages": stage_ids,
			"outcomes": ArcData.outcomes(),
			"deeds": ArcData.deeds(),
			"zones": zones,
			"zone_rects": zone_rects,
			"facts": facts,
			"guesses": guesses,
			"items": ArcData.items(),
			"skills": ArcData.skills(),
			"objects": objects,
			"flags": ArcData.declared_flags(),
			"counters": counters,
			"events": events,
			"deaths": ArcData.death_causes(),
		}
	return _ctx


## Расстояние по Чебышёву (диагональ = 1 клетка).
static func dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Номер направления (WorldState.DIRS) от одной клетки к другой: ближайшее из восьми, в целых
## числах (граница — 5/12 ≈ tg 22,6°): почти горизонтальное смещение — по горизонтали, почти
## вертикальное — по вертикали, остальное — диагональ. Та же клетка — 2 (вниз), как раньше.
static func dir_towards(from: Vector2i, to: Vector2i) -> int:
	var dx: int = to.x - from.x
	var dy: int = to.y - from.y
	if dx == 0 and dy == 0:
		return 2
	var sx: int = signi(dx)
	var sy: int = signi(dy)
	if 12 * absi(dy) < 5 * absi(dx):
		sy = 0
	elif 12 * absi(dx) < 5 * absi(dy):
		sx = 0
	return WorldState.DIRS.find(Vector2i(sx, sy))


static func default_states() -> Dictionary:
	return StateSchema.default_states()


# --- разбор ---------------------------------------------------------------

static func compile_conditions(list: Variant, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if list == null:
		return out
	if not list is Array:
		errors.append("%s: условия должны быть списком строк" % where)
		return out
	for item: Variant in (list as Array):
		var c: Dictionary = compile_condition(str(item), where, errors)
		if not c.is_empty():
			out.append(c)
	return out


## Условия, которые читают голову Ноя (Head, Development), а не мир.
const HEAD_KINDS: Array[String] = ["fact", "skill", "grudge", "stage", "cracked", "death", "deed", "relief",
		"lives", "cruelty", "legacy", "gift", "knows", "heard"]


## Условия мира (события, распорядки, зоны, свет): от головы Ноя они не зависят — снимки точек
## собираются с пустой головой, а «Повторить путь» сверяет мир; условие головы здесь — ошибка данных
## (аудит 11.12, Д5). Вариант мира (variant:) можно: снимки собираются на каждый набор вариантов.
static func compile_world_conditions(list: Variant, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = compile_conditions(list, where, errors)
	var found: Array[String] = []
	_head_kinds(out, found)
	for k: String in found:
		var text: String = "%s: условие «%s» читает голову Ноя — мир (события, распорядки, зоны) от головы не зависит, снимки собираются с пустой головой" % [where, k]
		# Наследие и память дара внутри арки не меняются, а спецификация подключает наследие условиями
		# мира следующей арки (раздел 5); цепочка арок заморожена до второй арки — пока предупреждение.
		if ARC_CONSTANT_HEAD_KINDS.has(k):
			push_warning(text + " (наследие и память дара — постоянны в арке; снимки их пока не учитывают)")
		else:
			errors.append(text)
	return out


## Условия головы, которые внутри арки не меняются (наследие прошлых арок, память дара).
const ARC_CONSTANT_HEAD_KINDS: Array[String] = ["legacy", "gift"]


static func _head_kinds(conds: Array, found: Array[String]) -> void:
	for c: Variant in conds:
		var cd: Dictionary = c
		var k: String = str(cd["k"])
		if HEAD_KINDS.has(k) and not found.has(k):
			found.append(k)
		if cd.has("list"):
			_head_kinds(cd["list"], found)


static func compile_effects(list: Variant, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if list == null:
		return out
	if not list is Array:
		errors.append("%s: последствия должны быть списком строк" % where)
		return out
	var dies: bool = false
	var learns: bool = false
	for item: Variant in (list as Array):
		var e: Dictionary = compile_effect(str(item), where, errors)
		if not e.is_empty():
			out.append(e)
			dies = dies or str(e["k"]) == "die"
			learns = learns or str(e["k"]) == "learn"
	# Сам момент смерти фактов не даёт (раздел 5, «Смерть», п. 4): знание — только из жизни до неё.
	if dies and learns:
		errors.append("%s: смерть не даёт фактов — learn: и die: в одном списке нельзя" % where)
	return out


static func compile_condition(text: String, where: String, errors: Array[String]) -> Dictionary:
	var src: String = text.strip_edges()
	var neg: bool = src.begins_with("!")
	if neg:
		src = src.substr(1)
	var at: String = "%s: «%s»" % [where, text]
	var bare: Dictionary = _compile_bare(src, at, errors)
	if bare.has("k"):
		bare["neg"] = neg
		return bare
	if bare.has("error"):
		return {}
	var parts: PackedStringArray = src.split(":", true, 1)
	var kind: String = parts[0]
	var arg: String = parts[1] if parts.size() > 1 else ""
	if LATER_CONDITIONS.has(kind):
		errors.append("%s — условие «%s» появится на шаге %d" % [at, kind, LATER_CONDITIONS[kind]])
		return {}
	var c: Dictionary = _compile_condition_kind(kind, arg, at, errors)
	if not c.is_empty():
		c["neg"] = neg
	return c


## Условия без двоеточия: «cracked», «stage>=nightmares», «lives>=10».
## Пусто — это не такое условие; {"error": true} — такое, но с ошибкой.
static func _compile_bare(src: String, at: String, errors: Array[String]) -> Dictionary:
	if src == "cracked":
		return {"k": "cracked"}
	if src == "poisoned":
		return {"k": "poisoned"}
	# Ной застыл после возврата (WorldState.noah_frozen_until): люди рядом реагируют.
	if src == "frozen":
		return {"k": "frozen"}
	# Тело Ноя (раздел 12): голоден; сонный (или хуже); валится с ног; спит; есть незалеченная рана.
	if ["hungry", "sleepy", "exhausted", "asleep", "wounded"].has(src):
		return {"k": src}
	var m: RegExMatch = RegEx.create_from_string("^(stage|lives|cruelty|alive)(>=|<=|==|!=|>|<)(.+)$").search(src)
	if m == null:
		return {}
	var what: String = m.get_string(1)
	var op: String = m.get_string(2)
	var rhs: String = m.get_string(3)
	if what == "lives" or what == "cruelty" or what == "alive":
		if not rhs.is_valid_int():
			errors.append("%s — нужно «%s>=число»" % [at, what])
			return {"error": true}
		return {"k": what, "op": op, "value": rhs.to_int()}
	if not (ctx()["stages"] as Dictionary).has(rhs):
		errors.append("%s — нет такой стадии стресса: «%s» (stress.json)" % [at, rhs])
		return {"error": true}
	return {"k": "stage", "op": op, "value": int(ctx()["stages"][rhs])}


## «a|b|c» — список условий для any и atleast.
static func _compile_list(arg: String, at: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: String in arg.split("|"):
		if part.strip_edges().is_empty():
			errors.append("%s — пустое условие в списке через «|»" % at)
			return []
		var c: Dictionary = compile_condition(part, at, errors)
		if c.is_empty():
			return []
		out.append(c)
	return out


static func _compile_condition_kind(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	match kind:
		"any":
			var items: Array[Dictionary] = _compile_list(arg, at, errors)
			if items.size() < 2:
				if not items.is_empty():
					errors.append("%s — в «any» нужно хотя бы два условия через «|»" % at)
				return {}
			return {"k": "any", "list": items}
		"atleast":
			var p: PackedStringArray = arg.split(":", true, 1)
			if p.size() != 2 or not p[0].is_valid_int() or p[0].to_int() < 1:
				errors.append("%s — нужно «atleast:N:a|b|c»" % at)
				return {}
			var items: Array[Dictionary] = _compile_list(p[1], at, errors)
			if items.is_empty():
				return {}
			if p[0].to_int() > items.size():
				errors.append("%s — нужно %d условий, а в списке %d" % [at, p[0].to_int(), items.size()])
				return {}
			return {"k": "atleast", "n": p[0].to_int(), "list": items}
		"out":
			# out:кто — выбыл по любой причине; out:кто==причина / !=причина
			var cmp: Dictionary = _split_compare(arg)
			var who: String = arg if cmp.is_empty() else str(cmp["lhs"])
			if not _known(who, "persons", at, "человека", errors):
				return {}
			if who == "noah":
				errors.append("%s — Ной не «выбывает»: для него есть die:" % at)
				return {}
			if cmp.is_empty():
				return {"k": "out", "who": who, "op": "!=", "value": ""}
			if (cmp["op"] != "==" and cmp["op"] != "!=") or not (ctx()["out_reasons"] as Dictionary).has(cmp["rhs"]):
				errors.append("%s — нужно «out:кто==причина», причина из flags.json → out_reasons" % at)
				return {}
			return {"k": "out", "who": who, "op": cmp["op"], "value": cmp["rhs"]}
		"variant":
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty() or (cmp["op"] != "==" and cmp["op"] != "!="):
				errors.append("%s — нужно «variant:переменная==вариант»" % at)
				return {}
			if not _known(str(cmp["lhs"]), "variants", at, "переменной (variants.json)", errors):
				return {}
			if not (ctx()["variants"][cmp["lhs"]] as Array).has(cmp["rhs"]):
				errors.append("%s — у «%s» нет варианта «%s»" % [at, cmp["lhs"], cmp["rhs"]])
				return {}
			return {"k": "variant", "name": cmp["lhs"], "op": cmp["op"], "value": cmp["rhs"]}
		"legacy", "gift":
			var p: PackedStringArray = arg.split(":", true, 1)
			if p.size() != 2 or p[1].is_empty():
				errors.append("%s — нужно «%s:арка:что», например «%s:arc1:outcome=averted»" % [at, kind, kind])
				return {}
			if not ArcData.has_arc(p[0]):
				errors.append("%s — нет такой арки «%s» в data/arcs.json" % [at, p[0]])
				return {}
			if kind == "legacy" and not ArcData.arc_before_current(p[0]):
				errors.append("%s — наследие можно брать только у арок раньше текущей" % at)
				return {}
			if p[0] == ArcData.arc_id() and p[1].begins_with("outcome="):
				if not (ctx()["outcomes"] as Dictionary).has(p[1].trim_prefix("outcome=")):
					errors.append("%s — нет такого исхода в outcomes.json" % at)
					return {}
			return {"k": kind, "entry": "%s:%s" % [p[0], p[1]]}
		"flag":
			if not _known(arg, "flags", at, "флага", errors):
				return {}
			return {"k": "flag", "name": arg}
		"fact", "learned":
			if not _known(arg, "facts", at, "факта", errors):
				return {}
			# Догадка лежит только в голове (Knowledge._deduce), в мире её нет: learned: всегда ложно.
			if kind == "learned" and (ctx()["guesses"] as Dictionary).has(arg):
				errors.append("%s — «%s» — догадка, в мире её нет: learned: только для фактов, для догадки — fact:" % [at, arg])
				return {}
			return {"k": kind, "name": arg}
		"item":
			if not _known(arg, "items", at, "вещи", errors):
				return {}
			return {"k": "item", "name": arg}
		"grudge":
			# grudge:кто — у Ноя есть обида на человека (любая); grudge:кто=mortal / =petty — такая.
			var gp: PackedStringArray = arg.split("=")
			if not _known(gp[0], "persons", at, "человека", errors):
				return {}
			if gp.size() > 1 and not ["mortal", "petty"].has(gp[1]):
				errors.append("%s — обида бывает mortal или petty" % at)
				return {}
			return {"k": "grudge", "who": gp[0], "kind": gp[1] if gp.size() > 1 else ""}
		"deed":
			# deed:вид — Ной хоть раз сделал поступок этого вида (Head.deeds; раздел 5, «Поступки»).
			if not _known(arg, "deeds", at, "вида поступка (deeds.json)", errors):
				return {}
			return {"k": "deed", "name": arg}
		"relief":
			# relief:вид — в этой арке было облегчение этого вида; relief:a,b — сначала a, потом b
			# («грелся у людей — и зарезал»: relief:closeness,revenge). Виды — StateSchema.RELIEF_KINDS.
			var kinds: PackedStringArray = arg.split(",")
			for k: String in kinds:
				if not StateSchema.RELIEF_KINDS.has(k):
					errors.append("%s — облегчение бывает %s" % [at, ", ".join(StateSchema.RELIEF_KINDS)])
					return {}
			if kinds.size() > 2:
				errors.append("%s — relief:вид или relief:сначала,потом" % at)
				return {}
			return {"k": "relief", "kinds": kinds}
		"trust", "fear":
			# trust:кто>=N — доверие человека к Ною; trust:кто.другой>=N — к другому человеку (#125).
			var c2: Dictionary = _split_compare(arg)
			if c2.is_empty() or not str(c2["rhs"]).is_valid_int():
				errors.append("%s — нужно «%s:кто<оп>число» или «%s:кто.другой<оп>число»" % [at, kind, kind])
				return {}
			var pair: Dictionary = _rel_pair(str(c2["lhs"]), at, errors)
			if pair.is_empty():
				return {}
			return {"k": kind, "who": pair["who"], "other": pair["other"], "op": c2["op"], "value": int(str(c2["rhs"]))}
		"role":
			# role:роль — роль занята; role:роль==кто / !=кто — её носитель (#126).
			var rc: Dictionary = _split_compare(arg)
			var rid: String = str(rc.get("lhs", arg)) if not rc.is_empty() else arg
			if not (ArcData.roles_data().get("roles", {}) as Dictionary).has(rid):
				errors.append("%s — нет такой роли «%s» (data/roles.json)" % [at, rid])
				return {}
			if rc.is_empty():
				return {"k": "role", "role": rid, "op": "!=", "value": ""}
			if not ["==", "!="].has(str(rc["op"])) or (str(rc["rhs"]) != "" and not _known(str(rc["rhs"]), "persons", at, "человека", errors)):
				errors.append("%s — нужно «role:роль», «role:роль==кто» или «role:роль!=кто»" % at)
				return {}
			return {"k": "role", "role": rid, "op": rc["op"], "value": str(rc["rhs"])}
		"plan":
			# plan:кто==стадия — нить замысла сейчас на стадии; plan:кто>=стадия — дошла или дальше (#127).
			var pc: Dictionary = _split_compare(arg)
			if pc.is_empty() or not ["==", ">="].has(str(pc["op"])):
				errors.append("%s — нужно «plan:кто==стадия» или «plan:кто>=стадия»" % at)
				return {}
			var pw: String = str(pc["lhs"])
			var pd: Dictionary = ArcData.designs().get(pw, {})
			var ids: Array = []
			for key: String in ["stages", "fallback"]:
				for st: Variant in pd.get(key, []):
					ids.append(str((st as Dictionary).get("id", "")))
			if not ids.has(str(pc["rhs"])):
				errors.append("%s — у замысла «%s» нет стадии «%s» (designs.json)" % [at, pw, pc["rhs"]])
				return {}
			return {"k": "plan", "who": pw, "stage": str(pc["rhs"]), "exact": str(pc["op"]) == "=="}
		"unrest":
			# unrest:роль — по роли идёт смута; unrest:any — по какой-нибудь (#126).
			if arg != "any" and not (ArcData.roles_data().get("roles", {}) as Dictionary).has(arg):
				errors.append("%s — нет такой роли «%s» (data/roles.json)" % [at, arg])
				return {}
			return {"k": "unrest", "role": arg}
		"order":
			# order:флаг — порядок в лагере от черт главного (roles.json → order.flags; #126).
			var known_flags: Array = []
			var od_flags: Dictionary = (ArcData.roles_data().get("order", {}) as Dictionary).get("flags", {})
			for t: Variant in od_flags:
				known_flags.append_array(od_flags[t] as Array)
			if not known_flags.has(arg):
				errors.append("%s — нет такого флага порядка «%s» (roles.json → order.flags)" % [at, arg])
				return {}
			return {"k": "order", "flag": arg}
		"alive":
			# alive>=N — сколько людей на месте (опора арки, #126). Пишется «alive>=N».
			errors.append("%s — пишется «alive>=N» без двоеточия" % at)
			return {}
		"seen":
			# seen:кто.поступок — человек видел за Ноем этот поступок в этой жизни (#125).
			var sp: PackedStringArray = arg.split(".")
			if sp.size() != 2 or not StateSchema.RELATION_ACTS.has(sp[1]):
				errors.append("%s — нужно «seen:кто.поступок», поступки: %s" % [at, StateSchema.RELATION_ACTS])
				return {}
			if not _known(sp[0], "persons", at, "человека", errors):
				return {}
			return {"k": "seen", "who": sp[0], "act": sp[1]}
		"knows", "heard":
			# knows:кто.грань|черта — Ной видел проявление (#124); heard:кто.грань|черта — хотя бы слух.
			var r: Dictionary = trait_ref(arg, at, errors, true)
			if r.is_empty():
				return {}
			return {"k": kind, "who": r["who"], "name": r["name"]}
		"death":
			# death:способ или death:способ:исполнитель — Ной хоть раз так умер (каркас, #116);
			# death:причина — старые данные (например, открыть зацепку непонятной смерти).
			if not _death_key_known(arg):
				errors.append("%s — нет такой смерти: «%s» (способ, способ:исполнитель или причина из deaths.json)" % [at, arg])
				return {}
			return {"k": "death", "cause": arg}
		"daypart":
			if not DAYPARTS.has(arg):
				errors.append("%s — части дня: %s" % [at, ", ".join(DAYPARTS)])
				return {}
			return {"k": "daypart", "name": arg}
		"skill":
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty() or not str(cmp["rhs"]).is_valid_int():
				errors.append("%s — нужно «skill:навык>=ступень»" % at)
				return {}
			if not _known(str(cmp["lhs"]), "skills", at, "навыка", errors):
				return {}
			return {"k": "skill", "name": cmp["lhs"], "op": cmp["op"], "value": str(cmp["rhs"]).to_int()}
		"object":
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty() or (cmp["op"] != "==" and cmp["op"] != "!="):
				errors.append("%s — нужно «object:предмет==состояние»" % at)
				return {}
			if not _known(str(cmp["lhs"]), "objects", at, "предмета", errors):
				return {}
			if not (ctx()["objects"][cmp["lhs"]] as Array).has(cmp["rhs"]):
				errors.append("%s — у предмета нет состояния «%s»" % [at, cmp["rhs"]])
				return {}
			return {"k": "object", "name": cmp["lhs"], "op": cmp["op"], "value": cmp["rhs"]}
		"state":
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty():
				errors.append("%s — нужно «state:кто.состояние<оп>значение»" % at)
				return {}
			var lhs: PackedStringArray = str(cmp["lhs"]).split(".")
			if lhs.size() != 2:
				errors.append("%s — нужно «кто.состояние»" % at)
				return {}
			if not _known(lhs[0], "persons", at, "человека", errors) or not _check_state(lhs[0], lhs[1], str(cmp["rhs"]), str(cmp["op"]), at, errors):
				return {}
			return {"k": "state", "who": lhs[0], "key": lhs[1], "op": cmp["op"], "value": _state_value(lhs[1], str(cmp["rhs"]))}
		"at":
			var p: PackedStringArray = arg.split(",")
			if p.size() != 2:
				errors.append("%s — нужно «at:кто,зона»" % at)
				return {}
			if not _known(p[0], "persons", at, "человека", errors) or not _known(p[1], "zones", at, "зоны", errors):
				return {}
			return {"k": "at", "who": p[0], "zone": p[1]}
		"near":
			var p: PackedStringArray = arg.split(",")
			if p.size() != 2:
				errors.append("%s — нужно «near:кто,кто»" % at)
				return {}
			if not _known(p[0], "persons", at, "человека", errors) or not _known(p[1], "persons", at, "человека", errors):
				return {}
			return {"k": "near", "a": p[0], "b": p[1]}
		"time":
			var p: PackedStringArray = arg.split("-")
			if p.size() != 2:
				errors.append("%s — нужно «time:dN ЧЧ:ММ-dN ЧЧ:ММ»" % at)
				return {}
			var from_step: int = Clock.try_parse_time(p[0])
			var to_step: int = Clock.try_parse_time(p[1])
			if from_step < 0 or to_step < 0 or to_step <= from_step:
				errors.append("%s — плохой промежуток времени" % at)
				return {}
			return {"k": "time", "from": from_step, "to": to_step}
		"doing":
			# doing:кто==занятие — чем человек сейчас занят (поле do распорядка; activities.json).
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty() or (cmp["op"] != "==" and cmp["op"] != "!="):
				errors.append("%s — нужно «doing:кто==занятие»" % at)
				return {}
			if not _known(str(cmp["lhs"]), "persons", at, "человека", errors):
				return {}
			if not ArcData.activities().has(str(cmp["rhs"])):
				errors.append("%s — нет такого занятия «%s» (activities.json)" % [at, cmp["rhs"]])
				return {}
			return {"k": "doing", "who": cmp["lhs"], "op": cmp["op"], "value": cmp["rhs"]}
		"count":
			var cmp: Dictionary = _split_compare(arg)
			if cmp.is_empty() or not str(cmp["rhs"]).is_valid_int():
				errors.append("%s — нужно «count:счётчик<оп>число»" % at)
				return {}
			if not _known(str(cmp["lhs"]), "counters", at, "счётчика", errors):
				return {}
			return {"k": "count", "name": cmp["lhs"], "op": cmp["op"], "value": str(cmp["rhs"]).to_int()}
	errors.append("%s — неизвестное условие «%s»" % [at, kind])
	return {}


static func compile_effect(text: String, where: String, errors: Array[String]) -> Dictionary:
	var src: String = text.strip_edges()
	var parts: PackedStringArray = src.split(":", true, 1)
	var kind: String = parts[0]
	var arg: String = parts[1] if parts.size() > 1 else ""
	var at: String = "%s: «%s»" % [where, text]
	if LATER_EFFECTS.has(kind):
		errors.append("%s — последствие «%s» появится на шаге %d" % [at, kind, LATER_EFFECTS[kind]])
		return {}
	match kind:
		"set", "clear":
			if not _known(arg, "flags", at, "флага", errors):
				return {}
			return {"k": kind, "name": arg}
		"state":
			# state:кто.состояние+1 / -1 / =значение
			var re: RegEx = RegEx.create_from_string("^([a-z0-9_]+)\\.([a-z0-9_]+)([+\\-=])(.+)$")
			var m: RegExMatch = re.search(arg)
			if m == null:
				errors.append("%s — нужно «state:кто.состояние+N», «-N» или «=значение»" % at)
				return {}
			var who: String = m.get_string(1)
			var key: String = m.get_string(2)
			var op: String = m.get_string(3)
			var raw: String = m.get_string(4)
			if not _known(who, "persons", at, "человека", errors):
				return {}
			if who == "noah":
				errors.append("%s — у Ноя нет состояний людей" % at)
				return {}
			if op != "=" and (not STATES.has(key) or (STATES[key] as Dictionary).has("values") or not raw.is_valid_int()):
				errors.append("%s — прибавлять можно только числом к числовому состоянию" % at)
				return {}
			if not _check_state(who, key, raw if op == "=" else "0", "==", at, errors):
				return {}
			if op == "=":
				return {"k": "state", "who": who, "key": key, "mode": "set", "value": _state_value(key, raw)}
			return {"k": "state", "who": who, "key": key, "mode": "add", "value": raw.to_int() * (1 if op == "+" else -1)}
		"count":
			var re: RegEx = RegEx.create_from_string("^([a-z0-9_]+)([+\\-=])(\\d+)$")
			var m: RegExMatch = re.search(arg)
			if m == null:
				errors.append("%s — нужно «count:счётчик+N», «-N» или «=N»" % at)
				return {}
			if not _known(m.get_string(1), "counters", at, "счётчика", errors):
				return {}
			return {"k": "count", "name": m.get_string(1), "op": m.get_string(2), "value": m.get_string(3).to_int()}
		"learn":
			if not _known(arg, "facts", at, "факта", errors):
				return {}
			return {"k": "learn", "name": arg}
		"item_give", "item_take":
			if not _known(arg, "items", at, "вещи", errors):
				return {}
			return {"k": kind, "name": arg}
		"object":
			var p: PackedStringArray = arg.split("=")
			if p.size() != 2 or not _known(p[0], "objects", at, "предмета", errors):
				if p.size() != 2:
					errors.append("%s — нужно «object:предмет=состояние»" % at)
				return {}
			if not (ctx()["objects"][p[0]] as Array).has(p[1]):
				errors.append("%s — у предмета нет состояния «%s»" % [at, p[1]])
				return {}
			return {"k": "object", "name": p[0], "value": p[1]}
		"start_combat":
			if not ArcData.combats().has(arg):
				errors.append("%s — нет такого боя «%s» в combats/" % [at, arg])
				return {}
			return {"k": "start_combat", "id": arg}
		"grudge", "spite", "closeness", "kill":
			# grudge:кто — мелкая обида (ударил, высмеял); spite:кто — мелкая пакость ему;
			# closeness:кто — тихий момент с тем, кто к Ною добр; kill:кто — Ной убил человека.
			if not _known(arg, "persons", at, "человека", errors):
				return {}
			if arg == "noah":
				errors.append("%s — «%s» не про Ноя, а про человека лагеря" % [at, kind])
				return {}
			return {"k": kind, "who": arg}
		"noise":
			# noise:кто,радиус — шум у человека (крик, звон, драка): люди оборачиваются,
			# «Пуганый» Ной роняет вещь, если рядом.
			var np: PackedStringArray = arg.split(",")
			if np.size() != 2 or not np[1].is_valid_int() or not _known(np[0], "persons", at, "человека", errors):
				if np.size() != 2 or not np[1].is_valid_int():
					errors.append("%s — нужно «noise:кто,радиус»" % at)
				return {}
			return {"k": "noise", "who": np[0], "radius": np[1].to_int()}
		"start_brawl":
			var p: PackedStringArray = arg.split(",")
			if p.size() != 2 or not _known(p[0], "persons", at, "человека", errors) or not _known(p[1], "persons", at, "человека", errors):
				if p.size() != 2:
					errors.append("%s — нужно «start_brawl:кто,кто»" % at)
				return {}
			if p[0] == "noah" or p[1] == "noah" or p[0] == p[1]:
				errors.append("%s — драка без Ноя: двое разных людей лагеря" % at)
				return {}
			return {"k": "start_brawl", "a": p[0], "b": p[1]}
		"event":
			if not _known(arg, "events", at, "события", errors):
				return {}
			return {"k": "event", "id": arg}
		"event_in":
			var p: PackedStringArray = arg.split(",")
			if p.size() != 2 or not p[0].is_valid_int() or p[0].to_int() < 1:
				errors.append("%s — нужно «event_in:минуты,событие», минут не меньше 1" % at)
				return {}
			if not _known(p[1], "events", at, "события", errors):
				return {}
			return {"k": "event_in", "minutes": p[0].to_int(), "id": p[1]}
		"die":
			# die:причина[,исполнитель] — исполнитель: код человека, kind:вид, place:зона, unknown (#116).
			var dp: PackedStringArray = arg.split(",")
			if dp.size() > 2 or not _known(dp[0], "deaths", at, "причины смерти (deaths.json)", errors):
				return {}
			var by: String = dp[1] if dp.size() == 2 else ""
			if by != "" and not _executor_known(by):
				errors.append("%s — нет такого исполнителя смерти: «%s»" % [at, by])
				return {}
			return {"k": "die", "cause": dp[0], "by": by}
		"wound":
			# wound:полураны,причина — Ноя избили вне боя: 1 — побои, 2 — рана; ран не осталось —
			# смерть этой причиной (здоровье Ноя — Combat.NOAH_WOUNDS_MAX полуран).
			# Третьим — исполнитель, если смерть (#116): wound:полураны,причина,исполнитель.
			var wp: PackedStringArray = arg.split(",")
			if wp.size() < 2 or wp.size() > 3 or not wp[0].is_valid_int() or wp[0].to_int() < 1:
				errors.append("%s — нужно «wound:полураны,причина[,исполнитель]» (полураны от 1)" % at)
				return {}
			if not _known(wp[1], "deaths", at, "причины смерти (deaths.json)", errors):
				return {}
			var wby: String = wp[2] if wp.size() == 3 else ""
			if wby != "" and not _executor_known(wby):
				errors.append("%s — нет такого исполнителя смерти: «%s»" % [at, wby])
				return {}
			return {"k": "wound", "n": wp[0].to_int(), "cause": wp[1], "by": wby}
		"heal_in":
			# heal_in:минуты,полураны — через столько минут закроется столько полуран (перевязка).
			var hp: PackedStringArray = arg.split(",")
			if hp.size() != 2 or not hp[0].is_valid_int() or not hp[1].is_valid_int() or hp[1].to_int() < 1:
				errors.append("%s — нужно «heal_in:минуты,полураны»" % at)
				return {}
			return {"k": "heal_in", "minutes": hp[0].to_int(), "n": hp[1].to_int()}
		"item_drop":
			# item_drop:вещь,зона — у Ноя отбирают вещь и кладут на землю в этом месте (ножи — по одному).
			var dp: PackedStringArray = arg.split(",")
			if dp.size() != 2 or not _known(dp[0], "items", at, "вещи", errors) or not _known(dp[1], "zones", at, "зоны", errors):
				if dp.size() != 2:
					errors.append("%s — нужно «item_drop:вещь,зона»" % at)
				return {}
			return {"k": "item_drop", "item": dp[0], "zone": dp[1]}
		"out":
			# out:кто=причина — человек выбыл; out:кто= — вернулся
			var p: PackedStringArray = arg.split("=")
			if p.size() != 2 or not _known(p[0], "persons", at, "человека", errors):
				if p.size() != 2:
					errors.append("%s — нужно «out:кто=причина» или «out:кто=»" % at)
				return {}
			if p[0] == "noah":
				errors.append("%s — Ной не «выбывает»: для него есть die:" % at)
				return {}
			if p[1] != "" and not (ctx()["out_reasons"] as Dictionary).has(p[1]):
				errors.append("%s — нет такой причины «%s» (flags.json → out_reasons)" % [at, p[1]])
				return {}
			return {"k": "out", "who": p[0], "value": p[1]}
		"wine":
			# wine:кто — человеку подлили вина: порция; ступень drunk — по его переносимости
			# (npcs.json → tolerance.wine: сколько порций до каждой ступени).
			if not _known(arg, "persons", at, "человека", errors) or arg == "noah":
				if arg == "noah":
					errors.append("%s — «wine» — про человека лагеря" % at)
				return {}
			return {"k": "wine", "who": arg}
		"knock_out", "caught":
			# knock_out:кто,минуты — свалился и спит, где стоял (сонная трава): не будят ни шум,
			# ни распорядок. caught:кто — этот человек поймал Ноя (вкус выдал: понял, кто подсыпал).
			var kp: PackedStringArray = arg.split(",")
			var need: int = 2 if kind == "knock_out" else 1
			if kp.size() != need or (need == 2 and (not kp[1].is_valid_int() or kp[1].to_int() < 1)):
				errors.append("%s — нужно «%s»" % [at, "knock_out:кто,минуты" if need == 2 else "caught:кто"])
				return {}
			if not _known(kp[0], "persons", at, "человека", errors) or kp[0] == "noah":
				return {}
			return {"k": kind, "who": kp[0], "minutes": kp[1].to_int() if need == 2 else 0}
		"away":
			# away:кто,зона,минуты — человек уходит в зону и пробывает там (живот крутит, рвёт).
			var ap: PackedStringArray = arg.split(",")
			if ap.size() != 3 or not ap[2].is_valid_int() or ap[2].to_int() < 1:
				errors.append("%s — нужно «away:кто,зона,минуты»" % at)
				return {}
			if not _known(ap[0], "persons", at, "человека", errors) or ap[0] == "noah" \
					or not _known(ap[1], "zones", at, "зоны", errors):
				return {}
			return {"k": "away", "who": ap[0], "zone": ap[1], "minutes": ap[2].to_int()}
		"drink_from":
			# drink_from:кто,предмет — человек ел или пил из общего котла (бочки): что Ной туда
			# подсыпал, действует на него по его мере (Actions.apply_dose).
			var dp2: PackedStringArray = arg.split(",")
			if dp2.size() != 2 or not _known(dp2[0], "persons", at, "человека", errors) \
					or not _known(dp2[1], "objects", at, "предмета", errors):
				if dp2.size() != 2:
					errors.append("%s — нужно «drink_from:кто,предмет»" % at)
				return {}
			return {"k": "drink_from", "who": dp2[0], "object": dp2[1]}
		"eat", "sleep", "wake":
			# eat — Ной поел; sleep — Ной лёг спать; wake — Ноя будят на подстилке (раздел 12).
			if arg != "":
				errors.append("%s — «%s» пишется без двоеточия" % [at, kind])
				return {}
			return {"k": kind}
		"cure":
			if arg != "poison":
				errors.append("%s — лечится пока только «cure:poison»" % at)
				return {}
			return {"k": "cure", "what": arg}
		"role":
			# role:роль=кто — назначить носителя; role:роль= — освободить (#126).
			var eq: int = arg.find("=")
			var rid2: String = arg.substr(0, eq) if eq > 0 else ""
			var who2: String = arg.substr(eq + 1) if eq > 0 else ""
			if eq <= 0 or not (ArcData.roles_data().get("roles", {}) as Dictionary).has(rid2) \
					or (who2 != "" and not _known(who2, "persons", at, "человека", errors)):
				errors.append("%s — нужно «role:роль=кто» или «role:роль=» (роль из data/roles.json)" % at)
				return {}
			return {"k": "role", "role": rid2, "who": who2}
		"trust", "fear":
			# trust:кто+N / -N (к Ною) или trust:кто.другой+N — сдвиг шкалы (#125).
			var re2: RegEx = RegEx.create_from_string("^([a-z0-9_.]+)([+\\-]\\d+)$")
			var m2: RegExMatch = re2.search(arg)
			if m2 == null:
				errors.append("%s — нужно «%s:кто+N» или «%s:кто.другой-N»" % [at, kind, kind])
				return {}
			var pr: Dictionary = _rel_pair(m2.get_string(1), at, errors)
			if pr.is_empty():
				return {}
			return {"k": kind, "who": pr["who"], "other": pr["other"], "by": int(m2.get_string(2))}
		"rumor":
			# rumor:кто.черта — Ной услышал о черте: половина грани (#124).
			var rr: Dictionary = trait_ref(arg, at, errors, false)
			if rr.is_empty():
				return {}
			return {"k": "rumor", "who": rr["who"], "name": rr["name"]}
		"arc_end":
			if not (ctx()["outcomes"] as Dictionary).has(arg):
				errors.append("%s — нет такого исхода «%s» в outcomes.json" % [at, arg])
				return {}
			return {"k": "arc_end", "outcome": arg}
	errors.append("%s — неизвестное последствие «%s»" % [at, kind])
	return {}


## Ключ условия death: — причина, способ или «способ:исполнитель» (#116).
static func _death_key_known(key: String) -> bool:
	if (ctx()["deaths"] as Dictionary).has(key):
		return true
	var parts: PackedStringArray = key.split(":", true, 1)
	var ways: Dictionary = ArcData.death_ways()
	if not ways.has(parts[0]):
		return false
	return parts.size() == 1 or _executor_known(parts[1])


## Исполнитель смерти: код человека, kind:вид, place:зона или unknown (#116).
static func _executor_known(by: String) -> bool:
	if by == StateSchema.UNKNOWN_EXECUTOR or ArcData.npcs().has(by):
		return true
	if by.begins_with("kind:"):
		return ArcData.kinds().has(by.substr(5))
	if by.begins_with("place:"):
		return ArcData.zones().has(by.substr(6))
	return false


## «кто» или «кто.другой» для шкал отношений (#125): {who, other}, other по умолчанию — Ной.
static func _rel_pair(text: String, at: String, errors: Array[String]) -> Dictionary:
	var parts: PackedStringArray = text.split(".")
	var who: String = parts[0]
	var other: String = parts[1] if parts.size() == 2 else "noah"
	if parts.size() > 2 or who == "noah" or not ArcData.npcs().has(who) or (other != "noah" and not ArcData.npcs().has(other)):
		errors.append("%s — нет таких людей «%s»" % [at, text])
		return {}
	return {"who": who, "other": other}


## Ссылка на черту «кто.черта» (#124): кто — человек или вид безымянных (nameless.json; безымянный
## человек — его вид); черта — из его черт (guards:<кто> — с целью), facet_ok — можно и грань.
## {who, name} или {} с ошибкой.
static func trait_ref(text: String, at: String, errors: Array[String], facet_ok: bool) -> Dictionary:
	var dot: int = text.find(".")
	if dot <= 0:
		errors.append("%s — черта пишется «кто.черта»: «%s»" % [at, text])
		return {}
	var who: String = text.substr(0, dot)
	var name: String = text.substr(dot + 1)
	var people: Dictionary = ArcData.npcs()
	var kinds: Dictionary = ArcData.nameless()
	var has: Array = []
	if people.has(who) and str((people[who] as Dictionary).get("nameless", "")) != "":
		who = str((people[who] as Dictionary)["nameless"])
	if kinds.has(who):
		has = (kinds[who] as Dictionary).get("traits", [])
	elif people.has(who):
		has = ((people[who] as Dictionary).get("character", {}) as Dictionary).keys()
	else:
		errors.append("%s — нет такого человека или вида безымянных: «%s»" % [at, who])
		return {}
	if facet_ok and StateSchema.FACETS.has(name):
		return {"who": who, "name": name}
	if StateSchema.DESIGN_FACETS.has(name) and ((ArcData.designs().get(who, {}) as Dictionary).has(name)):
		return {"who": who, "name": name}  # желание и страх замысла (#127)
	if not has.has(name):
		errors.append("%s — у «%s» нет черты «%s»" % [at, who, name])
		return {}
	return {"who": who, "name": name}


static func _known(code: String, table: String, at: String, what: String, errors: Array[String]) -> bool:
	if (ctx()[table] as Dictionary).has(code):
		return true
	errors.append("%s — нет такого %s: «%s»" % [at, what, code])
	return false


static func _split_compare(text: String) -> Dictionary:
	for op: String in OPS:
		var i: int = text.find(op)
		if i > 0:
			return {"lhs": text.substr(0, i), "op": op, "rhs": text.substr(i + op.length())}
	return {}


static func _check_state(who: String, key: String, raw: String, op: String, at: String, errors: Array[String]) -> bool:
	if who == "noah":
		errors.append("%s — у Ноя нет состояний людей" % at)
		return false
	if not STATES.has(key):
		errors.append("%s — нет такого состояния: «%s»" % [at, key])
		return false
	var schema: Dictionary = STATES[key]
	if schema.has("values"):
		if not (schema["values"] as Array).has(raw):
			errors.append("%s — у «%s» нет значения «%s»" % [at, key, raw])
			return false
		if op != "==" and op != "!=":
			errors.append("%s — «%s» сравнивается только == или !=" % [at, key])
			return false
		return true
	if not raw.is_valid_int():
		errors.append("%s — «%s» — число" % [at, key])
		return false
	var v: int = raw.to_int()
	if v < int(schema["min"]) or v > int(schema["max"]):
		errors.append("%s — «%s» бывает от %d до %d" % [at, key, int(schema["min"]), int(schema["max"])])
		return false
	return true


static func _state_value(key: String, raw: String) -> Variant:
	if (STATES[key] as Dictionary).has("values"):
		return raw
	return raw.to_int()


# --- проверка -------------------------------------------------------------

## Шаг, на который проверяются time: и daypart: (-1 — текущий шаг мира). Только показ: «куда
## пойдёт» (Schedules.next_cell) спрашивает распорядок о будущем моменте (аудит 11.12, О6).
static var probe_step: int = -1


static func _now() -> int:
	return probe_step if probe_step >= 0 else WorldState.step


static func check(conds: Array[Dictionary]) -> bool:
	for c: Dictionary in conds:
		if not check_one(c):
			return false
	return true


## Человек в мире: Ной или тот, кто не выбыл (убитый, похищенный, ушедший — нет).
static func _in_world(who: String) -> bool:
	return who == "noah" or str(WorldState.npcs[who]["out"]) == ""


static func check_one(c: Dictionary) -> bool:
	return _check_kind(c) != bool(c.get("neg", false))


static func _check_kind(c: Dictionary) -> bool:
	match str(c["k"]):
		"fact":
			return Head.facts.has(c["name"])
		"learned":
			return WorldState.learned.has(c["name"])
		"item":
			return WorldState.has_item(str(c["name"]))
		"daypart":
			return Clock.day_part(_now()) == str(c["name"])
		"skill":
			return _compare(Head.skill_rank(str(c["name"])), str(c["op"]), c["value"])
		"object":
			return _compare(WorldState.objects.get(c["name"], ""), str(c["op"]), c["value"])
		"flag":
			return bool(WorldState.flags.get(c["name"], false))
		"state":
			return _compare(WorldState.npc_state(str(c["who"]), str(c["key"])), str(c["op"]), c["value"])
		"at":
			return _in_world(str(c["who"])) and in_zone(WorldState.person_cell(str(c["who"])), str(c["zone"]))
		"near":
			return _in_world(str(c["a"])) and _in_world(str(c["b"])) \
					and dist(WorldState.person_cell(str(c["a"])), WorldState.person_cell(str(c["b"]))) <= NEAR_CELLS
		"time":
			return _now() >= int(c["from"]) and _now() < int(c["to"])
		"count":
			return _compare(WorldState.counter(str(c["name"])), str(c["op"]), c["value"])
		"doing":
			return _in_world(str(c["who"])) \
					and _compare(str(WorldState.npcs[c["who"]]["activity"]), str(c["op"]), c["value"])
		"any":
			for sub: Dictionary in c["list"]:
				if check_one(sub):
					return true
			return false
		"atleast":
			var hits: int = 0
			for sub: Dictionary in c["list"]:
				if check_one(sub):
					hits += 1
			return hits >= int(c["n"])
		"out":
			return _compare(str(WorldState.npcs[c["who"]]["out"]), str(c["op"]), c["value"])
		"cracked":
			return Head.cracked
		"poisoned":
			return WorldState.noah_poison > 0
		"frozen":
			return WorldState.noah_frozen()
		"death":
			return Head.has_died_matching(str(c["cause"]))
		"deed":
			return Head.deeds.has(str(c["name"]))
		"lives":
			return _compare(Head.life, str(c["op"]), c["value"])
		"cruelty":
			return _compare(Head.cruelty, str(c["op"]), c["value"])
		"variant":
			return _compare(str(Head.variants.get(c["name"], "")), str(c["op"]), c["value"])
		"legacy":
			return Head.legacy.has(c["entry"])
		"gift":
			return Head.gift.has(c["entry"])
	var test: Callable = _checks.get(str(c["k"]), Callable())
	if test.is_valid():
		return bool(test.call(c))
	push_error("Rules: неизвестное условие %s" % c)
	return false


static func in_zone(cell: Vector2i, zone: String) -> bool:
	return (ctx()["zone_rects"][zone] as Rect2i).has_point(cell)


static func _compare(a: Variant, op: String, b: Variant) -> bool:
	if a is String or b is String:
		match op:
			"==":
				return str(a) == str(b)
			"!=":
				return str(a) != str(b)
		return false
	var x: int = int(a)
	var y: int = int(b)
	match op:
		">=":
			return x >= y
		"<=":
			return x <= y
		"==":
			return x == y
		"!=":
			return x != y
		">":
			return x > y
		"<":
			return x < y
	return false


# --- цепочки --------------------------------------------------------------

## Ключи состояния, которые читают условия (для связи звеньев цепочки): флаги, состояния людей,
## счётчики, предметы, вещи, выбытие; «any» и «atleast» — по всем вложенным.
static func condition_keys(conds: Array[Dictionary], out: Array[String] = []) -> Array[String]:
	for c: Dictionary in conds:
		var key: String = ""
		match str(c["k"]):
			"flag":
				key = "flag:" + str(c["name"])
			"state":
				key = "state:%s.%s" % [c["who"], c["key"]]
			"count":
				key = "count:" + str(c["name"])
			"object":
				key = "object:" + str(c["name"])
			"item":
				key = "item:" + str(c["name"])
			"out":
				key = "out:" + str(c["who"])
			"any", "atleast":
				var inner: Array[Dictionary] = []
				inner.assign(c["list"])
				condition_keys(inner, out)
		if key != "" and not out.has(key):
			out.append(key)
	return out


## Люди, которых касаются последствия (участники события для «видел ли Ной»).
static func effect_people(effects: Array[Dictionary], out: Array[String] = []) -> Array[String]:
	for e: Dictionary in effects:
		for f: String in ["who", "a", "b"]:
			var who: String = str(e.get(f, ""))
			if who != "" and who != "noah" and not out.has(who):
				out.append(who)
	return out


static func _caused(key: String) -> void:
	if cause_link != "":
		WorldState.chain_cause[key] = [cause_link, WorldState.step]


# --- применение -----------------------------------------------------------

static func apply(effects: Array[Dictionary]) -> void:
	for e: Dictionary in effects:
		apply_one(e)


static func apply_one(e: Dictionary) -> void:
	_note_cause(e)
	match str(e["k"]):
		"set":
			WorldState.flags[e["name"]] = true
		"clear":
			WorldState.flags.erase(e["name"])
		"state":
			var who: String = str(e["who"])
			var key: String = str(e["key"])
			if str(e["mode"]) == "set":
				WorldState.set_npc_state(who, key, e["value"])
			else:
				var schema: Dictionary = STATES[key]
				var v: int = int(WorldState.npc_state(who, key)) + int(e["value"])
				WorldState.set_npc_state(who, key, clampi(v, int(schema["min"]), int(schema["max"])))
		"count":
			var cur: int = WorldState.counter(str(e["name"]))
			var v: int = int(e["value"])
			match str(e["op"]):
				"+":
					cur += v
				"-":
					cur -= v
				"=":
					cur = v
			WorldState.set_counter(str(e["name"]), cur)
		"item_give":
			WorldState.give_item(str(e["name"]))
		"item_take":
			WorldState.take_item(str(e["name"]))
		"object":
			WorldState.objects[e["name"]] = e["value"]
		"die":
			DeathMark.mark(str(e["cause"]), DeathMark.NO_CELL, str(e.get("by", "")))
		"heal_in":
			WorldState.noah_heals.append([WorldState.step + int(e["minutes"]) * Clock.STEPS_PER_MINUTE, int(e["n"])])
		"out":
			WorldState.npcs[e["who"]]["out"] = str(e["value"])
		"knock_out":
			var kn: Dictionary = WorldState.npcs[e["who"]]
			if str(kn["out"]) == "":
				kn["knocked_until"] = WorldState.step + int(e["minutes"]) * Clock.STEPS_PER_MINUTE
				(kn["states"] as Dictionary)["awake"] = 0
				kn["activity"] = "sleep"
				kn["path"] = []
				kn["goto"] = []
				kn["chase"] = 0
		_:
			var act: Callable = _effects.get(str(e["k"]), Callable())
			if act.is_valid():
				act.call(e)
			else:
				push_error("Rules: неизвестное последствие %s" % e)


## Какое состояние меняет последствие — запомнить звено-причину (для цепочек).
static func _note_cause(e: Dictionary) -> void:
	match str(e["k"]):
		"set", "clear":
			_caused("flag:" + str(e["name"]))
		"state":
			_caused("state:%s.%s" % [e["who"], e["key"]])
		"count":
			_caused("count:" + str(e["name"]))
		"object":
			_caused("object:" + str(e["name"]))
		"item_give", "item_take":
			_caused("item:" + str(e["name"]))
		"out", "kill":
			_caused("out:" + str(e["who"]))
		"wine":
			_caused("state:%s.drunk" % e["who"])
		"knock_out":
			_caused("state:%s.awake" % e["who"])
