class_name LifeWords
extends RefCounted
## Жизни и память словами (вынесено из hud.gd, #198): строки смертей, отметка «прошлая смерть»,
## строка факта в журнале, клякса в порченой записи, раны и копилка знаками. Только читает
## Head/WorldState/ArcData — без узлов и без состояния.


## Полураны словами: 0, ½, 1, 1½, 2.
static func wounds_text(halves: int) -> String:
	var whole: int = halves / Combat.WOUND_HALVES
	var half: bool = halves % Combat.WOUND_HALVES != 0
	if whole == 0:
		return "½" if half else "0"
	return "%d%s" % [whole, "½" if half else ""]


## Одна и та же запись на странице «Ной» и при наведении на пятно смерти.
static func death_line(d: Dictionary) -> String:
	var text: String = "«%s»" % ArcData.death_words(str(d["cause"]))
	if str(d.get("arc", Head.arc)) == Head.arc:
		var parts: PackedStringArray = []
		var place: String = place_of(int(d.get("x", -1)), int(d.get("y", -1)))
		if place != "":
			parts.append(place)
		var killer: String = Relations.nameless_name(Head.death_by_of(d))
		if killer != "":
			parts.append(killer)  # прозвище безымянного убийцы (#125)
		if not parts.is_empty():
			text += " — " + ", ".join(parts)
		for p: Dictionary in ArcData.return_points():
			if p["id"] == d.get("to", "") and str(p.get("label", "")) != "":
				text += (" — " if parts.is_empty() else ". ") + "Проснулся: " + str(p["label"])
				break
	if Head.is_breakdown(d):
		return text
	var summary: String = return_summary(d)
	return text if summary == "" else "%s (%s)" % [text, summary]


## Где умер, словами: самая маленькая зона с подписью, в которую попадает клетка.
static func place_of(x: int, y: int) -> String:
	var best: String = ""
	var best_area: int = 1 << 30
	var zones: Dictionary = ArcData.zones()
	for z: Variant in zones:
		var zd: Dictionary = zones[z]
		var r: Array = zd.get("rect", [])
		if r.size() < 4 or not zd.has("label"):
			continue
		var area: int = int(r[2]) * int(r[3])
		if x >= int(r[0]) and y >= int(r[1]) and x < int(r[0]) + int(r[2]) and y < int(r[1]) + int(r[3]) and area < best_area:
			best = str(zd["label"])
			best_area = area
	return best


## Хранится лишь последняя жизнь, в которой добавился обрывок каждой реплики.
## Вблизи реплика могла уже сложиться целиком, не меняя эту отметку.
static func new_fragment(life: int) -> bool:
	for id: String in Head.fragment_lives:
		var last: Array = Head.fragment_lives[id]
		if int(last[0]) != life or not Timeline.line_text.has(id):
			continue
		var got: Array = Head.fragments.get(id, [])
		if got.has(int(last[1])) and got.size() < str(Timeline.line_text[id]).split("|").size():
			return true
	return false


## Только последнюю запись можно прямо сопоставить с предыдущей жизнью.
## Срыв тоже меняет номер жизни. Старым записям не приписываем конкретную находку.
static func return_summary(d: Dictionary) -> String:
	var latest: bool = not Head.deaths.is_empty() and is_same(d, Head.deaths.back()) \
			and str(d.get("arc", Head.arc)) == Head.arc
	var stale: bool = bool(d.get("stale", false))
	var heavy: bool = bool(d.get("heavy", false))
	var found: String = ""
	if bool(d.get("fresh", false)):
		found = "узнал новое"
	elif latest and new_fragment(Head.total_lives - 1):
		found = "запомнил обрывок"
	# Цена — словами Ноя (решение автора 23.12.2026, #554): вдвойне тяжело — это двойной стресс.
	var cost: String = ""
	if stale:
		cost = "опять так же" + (", и ничего нового" if found == "" else "") + " — вдвойне тяжело"
	elif heavy:
		cost = "такое вдвойне тяжело"
	if found != "" and cost != "":
		return found + ", но " + cost
	return found + cost


