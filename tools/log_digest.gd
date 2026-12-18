class_name LogDigest
extends RefCounted
## Сводка логов тестеров (#378). Читает присланное — папки session_logs и архивы «Сообщить об ошибке»
## (по папке или архиву на тестера) — и пишет одну сводку: время, жизни и смерти, выборы в разговорах
## со временем раздумий, карты, срывы, выходы, бездействие, меню. Ничего не отправляет и не меняет.
## Запуск — tools/log_summary.gd. Без состояния: всё на входе и на выходе.

## «Быстрый» ответ — как в логе (SessionLog.QUICK_SAY_MS).
const QUICK_S: float = 2.0


## Все сессии в папке: {тестер: {имя файла: [строки]}}. Тестер — папка или архив первого уровня;
## файлы прямо в корне — тестер «без имени». Одна сессия из папки и из архива считается один раз.
static func collect(root: String) -> Dictionary:
	var out: Dictionary = {}
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return out
	for f: String in dir.get_files():
		var path: String = root.path_join(f)
		if f.ends_with(".zip"):
			_add_zip(out, f.get_basename(), path)
		elif f.ends_with(".jsonl"):
			_add(out, "без имени", f, FileAccess.get_file_as_string(path))
	for d: String in dir.get_directories():
		_walk(out, d, root.path_join(d))
	return out


static func _walk(out: Dictionary, tester: String, path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".jsonl"):
			_add(out, tester, f, FileAccess.get_file_as_string(path.path_join(f)))
		elif f.ends_with(".zip"):
			_add_zip(out, tester, path.path_join(f))
	for d: String in dir.get_directories():
		_walk(out, tester, path.path_join(d))


static func _add_zip(out: Dictionary, tester: String, path: String) -> void:
	var zip: ZIPReader = ZIPReader.new()
	if zip.open(path) != OK:
		return
	for entry: String in zip.get_files():
		if entry.ends_with(".jsonl"):
			_add(out, tester, entry.get_file(), zip.read_file(entry).get_string_from_utf8())
	zip.close()


static func _add(out: Dictionary, tester: String, file: String, text: String) -> void:
	var lines: Array[Dictionary] = []
	for l: String in text.split("\n", false):
		var parsed: Variant = JSON.parse_string(l)
		if parsed is Dictionary:
			lines.append(parsed)
	if lines.is_empty():
		return
	if not out.has(tester):
		out[tester] = {}
	(out[tester] as Dictionary)[file] = lines


## Числа сводки из собранного. Строки «Повторить путь» (replay) в выборы не идут.
static func digest(sessions: Dictionary) -> Dictionary:
	var testers: Array = []
	var says: Dictionary = {}  # "диалог · ответ" → {n, react, quick, who}
	var cards: Dictionary = {}  # навык → {offered, taken, blind, think, think_n}
	var deaths: Dictionary = {}  # причина → {n, life}
	var screens: Dictionary = {}
	var exits: Dictionary = {}
	var menu: Dictionary = {}
	var totals: Dictionary = {"breakdowns": 0, "voluntary": 0, "bd_think": 0.0, "bd_think_n": 0,
			"idle": 0, "idle_s": 0.0, "first_input": 0.0, "first_input_n": 0}
	var names: Array = sessions.keys()
	names.sort()
	for tester: String in names:
		var files: Dictionary = sessions[tester]
		var row: Dictionary = {"tester": tester, "sessions": files.size(), "minutes": 0.0, "deaths": 0,
				"breakdowns": 0, "life_s": 0.0, "arc_end": "", "build": ""}
		var file_names: Array = files.keys()
		file_names.sort()
		for file: String in file_names:
			var lines: Array = files[file]
			row["minutes"] = float(row["minutes"]) + float((lines[-1] as Dictionary).get("t", 0.0)) / 60.0
			for line: Dictionary in lines:
				_take(line, row, says, cards, deaths, screens, exits, menu, totals, tester)
		testers.append(row)
	return {"testers": testers, "says": says, "cards": cards, "deaths": deaths, "screens": screens,
			"exits": exits, "menu": menu, "totals": totals}


