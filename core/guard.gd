class_name Guard
extends RefCounted
## Сторож каркаса при загрузке данных (каркас 14.12; #139, #181): чтобы привязки к сюжету не вернулись.
## Каждое правило включено, когда закрыта задача, которая убрала эту привязку из систем. Нарушения
## заглушек (тестовая арка) — ошибки загрузки; у арки игры — список для перевода на каркас
## (World.legacy, проверка наполнения в test_demo_arc «ждёт», пока серую арку не перевели, #129).
##
## Правила: important у факта (#120), set_points / n_rule / farther у точек возврата (#117),
## offered_on: death:… и requires: fact:… у навыка (#120), crisis и rescue у события (#135, #141),
## killer у причины смерти (#116), die: в событии по часам — с at или с time: в when (#116, #135),
## код человека с ролью в murder.json → report_to и npcs.json → snitch.to (#126),
## прежнее имя стороны своих «camp» в combats/*.json — ключ, side, attacker; нет catches.json → offer,
## когда кто-то берёт откуп (#138).


static func check() -> Array[String]:
	var out: Array[String] = []
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		if fd.has("important"):
			out.append("facts.json: %s — important устарел: облегчения за важный факт нет (#120)" % fd.get("id", "?"))
	var rp: Variant = ArcData.load_json("return_points.json")
	for key: String in ["set_points", "n_rule", "farther"]:
		if rp is Dictionary and (rp as Dictionary).has(key):
			out.append("return_points.json: %s устарел — возврат в предпоследнее пробуждение (#117)" % key)
	var skills: Dictionary = ArcData.skills()
	for sid: Variant in skills:
		var sd: Dictionary = skills[sid]
		for o: Variant in sd.get("offered_on", []):
			if str(o).begins_with("death:"):
				out.append("skills.json: %s — offered_on «%s»: карты по способу смерти (way:) или пережитому (survived:), не по причине (#120)" % [sid, o])
		for r: Variant in sd.get("requires", []):
			if str(r).begins_with("fact:"):
				out.append("skills.json: %s — requires «%s»: учитель — человек с умением (teacher), не сюжетный факт (#120)" % [sid, r])
	for e: Variant in ArcData.events():
		var ed: Dictionary = e
		for key: String in ["crisis", "rescue"]:
			if ed.has(key):
				out.append("events.json: %s — %s устарел: %s" % [ed.get("id", "?"), key,
						"конец арки — условием на мир, outcomes.json → end (#135)" if key == "crisis" else "спасение — по миру (#141)"])
		if _by_clock(ed) and _kills(ed):
			out.append("events.json: %s — die: по часам: смерть — от систем (бой, яд, поимка, место) или по условию на мир, событие по времени только меняет мир (#116, #135)" % ed.get("id", "?"))
	var causes: Dictionary = ArcData.death_causes()
	for c: Variant in causes:
		if (causes[c] as Dictionary).has("killer"):
			out.append("deaths.json: %s — killer устарел: исполнителя даёт система, что убила, или die:/wound: третьим полем (#116)" % c)
	var report_to: String = str(ArcData.murder_data().get("report_to", ""))
	if _role_of(report_to) != "":
		out.append("murder.json: report_to «%s» — у человека есть роль, ссылайся на неё: «@%s» (#126)" % [report_to, _role_of(report_to)])
	var npcs: Dictionary = ArcData.npcs()
	for code: Variant in npcs:
		var sn: Variant = (npcs[code] as Dictionary).get("snitch")
		if not sn is Dictionary:
			continue
		var to: String = str((sn as Dictionary).get("to", ""))
		if _role_of(to) != "":
			out.append("npcs.json: %s — snitch.to «%s»: у человека есть роль, ссылайся на неё: «@%s» (#126)" % [code, to, _role_of(to)])
	if not ArcData.catches_data().has("offer"):
		for code: Variant in npcs:
			if (npcs[code] as Dictionary).has("bribe"):
				out.append("catches.json: нет offer — тексты окна откупа задаёт арка, в коде только нейтральные (#138)")
				break
	var combats: Dictionary = ArcData.combats()
	for cid: Variant in combats:
		var cd: Dictionary = combats[cid]
		var old: bool = cd.has(Combat.LEGACY_OURS) or str(cd.get("attacker", "")) == Combat.LEGACY_OURS
		for u: Variant in cd.get("units", []):
			if u is Dictionary and str((u as Dictionary).get("side", "")) == Combat.LEGACY_OURS:
				old = true
		if old:
			out.append("combats/%s.json — сторона «%s» устарела: своих зовут «%s» (ключ, side, attacker; #138)" % [cid, Combat.LEGACY_OURS, Combat.OURS])
	# Аудит В9: смерть в бою от неизвестного — настоящая причина, у бойцов лагеря — своя.
	if str((ArcData.load_json("deaths.json") as Dictionary).get("combat_fallback", "")) == "":
		out.append("deaths.json: нет combat_fallback — смерть в бою от неизвестного уходит в отладочную причину (аудит В9)")
	for who: String in ArcData.npc_codes():
		var nd: Dictionary = ArcData.npcs()[who]
		if bool(nd.get("fighter", false)) and not nd.has("cause") and not nd.has("wake_kills"):
			out.append("npcs.json: %s — боец без cause: его удар по Ною — отладочная причина (аудит В9)" % who)
	return out


## Событие идёт по часам: своё время at или условие time: в when.
static func _by_clock(ed: Dictionary) -> bool:
	if ed.has("at"):
		return true
	for c: Variant in ed.get("when", []):
		if str(c).begins_with("time:"):
			return true
	return false


## В какой-нибудь ветке события смерть Ноя (die:).
static func _kills(ed: Dictionary) -> bool:
	var branches: Array = [ed.get("then", []), ed.get("else", [])]
	for b: Variant in ed.get("else_if", []):
		if b is Dictionary:
			branches.append((b as Dictionary).get("then", []))
	for list: Variant in branches:
		if not list is Array:
			continue
		for fx: Variant in list:
			if str(fx).begins_with("die:"):
				return true
	return false


## Первая роль человека, если ссылка — код человека с ролью (npcs.json → roles); иначе "".
static func _role_of(ref: String) -> String:
	if ref == "" or ref.begins_with("@") or not ArcData.npcs().has(ref):
		return ""
	var roles: Variant = (ArcData.npcs()[ref] as Dictionary).get("roles", [])
	if roles is Array and not (roles as Array).is_empty():
		return str((roles as Array)[0])
	return ""
