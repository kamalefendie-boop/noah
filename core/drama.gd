class_name Drama
extends RefCounted
## Драматург (каркас 14.12, раздел 13; #128; решения автора 16 декабря). Задаёт только темп: истории
## рождают персонажи и хребет арки (события со временем), их Драматург не трогает.
##
## Данные — <арка>/drama.json (нет файла — Драматург выключен): длина цикла (cycle_days, 4–8), фазы дней
## цикла (phases: rest — передышка, pressure — давление, crisis — кризис), какая сила кусков в какой фазе
## (allow), форма арки (shape — сколько кусков в цикле по порядку, последнее число повторяется), заметность
## (notice) и «не добивать» (hold).
##
## Кусок истории — событие events.json с полем piece {strength: light|medium|strong, time: "ЧЧ:ММ",
## window: [с дня, по день] (необязательно), about_noah: bool} без at и when: сам не срабатывает.
## Циклы идут по календарю от начала арки. В первую минуту цикла (после пролога) строится план по миру:
## заметность Ноя (кто что знает о его поступках с весом поступка, подозрение лагеря, колдовство)
## добавляет куски (extra_every), открывает куски «про Ноя» (about_noah_from) и пускает сильные в
## давление (heavier_from). Порядок выбора: отложенные сильные, куски, у которых окно кончается в этом
## цикле (обязательные), куски «про Ноя», остальные; внутри группы — бросок мира от начала цикла.
## День куска — подходящий по фазе и окну, где кусков меньше всего, при равенстве раньше.
## В свой час кусок срабатывает, если его if верно (иначе возвращается в общий выбор). Сильный при
## тяжело раненом Ное или свежей смерти рядом (hold) не отменяется — ждёт следующей передышки.
## Состояние — DramaState.of().drama, откатывается и лежит в снимках: внутри цикла будущее то же.
##
## Шаблоны (решение автора 18.12; #312): drama.json → templates: true — после ручных кусков план цикла
## добивается кусками из data/drama_templates.json (общие для всех арок, без сюжета). Шаблон — сила, час,
## about_noah, роли cast (черты есть / нет, условия на {self}), if и then языка мира с {роль}, реплики says.
## Роли — из людей на месте, бросок мира от начала цикла; шаблон — не больше раза за цикл; кусок плана
## «tpl:<шаблон>:<цикл>» и его роли — DramaState drama.inst. В свой час роли должны быть на месте, не
## спать и стоять рядом (TOGETHER), а с near_noah — рядом с Ноем (NEAR_NOAH); нет — роли подбираются
## заново из тех, кто сейчас так стоит (#483), не нашлось — сцена ждёт (RETRY_MINUTES), но не дольше
## WAIT_MINUTES. Потом then и реплики. Сильный шаблон при «не добивать» пропадает (не откладывается).
## Слова шаблона чередуются (решение автора 23.12; #591): says — список реплик или список вариантов, каждый —
## список реплик. Первый вариант — бросок мира, дальше по кругу: следующий берётся, когда Ной услышал
## прежний (DramaState drama.said), поэтому пока не прозвучали все, повтора нет. После возврата — те же слова.

const PHASES: Array[String] = ["rest", "pressure", "crisis"]
const STRENGTHS: Array[String] = ["light", "medium", "strong"]
const PIECE_KEYS: Array[String] = ["strength", "time", "window", "about_noah"]
const DRAMA_KEYS: Array[String] = ["cycle_days", "phases", "allow", "shape", "notice", "hold", "templates"]
const TEMPLATES: String = "res://data/drama_templates.json"
const TEMPLATE_KEYS: Array[String] = ["strength", "time", "about_noah", "near_noah", "cast", "if", "then", "says"]
const SLOT_KEYS: Array[String] = ["traits", "not_traits", "if"]
## Кусок плана из шаблона: «tpl:<шаблон>:<цикл>».
const TPL: String = "tpl:"
## Сцена из шаблона — между людьми рядом: метров от первой роли до остальных и от ролей до Ноя (near_noah);
## минут между попытками собрать сцену и сколько минут она ждёт.
const TOGETHER: int = 8
const NEAR_NOAH: int = 4
const RETRY_MINUTES: int = 10
const WAIT_MINUTES: int = 120
const NOTICE_KEYS: Array[String] = ["acts", "suspicion", "witchcraft", "extra_every", "about_noah_from", "heavier_from"]
const HOLD_KEYS: Array[String] = ["wounds", "death_minutes", "death_range"]