static func _take(line: Dictionary, row: Dictionary, says: Dictionary, cards: Dictionary, deaths: Dictionary,
		screens: Dictionary, exits: Dictionary, menu: Dictionary, totals: Dictionary, tester: String) -> void:
	var kind: String = str(line.get("kind", ""))
	var replay: bool = bool(line.get("replay", false))
	match kind:
		"session_start":
			row["build"] = str(line.get("build", row["build"]))
		"death":
			row["deaths"] = int(row["deaths"]) + 1
			row["life_s"] = float(row["life_s"]) + float(line.get("life_s", 0.0))
			var cause: String = str(line.get("cause", "?"))
			var d: Dictionary = deaths.get(cause, {"n": 0, "life": 0.0})
			d["n"] = int(d["n"]) + 1
			d["life"] = float(d["life"]) + float(line.get("life_s", 0.0))
			deaths[cause] = d
		"breakdown":
			row["breakdowns"] = int(row["breakdowns"]) + 1
			totals["breakdowns"] = int(totals["breakdowns"]) + 1
			if bool(line.get("voluntary", false)):
				totals["voluntary"] = int(totals["voluntary"]) + 1
			if line.has("think_s"):
				totals["bd_think"] = float(totals["bd_think"]) + float(line["think_s"])
				totals["bd_think_n"] = int(totals["bd_think_n"]) + 1
		"arc_end":
			row["arc_end"] = str(line.get("outcome", ""))
		"say":
			if replay:
				return
			var key: String = "%s · %s" % [str(line.get("dialogue", "")), str(line.get("option", ""))]
			var s: Dictionary = says.get(key, {"n": 0, "react": 0.0, "quick": 0, "who": {}})
			s["n"] = int(s["n"]) + 1
			var react: float = float(line.get("react_s", 0.0))
			s["react"] = float(s["react"]) + react
			if react < QUICK_S:
				s["quick"] = int(s["quick"]) + 1
			(s["who"] as Dictionary)[tester] = true
			says[key] = s
		"cards":
			for c: Variant in line.get("cards", []):
				if c is Dictionary:
					var skill: String = str((c as Dictionary).get("skill", "?"))
					var k: Dictionary = _card(cards, skill)
					k["offered"] = int(k["offered"]) + 1
		"card_taken":
			var k: Dictionary = _card(cards, str(line.get("skill", "?")))
			k["taken"] = int(k["taken"]) + 1
			if bool(line.get("blind", false)):
				k["blind"] = int(k["blind"]) + 1
			if line.has("think_s"):
				k["think"] = float(k["think"]) + float(line["think_s"])
				k["think_n"] = int(k["think_n"]) + 1
		"screen_time":
			var secs: Variant = line.get("seconds", {})
			if secs is Dictionary:
				for screen: String in secs:
					screens[screen] = float(screens.get(screen, 0.0)) + float((secs as Dictionary)[screen])
		"exit":
			var where: String = str(line.get("screen", "?"))
			exits[where] = int(exits.get(where, 0)) + 1
		"idle_end":
			totals["idle"] = int(totals["idle"]) + 1
			totals["idle_s"] = float(totals["idle_s"]) + float(line.get("seconds", 0.0))
		"death_first_input":
			totals["first_input"] = float(totals["first_input"]) + float(line.get("after_s", 0.0))
			totals["first_input_n"] = int(totals["first_input_n"]) + 1
		"menu":
			var what: String = str(line.get("what", "?")) + ("" if not line.has("by") else " (" + str(line["by"]) + ")")
			menu[what] = int(menu.get(what, 0)) + 1


static func _card(cards: Dictionary, skill: String) -> Dictionary:
	if not cards.has(skill):
		cards[skill] = {"offered": 0, "taken": 0, "blind": 0, "think": 0.0, "think_n": 0}
	return cards[skill]