static func return_mark() -> String:
	var d: Dictionary = Head.last_death()
	if d.is_empty() or str(d.get("arc", Head.arc)) != Head.arc:
		return ""
	var summary: String = return_summary(d)
	return "Прошлая смерть: %s." % (summary if summary != "" else "без открытия")


## Слова после возврата, голосом Ноя: что убило и что дала эта смерть; второй строкой — где и когда умер,
## где и когда проснулся.
static func return_line(d: Dictionary, step: int, wake_place: String) -> String:
	var line: String = DeathChain.how(d) + ArcData.death_words(str(d["cause"]))
	var woke: String = "Проснулся " + DayTasks.wake_words(step) + ("" if wake_place in ["", Snapshots.WAKE_LABEL] else ", " + wake_place) + "."
	if Head.is_breakdown(d):
		return line + "\n" + woke
	var summary: String = return_summary(d)
	if summary != "":
		line += " " + summary.left(1).to_upper() + summary.substr(1) + "."
	var place: String = place_of(int(d.get("x", -1)), int(d.get("y", -1)))
	var died: String = "Умер " + ("" if place == "" else place + ", ") + DayTasks.wake_words(int(d["step"])) + ". "
	return line + "\n" + died + woke


## Что закрывает клякса в испорченной записи: blur из данных, иначе первое имя (слово с большой
## буквы не в начале), иначе самое длинное слово. Только показ.
static func blot_part(text: String, blur: String) -> String:
	if blur != "" and text.contains(blur):
		return blur
	var words: PackedStringArray = text.split(" ", false)
	var longest: String = ""
	for i: int in range(words.size()):
		var w: String = words[i].strip_edges().trim_suffix(",").trim_suffix(".").trim_suffix(":").trim_suffix(";")
		if w == "":
			continue
		if i > 0 and w.substr(0, 1) != w.substr(0, 1).to_lower():
			return w
		if w.length() > longest.length():
			longest = w
	return longest


## Строка факта в журнале. Догадка, которую Ной проверил, — правка его рукой: подтвердилась —
## обведена, опровергнута — зачёркнута (раздел 8, «Проверенная догадка»). Только читает Head.
static func fact_line(f: String) -> String:
	var body: String = ArcData.fact_text(f).replace("[", "[lb]")
	if Head.corrupted.has(f):
		# Порча памяти (раздел 8; ревью избыточности B12): клякса закрывает часть записи — имя, время
		# или место; ложного текста нет, остальное читается.
		var part: String = blot_part(ArcData.fact_text(f), ArcData.fact_blur(f)).replace("[", "[lb]")
		if part != "":
			body = body.replace(part, "[bgcolor=#1b1510][color=#1b1510]%s[/color][/bgcolor]" % part)
	var text: String = body
	match str(Head.guess_marks.get(f, "")):
		"confirmed":
			text = "[b]Подтверждено[/b] · ◯ %s [i](обвёл)[/i]" % text
		"refuted":
			text = "[b]Опровергнуто[/b] · [s]%s[/s] [i](зачеркнул)[/i]" % text
		_:
			if ArcData.fact_category(f) == "guess":
				text = "[i]Не проверено[/i] · " + text
	if Knowledge.is_impossible(f):
		text += " [color=#654e38][i](в этой жизни не слышал)[/i][/color]"
	return text


## Раздел журнала по категории факта.
static func category(c: String) -> String:
	return str({"fact": "Факты", "secret": "Тайны", "routine": "Распорядок", "word": "Слова", "guess": "Догадки"}.get(c, c))


## Надпись «В этот раз — дальше» (stress.json → further_mark).
static func further_mark() -> String:
	return str(ArcData.stress_data().get("further_mark", "В этот раз — дальше"))


## Копилка словами-знаками (#120): готовые очки — «●» (больше пяти — числом), «½» — половина за бегство (#694).
static func bank_marks(points: int, half: bool = false) -> String:
	var whole: String = "●".repeat(mini(points, 5)) + ("+%d" % (points - 5) if points > 5 else "")
	return (whole + " ½").strip_edges() if half else whole
