class_name Guard
extends RefCounted
## Сторож каркаса при загрузке данных (каркас 14.12; #139): чтобы привязки к сюжету не вернулись.
## Каждое правило включено, когда закрыта задача, которая убрала эту привязку из систем. Нарушения
## заглушек (тестовая арка) — ошибки загрузки; у арки игры — список для перевода на каркас
## (World.legacy, проверка наполнения в test_demo_arc «ждёт», пока серую арку не перевели, #129).
##
## Включено: important у факта (#120), set_points / n_rule / farther у точек возврата (#117),
## offered_on: death:… и requires: fact:… у навыка (#120), crisis и rescue у события (#135, #141).
## Позже (нужно переписать заглушки, их снимки и пути): killer у причины смерти (#116), die: в событии
## со временем at (#135), код человека вместо роли в report_to и snitch.to (#126).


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
	return out
