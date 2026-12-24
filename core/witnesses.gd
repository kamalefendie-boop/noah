class_name Witnesses
extends RefCounted
## Убийство и нападение в лагере (раздел 9): свидетели, тело, тревога, доклад или самосуд.
## Вынесено из Perception (#436): зрение и слух остаются там, здесь — что люди делают с увиденным
## преступлением. Состояние — WorldState.murders; данные — murder.json и npcs.json → on_crime.
## Шаг — Perception.on_step раз в игровую минуту (minute), порядок прежний.

static var murder_on_found: Array[Dictionary] = []
static var murder_report_if: Array[Dictionary] = []
static var murder_on_report: Array[Dictionary] = []
static var murder_report_to: String = ""
static var murder_squad_steps: int = 0
static var murder_alarm_steps: int = 0
## Застали над телом (решение автора 23.12.2026, #506): нашёл тело и видит Ноя не дальше стольких метров —
## считает убийцей его и поступает как свидетель. 0 — правила нет.
static var red_cells: int = 0
## На крик сбегаются все на ногах не дальше стольких метров. 0 — не сбегаются.
static var gather_cells: int = 0
static var _cry: Dictionary = {}
## Кто сам наказывает за нападение или убийство, а не идёт докладывать (npcs.json → on_crime):
## код -> {assault: [эффекты], murder: [эффекты]} (разобранные).
static var on_crime: Dictionary = {}


static func load_arc(errors: Array[String]) -> void:
	var md: Dictionary = ArcData.murder_data()
	murder_on_found = Rules.compile_effects(md.get("on_found", []), "murder.json: on_found", errors)
	murder_report_if = Rules.compile_world_conditions(md.get("report_if", []), "murder.json: report_if", errors)
	murder_on_report = Rules.compile_effects(md.get("on_report", []), "murder.json: on_report", errors)
	murder_report_to = str(md.get("report_to", ""))
	if murder_report_to.begins_with("@"):
		if not Roles.ids().has(murder_report_to.substr(1)):
			errors.append("murder.json: report_to — нет роли «%s» (data/roles.json)" % murder_report_to)
	elif murder_report_to != "" and not ArcData.npcs().has(murder_report_to):
		errors.append("murder.json: report_to — нет человека «%s»" % murder_report_to)
	murder_squad_steps = maxi(1, int(md.get("squad_report_minutes", 20))) * Clock.STEPS_PER_MINUTE
	murder_alarm_steps = maxi(1, int(md.get("alarm_minutes", 30))) * Clock.STEPS_PER_MINUTE
	red_cells = maxi(0, int(md.get("red_handed_cells", 0)))
	gather_cells = maxi(0, int(md.get("gather_cells", 0)))
	_cry = md.get("cry", {})
	on_crime = {}
	for code: String in ArcData.npc_codes():
		var oc: Dictionary = (ArcData.npcs()[code] as Dictionary).get("on_crime", {})
		var compiled: Dictionary = {}
		for kind: Variant in oc:
			if str(kind) != "assault" and str(kind) != "murder":
				errors.append("npcs.json: %s on_crime — бывает assault или murder" % code)
				continue
			compiled[str(kind)] = Rules.compile_effects(oc[kind], "npcs.json: %s on_crime.%s" % [code, kind], errors)
		on_crime[code] = compiled


## Тревога в лагере (#438): нашли тело не дольше murder.json → alarm_minutes назад. Места лагеря
## на это время строже (Perception.zone_access).
static func alarm_on() -> bool:
	for m: Variant in WorldState.murders:
		var rec: Dictionary = m
		if bool(rec["found"]) and WorldState.step - int(rec.get("found_at", rec["step"])) < murder_alarm_steps:
			return true
	return false


## Слово языка условий: alarm:body — идёт тревога (нашли тело).
static func register_words() -> void:
	Rules.register_check_word("alarm", _compile_alarm, func(_c: Dictionary) -> bool: return alarm_on())


static func _compile_alarm(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if arg != "body":
		errors.append("%s — нужно «alarm:body»" % at)
		return {}
	return {"k": "alarm", "what": arg}


## Кому докладывают сейчас: murder.json → report_to, «@роль» — её носитель (#126); "" — некому.
static func report_to() -> String:
	return Roles.resolve(murder_report_to)



## Ной убил (killed) или ранил человека лагеря. victim — код из npcs.json, а безымянный
## наёмник из боя — «~имя». Свидетели — кто видел Ноя в этот миг (seen_by — кто видел в бою;
## SQUAD — безымянные из отряда), остальных проверяет зрение мира; выживший, который знает,
## кто его ударил (victim_knows), — тоже свидетель. Тело остаётся на клетке, прятать нельзя.
## Был свидетель — тело найдено сразу. Дальше свидетель (решено автором 10 декабря 2026) либо
## сам наказывает Ноя (npcs.json → on_crime: подходит и бьёт), либо идёт ногами к тому, кому
## докладывают (murder.json → report_to). Дошёл — тот посылает за Ноем (Hunts, #620), и on_report — когда
## его догнали. Пока идёт бой,
## никто не идёт. Убили свидетеля по дороге — идёт следующий; никого не осталось — доклада нет.
## Безымянные из отряда докладывают через squad_report_minutes: их не выследить.
const SQUAD: String = "squad"


static func crime(victim: String, cell: Vector2i, killed: bool, seen_by: Array = [], victim_knows: bool = true) -> void:
	var s: int = WorldState.step
	var witnesses: Array = []
	if seen_by.has(SQUAD):
		witnesses.append(SQUAD)
	if not killed and victim_knows and victim.begins_with("~") and not witnesses.has(SQUAD):
		witnesses.append(SQUAD)
	for code: String in ArcData.npc_codes():
		if code == victim:
			if not killed and victim_knows:
				witnesses.append(code)
			continue
		if seen_by.has(code) or (not in_combat(code) and Perception.can_see(code, "noah")):
			witnesses.append(code)
	var rec: Dictionary = {"who": victim, "x": cell.x, "y": cell.y, "step": s, "killed": killed,
			"witnesses": witnesses, "found": false, "report_at": 0}
	WorldState.murders.append(rec)
	Trace.write("crime", [victim, killed, witnesses])
	Relations.act("murder" if killed else "assault", "" if killed else victim, witnesses)  # отношения (#125)
	if witnesses.is_empty():
		return
	rec["report_at"] = s + murder_squad_steps  # >0 — свидетели ещё не ответили
	if killed:
		_alarm(rec, str(witnesses[0]), s)


static func in_combat(code: String) -> bool:
	return WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code)