## Куски: id -> {strength, minute (минута дня), window [с, по] или [], about_noah}; порядок — по id.
static var _pieces: Dictionary = {}
static var _on: bool = false
## Шаблоны: id -> {strength, minute, window [], about_noah, cast {роль: {traits, not_traits, if}}, roles [по
## порядку], if [строки], then [строки], says [{who, text}]}; пусто — шаблоны выключены.
static var _templates: Dictionary = {}


## Коды кусков истории в данных арки (по порядку) — для проверки «мир без Ноя» (#303).
static func piece_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _pieces:
		out.append(str(k))
	out.sort()
	return out


static func enabled() -> bool:
	return _on


static func load_arc(errors: Array[String]) -> void:
	_pieces = {}
	var d: Dictionary = ArcData.drama()
	_on = not d.is_empty()
	for raw: Variant in ArcData.events():
		if not raw is Dictionary or not (raw as Dictionary).has("piece"):
			continue
		var e: Dictionary = raw
		var at: String = "events.json: %s — piece" % str(e.get("id", ""))
		var p: Variant = e["piece"]
		if not p is Dictionary:
			errors.append("%s — объект {strength, time, window, about_noah}" % at)
			continue
		var piece: Dictionary = _piece(p, at, errors)
		if piece.is_empty():
			continue
		if e.has("at") or e.has("when"):
			errors.append("%s — у куска истории нет at и when: время ставит Драматург" % at)
			continue
		_pieces[str(e["id"])] = piece
	if not _pieces.is_empty() and not _on:
		errors.append("events.json: куски истории есть, а drama.json нет — Драматург выключен, куски не случатся")
	if _on:
		_check(d, errors)
	_templates = {}
	if _on and bool(d.get("templates", false)):
		load_templates(ArcData._clean(TEMPLATES), errors)


## Шаблоны кусков из data/drama_templates.json (отдельно — тест подсовывает свои).
static func load_templates(raw: Dictionary, errors: Array[String]) -> void:
	_templates = {}
	var list: Variant = raw.get("templates", {})
	if not list is Dictionary:
		errors.append("drama_templates.json — templates: {код: шаблон}")
		return
	var ids: Array = (list as Dictionary).keys()
	ids.sort()
	for id: Variant in ids:
		var tid: String = str(id)
		var at: String = "drama_templates.json: %s" % tid
		if tid.contains(":"):
			errors.append("%s — в коде шаблона нет двоеточий" % at)
			continue
		var t: Variant = (list as Dictionary)[id]
		if not t is Dictionary:
			errors.append("%s — объект {%s}" % [at, ", ".join(TEMPLATE_KEYS)])
			continue
		var tpl: Dictionary = _template(t, at, errors)
		if not tpl.is_empty():
			_templates[tid] = tpl