## Сводка текстом (Markdown): таблицы открываются в любом редакторе и на GitHub.
static func markdown(d: Dictionary) -> String:
	var out: PackedStringArray = ["# Сводка логов тестеров", ""]
	out.append("## Тестеры")
	out.append("| Тестер | Сессий | Минут | Смертей | Средняя жизнь, с | Срывов | Конец арки | Сборка |")
	out.append("|---|---|---|---|---|---|---|---|")
	for r: Dictionary in d["testers"]:
		out.append("| %s | %d | %.0f | %d | %s | %d | %s | %s |" % [r["tester"], int(r["sessions"]), float(r["minutes"]),
				int(r["deaths"]), _avg(float(r["life_s"]), int(r["deaths"])), int(r["breakdowns"]),
				str(r["arc_end"]) if str(r["arc_end"]) != "" else "—", r["build"]])
	out.append("")
	out.append("## Где проводят время (все тестеры)")
	out.append("| Экран | Минут | Доля |")
	out.append("|---|---|---|")
	var screens: Dictionary = d["screens"]
	var all_s: float = 0.0
	for s: String in screens:
		all_s += float(screens[s])
	for s: String in _by_value(screens):
		out.append("| %s | %.1f | %d%% |" % [s, float(screens[s]) / 60.0, roundi(100.0 * float(screens[s]) / maxf(all_s, 0.001))])
	out.append("")
	out.append("## Смерти по причине")
	out.append("| Причина | Сколько | Средняя жизнь, с |")
	out.append("|---|---|---|")
	var deaths: Dictionary = d["deaths"]
	for cause: String in _by_key(deaths, "n"):
		var x: Dictionary = deaths[cause]
		out.append("| %s | %d | %s |" % [cause, int(x["n"]), _avg(float(x["life"]), int(x["n"]))])
	var t: Dictionary = d["totals"]
	out.append("")
	out.append("После смерти до первого нажатия — в среднем %s с." % _avg(float(t["first_input"]), int(t["first_input_n"])))
	out.append("")
	out.append("## Ответы в разговорах")
	out.append("Думал — секунд от появления вариантов до ответа; быстро — меньше %d с." % int(QUICK_S))
	out.append("")
	out.append("| Разговор · ответ | Раз | Тестеров | Думал, с | Быстро |")
	out.append("|---|---|---|---|---|")
	var says: Dictionary = d["says"]
	var keys: Array = says.keys()
	keys.sort()
	for key: String in keys:
		var s: Dictionary = says[key]
		out.append("| %s | %d | %d | %s | %d |" % [key, int(s["n"]), (s["who"] as Dictionary).size(),
				_avg(float(s["react"]), int(s["n"])), int(s["quick"])])
	out.append("")
	out.append("## Карты развития")
	out.append("| Навык | Предложено | Взято | Вслепую | Думал, с |")
	out.append("|---|---|---|---|---|")
	var cards: Dictionary = d["cards"]
	for skill: String in _by_key(cards, "taken"):
		var c: Dictionary = cards[skill]
		out.append("| %s | %d | %d | %d | %s |" % [skill, int(c["offered"]), int(c["taken"]), int(c["blind"]),
				_avg(float(c["think"]), int(c["think_n"]))])
	out.append("")
	out.append("## Срывы")
	out.append("Всего %d, из них добровольных %d. Над глубиной думали в среднем %s с." % [int(t["breakdowns"]),
			int(t["voluntary"]), _avg(float(t["bd_think"]), int(t["bd_think_n"]))])
	out.append("")
	out.append("## Выходы из игры — на каком экране")
	out.append("| Экран | Сколько |")
	out.append("|---|---|")
	var exits: Dictionary = d["exits"]
	for s: String in _by_value(exits):
		out.append("| %s | %d |" % [s, int(exits[s])])
	out.append("")
	out.append("## Бездействие")
	out.append("Отходили от игры больше минуты: %d раз, в среднем на %s с." % [int(t["idle"]),
			_avg(float(t["idle_s"]), int(t["idle"]))])
	var menu: Dictionary = d["menu"]
	if not menu.is_empty():
		out.append("")
		out.append("## Меню и пауза")
		out.append("| Что нажато | Сколько |")
		out.append("|---|---|")
		for what: String in _by_value(menu):
			out.append("| %s | %d |" % [what, int(menu[what])])
	out.append("")
	return "\n".join(out)


static func _avg(sum: float, n: int) -> String:
	return "—" if n <= 0 else "%.1f" % (sum / float(n))


## Ключи по убыванию числа, при равенстве — по алфавиту (сводка одна и та же при каждом запуске).
static func _by_value(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		return float(d[a]) > float(d[b]) or (float(d[a]) == float(d[b]) and str(a) < str(b)))
	return keys


static func _by_key(d: Dictionary, field: String) -> Array:
	var keys: Array = d.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		var x: float = float((d[a] as Dictionary)[field])
		var y: float = float((d[b] as Dictionary)[field])
		return x > y or (x == y and str(a) < str(b)))
	return keys