## Раз в минуту: кто-то увидел тело — тревога; срок вышел и свидетель жив — доклад.
static func minute(s: int) -> void:
	for m: Variant in WorldState.murders:
		var rec: Dictionary = m
		if bool(rec["killed"]) and not bool(rec["found"]):
			var body: Vector2i = Vector2i(int(rec["x"]), int(rec["y"]))
			for code: String in ArcData.npc_codes():
				if Perception._active(code) and not in_combat(code) \
						and Perception.can_see_cell(WorldState.person_cell(code), WorldState.person_dir(code), body):
					if red_cells > 0 and Grid.metres(body, WorldState.noah_cell()) <= red_cells and Perception.can_see(code, "noah"):
						(rec["witnesses"] as Array).append(code)
						rec["report_at"] = s + murder_squad_steps
						Relations.act("murder", "", [code])
					_alarm(rec, code, s)
					break
		if int(rec["report_at"]) > 0 and WorldState.combat.is_empty():
			_witness_acts(rec, s)


## Свидетель отвечает: сам наказывает (идёт к Ною) или идёт докладывать. Раз в минуту.
static func _witness_acts(rec: Dictionary, s: int) -> void:
	var kind: String = "murder" if bool(rec["killed"]) else "assault"
	var actor: String = ""
	var squad: bool = false
	for w: Variant in rec["witnesses"]:
		if str(w) == SQUAD:
			squad = true
		elif actor == "" and Perception._active(str(w)):
			actor = str(w)
	if actor == "":
		var anyone_left: bool = squad
		for w: Variant in rec["witnesses"]:
			if str(w) != SQUAD and str(WorldState.npcs[str(w)]["out"]) == "":
				anyone_left = true  # спит, но жив — проснётся и пойдёт
		if not anyone_left:
			rec["report_at"] = -1  # свидетели не дожили — докладывать некому
		elif squad and s >= int(rec["report_at"]) and report_ready():
			var told: String = report_to()
			if told != "" and Perception._active(told):
				rec["report_at"] = -1
				Hunts.order(told, Hunts.CRIME, "", s, Vector2i(int(rec["x"]), int(rec["y"])))
		return
	var own: Dictionary = on_crime.get(actor, {})
	var here: Vector2i = WorldState.person_cell(actor)
	if own.has(kind):
		# Наказывает сам: подходит к Ною и бьёт.
		if Grid.metres(here, WorldState.noah_cell()) <= 1:
			rec["report_at"] = -1
			Rules.apply(own[kind])
		else:
			walk_to(actor, WorldState.noah_cell(), s)
		return
	var boss: String = report_to()
	if boss == "" or not Perception._active(boss):
		return  # докладывать некому сейчас (роль пуста — смута) — ждёт
	var to: Vector2i = WorldState.person_cell(boss)
	if actor == boss or Grid.metres(here, to) <= 1:
		if report_ready():
			rec["report_at"] = -1
			Hunts.order(boss, Hunts.CRIME, actor, s, Vector2i(int(rec["x"]), int(rec["y"])))  # за Ноем посылают (#620)
	else:
		walk_to(actor, to, s)


static func report_ready() -> bool:
	return Rules.check(murder_report_if)


## Человек идёт к клетке (поверх распорядка, путь — раз в минуту).
static func walk_to(code: String, cell: Vector2i, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var old: Array = n["goto"]
	if old.is_empty() or int(old[0]) != cell.x or int(old[1]) != cell.y:
		n["entry"] = -3  # цель сдвинулась — проложить путь заново
	n["goto"] = [cell.x, cell.y, s + 2 * Clock.STEPS_PER_MINUTE]


## Тело нашли: все, кто на ногах, настороже, начинается розыск (murder.json → on_found).
static func _alarm(rec: Dictionary, finder: String, s: int) -> void:
	rec["found"] = true
	rec["found_at"] = s
	for code: String in ArcData.npc_codes():
		if Perception._active(code):
			var n: Dictionary = WorldState.npcs[code]
			(n["states"] as Dictionary)["alert"] = 1
			n["alert_until"] = maxi(int(n["alert_until"]), s + murder_alarm_steps)
	var blamed: bool = (rec["witnesses"] as Array).has(finder)
	if finder != SQUAD and not _cry.is_empty():
		Perception.overhear([{"id": "cry_%s" % finder, "who": finder, "fact": "",
				"text": str(_cry.get("noah" if blamed else "body", ""))}])
	if gather_cells > 0:
		var body: Vector2i = Vector2i(int(rec["x"]), int(rec["y"]))
		for code: String in ArcData.npc_codes():
			if code != finder and Perception._active(code) and not in_combat(code) \
					and Grid.metres(WorldState.person_cell(code), body) <= gather_cells:
				Perception.investigate(code, body, s, "body")
	Rules.apply(murder_on_found)
	Errands.stop_auto("alarm")
	Perception.body_found.emit(finder, str(rec["who"]))