static func _template(t: Dictionary, at: String, errors: Array[String]) -> Dictionary:
	for key: Variant in t:
		if not TEMPLATE_KEYS.has(str(key)) and not str(key).begins_with("_"):
			errors.append("%s — неизвестное поле «%s» (%s)" % [at, key, ", ".join(TEMPLATE_KEYS)])
			return {}
	var piece: Dictionary = _piece({"strength": t.get("strength", ""), "time": t.get("time", ""),
			"about_noah": t.get("about_noah", false)}, at, errors)
	if piece.is_empty():
		return {}
	if not t.get("near_noah", false) is bool:
		errors.append("%s — near_noah: логическое" % at)
		return {}
	var cast: Variant = t.get("cast", {})
	if not cast is Dictionary or (cast as Dictionary).is_empty():
		errors.append("%s — cast: {роль: {traits, not_traits, if}}, хоть одна роль" % at)
		return {}
	var roles: Array[String] = []
	var slots: Dictionary = {}
	var catalog: Dictionary = ArcData.traits_catalog().get("traits", {})
	for r: Variant in cast:
		var role: String = str(r)
		var sl: Variant = (cast as Dictionary)[r]
		if not role.is_valid_identifier() or role == "self" or not sl is Dictionary:
			errors.append("%s — cast.%s: роль — слово латиницей (не self), значение — {%s}" % [at, role, ", ".join(SLOT_KEYS)])
			return {}
		for key: Variant in sl:
			if not SLOT_KEYS.has(str(key)):
				errors.append("%s — cast.%s: неизвестное поле «%s»" % [at, role, key])
				return {}
		var slot: Dictionary = {"traits": [], "not_traits": [], "if": []}
		for key: String in SLOT_KEYS:
			var v: Variant = (sl as Dictionary).get(key, [])
			if not v is Array:
				errors.append("%s — cast.%s.%s: список строк" % [at, role, key])
				return {}
			for x: Variant in v:
				if key != "if" and not catalog.has(str(x)):
					errors.append("%s — cast.%s: нет черты «%s» в traits.json" % [at, role, x])
				(slot[key] as Array).append(str(x))
		roles.append(role)
		slots[role] = slot
	var says: Array = []
	var raw: Variant = t.get("says", [])
	if raw is Array and not (raw as Array).is_empty() and not (raw as Array)[0] is Array:
		raw = [raw]  # один вариант — просто список реплик
	var good: bool = raw is Array
	for variant: Variant in (raw as Array if good else []):
		var lines: Array = []
		good = good and variant is Array and not (variant as Array).is_empty()
		for line: Variant in (variant as Array if good else []):
			var who: String = str((line as Dictionary).get("who", "")).trim_prefix("{").trim_suffix("}") if line is Dictionary else ""
			if not roles.has(who) or str((line as Dictionary).get("text", "")) == "":
				good = false
				break
			lines.append({"who": who, "text": str(line["text"])})
		says.append(lines)
	if not good:
		errors.append("%s — says: [{who: \"{роль}\", text}] или список таких списков — варианты слов" % at)
		return {}
	var tpl: Dictionary = piece.duplicate()
	tpl.merge({"cast": slots, "roles": roles, "if": _strings(t.get("if", [])), "then": _strings(t.get("then", [])),
			"says": says, "near_noah": bool(t.get("near_noah", false))})
	# Проверка языка мира: роли — разные люди арки, по порядку кодов.
	var sample: Dictionary = {}
	var codes: Array[String] = ArcData.npc_codes()
	if codes.size() < roles.size():
		errors.append("%s — ролей больше, чем людей в арке" % at)
		return {}
	for i: int in range(roles.size()):
		sample[roles[i]] = codes[i]
	for role: String in roles:
		_bind((slots[role] as Dictionary)["if"], sample.merged({"self": sample[role]}), false, at + " — cast." + role, errors)
	_bind(tpl["if"], sample, false, at + " — if", errors)
	_bind(tpl["then"], sample, true, at + " — then", errors)
	return tpl


