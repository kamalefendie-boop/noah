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

const PHASES: Array[String] = ["rest", "pressure", "crisis"]
const STRENGTHS: Array[String] = ["light", "medium", "strong"]
const PIECE_KEYS: Array[String] = ["strength", "time", "window", "about_noah"]
const DRAMA_KEYS: Array[String] = ["cycle_days", "phases", "allow", "shape", "notice", "hold"]
const NOTICE_KEYS: Array[String] = ["acts", "suspicion", "witchcraft", "extra_every", "about_noah_from", "heavier_from"]
const HOLD_KEYS: Array[String] = ["wounds", "death_minutes", "death_range"]

## Куски: id -> {strength, minute (минута дня), window [с, по] или [], about_noah}; порядок — по id.
static var _pieces: Dictionary = {}
static var _on: bool = false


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
			var at: int = _place(pid, g, first_day, days, s, allow, per_day)
			if at < 0:
				if g == 0:
					still_held.append(pid)
				continue
			plan.append([at, pid])
			var day: int = at / Clock.STEPS_PER_DAY
			per_day[day] = int(per_day.get(day, 0)) + 1
	plan.sort()
	DramaState.of().drama = {"cycle": cycle, "notice": noticed, "plan": plan, "held": still_held, "done": done}


## Шаг куска в этом цикле: день подходящей фазы (отложенным — передышка) в окне и не в прошлом;
## обязательному без такого дня — любой день окна. Нет — -1.
static func _place(pid: String, group: int, first_day: int, days: int, s: int, allow: Dictionary,
		per_day: Dictionary) -> int:
	var p: Dictionary = _pieces[pid]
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
				and Rules.dist(WorldState.person_cell(str(who)), WorldState.noah_cell()) <= reach:
			return true
	return false