static func _strings(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			out.append(str(x))
	return out


## Строки шаблона с подставленными ролями — условия или последствия языка мира.
static func _bind(list: Array, cast: Dictionary, effects: bool, at: String, errors: Array[String]) -> Array[Dictionary]:
	var bound: Array = []
	for item: Variant in list:
		bound.append(str(item).format(cast))
	if effects:
		return Rules.compile_effects(bound, at, errors)
	return Rules.compile_world_conditions(bound, at, errors)


static func templates_on() -> bool:
	return not _templates.is_empty()


static func _piece(p: Dictionary, at: String, errors: Array[String]) -> Dictionary:
	for key: Variant in p:
		if not PIECE_KEYS.has(str(key)):
			errors.append("%s — неизвестное поле «%s»" % [at, key])
			return {}
	var minute: int = -1
	var parts: PackedStringArray = str(p.get("time", "")).split(":")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() \
			and int(parts[0]) in range(24) and int(parts[1]) in range(60):
		minute = int(parts[0]) * 60 + int(parts[1])
	var window: Variant = p.get("window", [])
	var ok_window: bool = window is Array and ((window as Array).is_empty() or ((window as Array).size() == 2
			and _int(window[0]) >= 1 and _int(window[1]) >= _int(window[0])))
	if not STRENGTHS.has(str(p.get("strength", ""))) or minute < 0 or not ok_window \
			or not p.get("about_noah", false) is bool:
		errors.append("%s — strength (%s), time «ЧЧ:ММ», window [с дня, по день], about_noah — логическое" \
				% [at, "/".join(STRENGTHS)])
		return {}
	var w: Array = []
	for v: Variant in (window as Array):
		w.append(int(v))
	return {"strength": str(p["strength"]), "minute": minute, "window": w, "about_noah": bool(p.get("about_noah", false))}


static func _int(v: Variant) -> int:
	return int(v) if (v is int or v is float) and int(v) == v else -1


static func _check(d: Dictionary, errors: Array[String]) -> void:
	for key: Variant in d:
		if not DRAMA_KEYS.has(str(key)):
			errors.append("drama.json — неизвестное поле «%s»" % key)
	var days: int = _int(d.get("cycle_days", 0))
	if days < 4 or days > 8:
		errors.append("drama.json — cycle_days: целое от 4 до 8")
	var phases: Variant = d.get("phases", [])
	if not phases is Array or (phases as Array).size() != days:
		errors.append("drama.json — phases: по фазе на каждый день цикла")
	else:
		for ph: Variant in (phases as Array):
			if not PHASES.has(str(ph)):
				errors.append("drama.json — phases: фазы бывают %s" % "/".join(PHASES))
	var allow: Variant = d.get("allow", {})
	if not allow is Dictionary:
		errors.append("drama.json — allow: {фаза: [сила]}")
	else:
		for ph: Variant in (allow as Dictionary):
			if not PHASES.has(str(ph)) or not (allow as Dictionary)[ph] is Array:
				errors.append("drama.json — allow.%s: фаза из %s, список сил" % [ph, "/".join(PHASES)])
				continue
			for st: Variant in ((allow as Dictionary)[ph] as Array):
				if not STRENGTHS.has(str(st)):
					errors.append("drama.json — allow.%s: силы бывают %s" % [ph, "/".join(STRENGTHS)])
	var shape: Variant = d.get("shape", [])
	if not shape is Array or (shape as Array).is_empty():
		errors.append("drama.json — shape: сколько кусков в каждом цикле, список чисел")
	else:
		for n: Variant in (shape as Array):
			if _int(n) < 0:
				errors.append("drama.json — shape: целые числа от нуля")
	var nt: Variant = d.get("notice", {})
	if not nt is Dictionary:
		errors.append("drama.json — notice: словарь")
	else:
		for key: Variant in (nt as Dictionary):
			if not NOTICE_KEYS.has(str(key)):
				errors.append("drama.json — notice: неизвестное поле «%s»" % key)
			elif str(key) != "acts" and _int((nt as Dictionary)[key]) < 0:
				errors.append("drama.json — notice.%s: целое от нуля" % key)
		var acts: Variant = (nt as Dictionary).get("acts", {})
		if not acts is Dictionary:
			errors.append("drama.json — notice.acts: {поступок: вес}")
		else:
			for a: Variant in (acts as Dictionary):
				if not StateSchema.RELATION_ACTS.has(str(a)) or _int((acts as Dictionary)[a]) < 0:
					errors.append("drama.json — notice.acts: нет поступка «%s» или вес не целый" % a)
	if not d.get("templates", false) is bool:
		errors.append("drama.json — templates: логическое (куски из data/drama_templates.json)")
	var hold: Variant = d.get("hold", {})
	if not hold is Dictionary:
		errors.append("drama.json — hold: словарь")
	else:
		for key: Variant in (hold as Dictionary):
			if not HOLD_KEYS.has(str(key)) or _int((hold as Dictionary)[key]) < 0:
				errors.append("drama.json — hold.%s: поля %s, целые от нуля" % [key, HOLD_KEYS])


static func _n(group: String, key: String, fallback: int) -> int:
	return int((ArcData.drama().get(group, {}) as Dictionary).get(key, fallback))


# --- шаг мира -------------------------------------------------------------

## Раз в игровую минуту (World.step), кроме пролога: новый цикл — план; пришёл час куска — кусок.
static func on_minute(s: int) -> void:
	if not _on:
		return
	var days: int = int(ArcData.drama()["cycle_days"])
	var cycle: int = (s / Clock.STEPS_PER_DAY) / days
	if DramaState.of().drama.is_empty() or int(DramaState.of().drama["cycle"]) != cycle:
		_plan(cycle, s)
	_due(s)


## Заметность Ноя по миру: кто (на месте) что знает о его поступках, с весом; подозрение лагеря и колдовство.
static func notice() -> int:
	if RunState.no_noah:
		return 0  # «мир без Ноя» (#303)
	var acts: Dictionary = (ArcData.drama().get("notice", {}) as Dictionary).get("acts", {})
	var total: int = 0
	var people: Array = FacesState.of().knows_noah.keys()
	people.sort()
	for who: Variant in people:
		if not WorldState.npcs.has(str(who)) or str(WorldState.npcs[str(who)]["out"]) != "":
			continue
		for a: Variant in (FacesState.of().knows_noah[who] as Array):
			total += int(acts.get(str(a), 0))
	total += _n("notice", "suspicion", 0) * WorldState.counter("camp_suspicion")
	total += _n("notice", "witchcraft", 0) * WorldState.witchcraft
	return total


static func _plan(cycle: int, s: int) -> void:
	var d: Dictionary = ArcData.drama()
	var days: int = int(d["cycle_days"])
	var first_day: int = cycle * days + 1
	var start_step: int = (first_day - 1) * Clock.STEPS_PER_DAY
	var noticed: int = notice()
	var shape: Array = d["shape"]
	var count: int = int(shape[mini(cycle, shape.size() - 1)])
	var every: int = _n("notice", "extra_every", 0)
	if every > 0:
		count += noticed / every
	var allow: Dictionary = (d.get("allow", {}) as Dictionary).duplicate(true)
	var heavier: int = _n("notice", "heavier_from", 0)
	if heavier > 0 and noticed >= heavier:
		var pressure: Array = (allow.get("pressure", []) as Array).duplicate()
		if not pressure.has("strong"):
			pressure.append("strong")
		allow["pressure"] = pressure
	var old: Dictionary = DramaState.of().drama
	var held: Array = (old.get("held", []) as Array).duplicate()
	var done: Array = (old.get("done", []) as Array).duplicate()
	var about_from: int = _n("notice", "about_noah_from", 0)
	var last_day: int = first_day + days - 1
	# Группы: 0 — отложенные сильные, 1 — окно кончается в этом цикле, 2 — «про Ноя», 3 — остальные.
	var groups: Array = [[], [], [], []]
	var ids: Array = _pieces.keys()
	ids.sort()
	for id: Variant in ids:
		var pid: String = str(id)
		var p: Dictionary = _pieces[pid]
		var ev: Dictionary = Timeline.events.get(pid, {})
		if ev.is_empty() or (done.has(pid) and bool(ev["once"])):
			continue
		var w: Array = p["window"]
		if not w.is_empty() and (int(w[0]) > last_day or int(w[1]) < first_day):
			continue
		if bool(p["about_noah"]) and noticed < about_from:
			continue
		if not Rules.check(ev["if"]):
			continue
		var g: int = 3
		if held.has(pid):
			g = 0
		elif not w.is_empty() and int(w[1]) <= last_day:
			g = 1
		elif bool(p["about_noah"]):
			g = 2
		(groups[g] as Array).append([Rng.world_roll(pid, start_step, "drama", 1000000), pid])
	var plan: Array = []
	var per_day: Dictionary = {}
	var still_held: Array = []
	for g: int in range(groups.size()):
		var list: Array = groups[g]
		list.sort()
		for item: Variant in list:
			var pid: String = str((item as Array)[1])
			if g >= 2 and plan.size() >= count:
				break
			var at: int = _place(_pieces[pid], g, first_day, days, s, allow, per_day)
			if at < 0:
				if g == 0:
					still_held.append(pid)
				continue
			plan.append([at, pid])
			var day: int = at / Clock.STEPS_PER_DAY
			per_day[day] = int(per_day.get(day, 0)) + 1
	var inst: Dictionary = {}
	if plan.size() < count and templates_on():
		_fill(cycle, start_step, first_day, days, s, allow, per_day, noticed >= about_from, count, plan, inst)
	plan.sort()
	DramaState.of().drama = {"cycle": cycle, "notice": noticed, "plan": plan, "held": still_held, "done": done}
	if old.has("said"):
		DramaState.of().drama["said"] = old["said"]
	if not inst.is_empty():
		DramaState.of().drama["inst"] = inst


## Добить план шаблонами: по броску мира от начала цикла, у кого нашлись роли и верно if, в свой день.
static func _fill(cycle: int, start_step: int, first_day: int, days: int, s: int, allow: Dictionary,
		per_day: Dictionary, about_ok: bool, count: int, plan: Array, inst: Dictionary) -> void:
	var order: Array = []
	for tid: Variant in _templates:
		if bool((_templates[tid] as Dictionary)["about_noah"]) and not about_ok:
			continue
		order.append([Rng.world_roll(str(tid), start_step, "drama_tpl", 1000000), str(tid)])
	order.sort()
	for item: Variant in order:
		if plan.size() >= count:
			return
		var tid: String = str((item as Array)[1])
		var cast: Dictionary = cast_for(tid, start_step)
		if cast.is_empty():
			continue
		var at: int = _place(_templates[tid], 3, first_day, days, s, allow, per_day)
		if at < 0:
			continue
		var iid: String = "%s%s:%d" % [TPL, tid, cycle]
		plan.append([at, iid])
		inst[iid] = {"t": tid, "cast": cast}
		var day: int = at / Clock.STEPS_PER_DAY
		per_day[day] = int(per_day.get(day, 0)) + 1


## Роли шаблона из людей на месте: по порядку ролей, кандидаты — по броску мира; у каждого черты и
## условия роли, у всех вместе — if шаблона. Не нашлось — пусто. now — сцена прямо сейчас: роли не спят
## и стоят рядом.
static func cast_for(tid: String, start_step: int, now: bool = false) -> Dictionary:
	var tpl: Dictionary = _templates[tid]
	var people: Array = []
	for code: String in ArcData.npc_codes():
		if str(WorldState.npcs[code]["out"]) == "":
			people.append(code)
	var cast: Dictionary = {}
	if not _cast_from(tpl, tid, start_step, people, 0, cast, now):
		return {}
	return cast


## Подбор ролей с возвратом: роль i из оставшихся людей; не сложилось дальше — следующий кандидат.
static func _cast_from(tpl: Dictionary, tid: String, start_step: int, people: Array, i: int, cast: Dictionary,
		now: bool = false) -> bool:
	var roles: Array = tpl["roles"]
	if i >= roles.size():
		return _true(tpl["if"], cast)
	var role: String = str(roles[i])
	var slot: Dictionary = (tpl["cast"] as Dictionary)[role]
	var order: Array = []
	for code: Variant in people:
		if cast.values().has(code):
			continue
		order.append([Rng.world_roll(str(code), start_step, "drama_cast:%s:%s" % [tid, role], 1000000), str(code)])
	order.sort()
	for item: Variant in order:
		var code: String = str((item as Array)[1])
		var has: Array[String] = Faces.traits_of(Faces.subject_of(code))
		var fits: bool = true
		for t: Variant in slot["traits"]:
			fits = fits and has.has(str(t))
		for t: Variant in slot["not_traits"]:
			fits = fits and not has.has(str(t))
		if not fits:
			continue
		cast[role] = code
		if (not now or _together(tpl, cast)) and _true(slot["if"], cast.merged({"self": code})) \
				and _cast_from(tpl, tid, start_step, people, i + 1, cast, now):
			return true
		cast.erase(role)
	return false


## Роли сейчас могут сыграть сцену: на месте, не спят, не в бою, рядом друг с другом (и с Ноем, если нужно).
static func _together(tpl: Dictionary, cast: Dictionary) -> bool:
	var first: Vector2i = Vector2i.ZERO
	var has_first: bool = false
	for role: Variant in tpl["roles"]:
		if not cast.has(role):
			continue
		var code: String = str(cast[role])
		if not WorldState.npcs.has(code) or str(WorldState.npcs[code]["out"]) != "" \
				or WorldState.npc_state(code, "awake") != 1:
			return false
		var cell: Vector2i = WorldState.person_cell(code)
		if not has_first:
			first = cell
			has_first = true
		elif Grid.metres(first, cell) > TOGETHER:
			return false
		if bool(tpl["near_noah"]) and Grid.metres(WorldState.noah_cell(), cell) > NEAR_NOAH:
			return false
	return true


static func _true(list: Array, cast: Dictionary) -> bool:
	if list.is_empty():
		return true
	var errors: Array[String] = []
	var conds: Array[Dictionary] = _bind(list, cast, false, "", errors)
	return errors.is_empty() and Rules.check(conds)


## Шаг куска в этом цикле: день подходящей фазы (отложенным — передышка) в окне и не в прошлом;
## обязательному без такого дня — любой день окна. Нет — -1.
static func _place(p: Dictionary, group: int, first_day: int, days: int, s: int, allow: Dictionary,
		per_day: Dictionary) -> int:
	var w: Array = p["window"]
	var phases: Array = ArcData.drama()["phases"]
	var fits: Array[int] = []
	var any: Array[int] = []
	for i: int in range(days):
		var day: int = first_day + i
		var at: int = (day - 1) * Clock.STEPS_PER_DAY + int(p["minute"]) * Clock.STEPS_PER_MINUTE
		if at <= s or (not w.is_empty() and (day < int(w[0]) or day > int(w[1]))):
			continue
		any.append(at)
		var phase: String = str(phases[i])
		if group == 0:
			if phase == "rest":
				fits.append(at)  # отложенный — в передышку, какой бы силы ни был
			continue
		if (allow.get(phase, []) as Array).has(str(p["strength"])):
			fits.append(at)
	if fits.is_empty() and group == 0:
		for i: int in range(days):
			var at0: int = (first_day + i - 1) * Clock.STEPS_PER_DAY + int(p["minute"]) * Clock.STEPS_PER_MINUTE
			if at0 > s and (allow.get(str(phases[i]), []) as Array).has(str(p["strength"])):
				fits.append(at0)
	if fits.is_empty() and group == 1:
		fits = any
	var best: int = -1
	for at: int in fits:
		if best < 0 or int(per_day.get(at / Clock.STEPS_PER_DAY, 0)) < int(per_day.get(best / Clock.STEPS_PER_DAY, 0)):
			best = at
	return best


## Пришёл час кусков плана: «не добивать» сильные откладываются, остальные срабатывают при верном if.
static func _due(s: int) -> void:
	var plan: Array = DramaState.of().drama.get("plan", [])
	if plan.is_empty() or int((plan[0] as Array)[0]) > s:
		return
	var rest: Array = []
	var due: Array = []
	for entry: Variant in plan:
		(due if int((entry as Array)[0]) <= s else rest).append(entry)
	DramaState.of().drama["plan"] = rest
	for entry: Variant in due:
		var pid: String = str((entry as Array)[1])
		if pid.begins_with(TPL):
			_fire_template(pid, s)
			continue
		var ev: Dictionary = Timeline.events.get(pid, {})
		if ev.is_empty():
			continue
		if str(_pieces[pid]["strength"]) == "strong" and _spare_noah(s):
			(DramaState.of().drama["held"] as Array).append(pid)
			continue
		if not Rules.check(ev["if"]):
			continue  # условия уже не верны — обратно в общий выбор
		if bool(ev["once"]):
			(DramaState.of().drama["done"] as Array).append(pid)
		Timeline.fire(pid)


## Кусок из шаблона: роли ещё на месте, «не добивать» не мешает сильному, if верно — then и реплики.
static func _fire_template(iid: String, s: int) -> void:
	var info: Dictionary = (DramaState.of().drama.get("inst", {}) as Dictionary).get(iid, {})
	var tid: String = str(info.get("t", ""))
	if not _templates.has(tid):
		return
	var tpl: Dictionary = _templates[tid]
	var cast: Dictionary = info.get("cast", {})
	if str(tpl["strength"]) == "strong" and _spare_noah(s):
		return
	if not _together(tpl, cast) or not _true(tpl["if"], cast):
		cast = cast_for(tid, _cycle_start(), true)
		if cast.is_empty():
			_wait(iid, info, s)
			return
	var errors: Array[String] = []
	Rules.apply(_bind(tpl["then"], cast, true, "", errors))
	_reveal(tpl, cast)
	_speak(iid, tid, cast)


## Реплики сцены — вариант, до которого дошла очередь. Ной услышал — в следующий раз другой.
static func _speak(iid: String, tid: String, cast: Dictionary) -> void:
	var variants: Array = (_templates[tid] as Dictionary)["says"]
	if variants.is_empty():
		return
	var said: Dictionary = DramaState.of().drama.get("said", {})
	var count: int = int(said.get(tid, 0))
	var v: int = (Rng.world_roll(tid, 0, "drama_says", variants.size()) + count) % variants.size()
	var lines: Array = []
	for line: Dictionary in variants[v]:
		lines.append({"id": "%s_%d_%d" % [iid, v, lines.size()], "who": str(cast[line["who"]]), "text": str(line["text"]), "fact": ""})
	Perception.overhear(lines)
	for line: Dictionary in lines:
		if WorldState.heard_lines.has(line["id"]):
			said[tid] = count + 1
			DramaState.of().drama["said"] = said
			return


## Сцену сейчас некому сыграть — попробовать ещё раз чуть позже, но не дольше WAIT_MINUTES от своего часа.
static func _wait(iid: String, info: Dictionary, s: int) -> void:
	if not info.has("until"):
		info["until"] = s + WAIT_MINUTES * Clock.STEPS_PER_MINUTE
	var next: int = s + RETRY_MINUTES * Clock.STEPS_PER_MINUTE
	if next > int(info["until"]):
		return
	var plan: Array = DramaState.of().drama["plan"]
	plan.append([next, iid])
	plan.sort()


## Первый шаг текущего цикла — от него бросаются роли.
static func _cycle_start() -> int:
	return int(DramaState.of().drama["cycle"]) * int(ArcData.drama()["cycle_days"]) * Clock.STEPS_PER_DAY


## Кусок истории по чертам на глазах у Ноя — черты его участников узнаны (#440): видел — целиком,
## слышал вблизи — как слух. Учит игрока, на кого какой из пяти рычагов подействует.
static func _reveal(tpl: Dictionary, cast: Dictionary) -> void:
	for role: Variant in tpl["roles"]:
		var who: String = str(cast.get(role, ""))
		if who == "" or not WorldState.npcs.has(who):
			continue
		var seen: bool = Perception.can_see("noah", who)
		var heard: bool = Grid.metres(WorldState.noah_cell(), WorldState.person_cell(who)) <= Perception.HEAR_FULL
		if not seen and not heard:
			continue
		var subject: String = Faces.subject_of(who)
		for t: Variant in ((tpl["cast"] as Dictionary)[role] as Dictionary)["traits"]:
			if Faces.has_trait(who, str(t)):
				if seen:
					Faces.see(subject, str(t))
				else:
					Faces.hear(subject, str(t))


## Не добивать: Ной тяжело ранен или рядом только что кто-то погиб.
static func _spare_noah(s: int) -> bool:
	var wounds: int = _n("hold", "wounds", 0)
	if wounds > 0 and WorldState.noah_wounds >= wounds:
		return true
	var minutes: int = _n("hold", "death_minutes", 0)
	var reach: int = _n("hold", "death_range", 0)
	if minutes <= 0:
		return false
	var people: Array = WorldState.dead_at.keys()
	people.sort()
	for who: Variant in people:
		var at: int = int((WorldState.dead_at[who] as Dictionary).get("step", -1))
		if at >= 0 and s - at <= minutes * Clock.STEPS_PER_MINUTE \
				and Grid.metres(WorldState.person_cell(str(who)), WorldState.noah_cell()) <= reach:
			return true
	return false
