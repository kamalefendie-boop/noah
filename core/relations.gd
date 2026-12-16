class_name Relations
extends RefCounted
## Отношения, шаг 1 (каркас 14.12, раздел 9; #125). Каждый человек к Ною и к другим людям: доверие и
## страх (data/relations.json → trust, fear — пределы), долг — отдельная отметка (состояние debt).
## Обиды на Ноя — часть доверия. Всё в мире (WorldState.rel, откатывается смертью); начальные значения —
## npcs.json → to_noah {trust, fear} и relations {кто: {trust, fear}}. Поступок Ноя, который человек
## видел, сдвигает его шкалы к Ною по таблице acts с поправками на его черты; что человек видел —
## WorldState.knows_noah (рычаг шантажа, угроза разоблачения). Поступки узнают системы сами: удар и
## убийство (Perception.crime), кража, поимка, вскрытая ложь, жестокое слово, запугивание, близость,
## безделье на виду, поступок с пометкой deed.

const NOAH: String = "noah"
const SCALES: Array[String] = ["trust", "fear"]
const ACTS: Array[String] = StateSchema.RELATION_ACTS

static var _range: Dictionary = {"trust": [-3, 3], "fear": [0, 3]}


static func data() -> Dictionary:
	return ArcData.relations_data()


static func load_arc(errors: Array[String]) -> void:
	var d: Dictionary = data()
	for sc: String in SCALES:
		var r: Array = d.get(sc, _range[sc])
		if r.size() != 2 or int(r[0]) > 0 or int(r[1]) < 0:
			errors.append("relations.json: %s — [от, до], ноль внутри" % sc)
		else:
			_range[sc] = [int(r[0]), int(r[1])]
	for a: Variant in d.get("acts", {}):
		if not ACTS.has(str(a)):
			errors.append("relations.json: нет такого поступка «%s» (бывают %s)" % [a, ACTS])
	var traits: Dictionary = ArcData.traits_catalog().get("traits", {})
	for t: Variant in d.get("traits", {}):
		if not traits.has(str(t)):
			errors.append("relations.json: traits — нет такой черты «%s» (data/traits.json)" % t)
		for a: Variant in (d["traits"][t] as Dictionary):
			if not ACTS.has(str(a)):
				errors.append("relations.json: traits.%s — нет такого поступка «%s»" % [t, a])
	for who: String in ArcData.npc_codes():
		var nd: Dictionary = ArcData.npcs()[who]
		_check_pair(nd.get("to_noah", {}), "npcs.json: %s, to_noah" % who, errors)
		var rels: Dictionary = nd.get("relations", {})
		for other: Variant in rels:
			if not ArcData.npcs().has(str(other)) or str(other) == who:
				errors.append("npcs.json: %s, relations — нет такого человека «%s»" % [who, other])
			_check_pair(rels[other], "npcs.json: %s, relations.%s" % [who, other], errors)


static func _check_pair(v: Variant, where: String, errors: Array[String]) -> void:
	if not v is Dictionary:
		errors.append("%s — {trust, fear}" % where)
		return
	for k: Variant in v:
		if not SCALES.has(str(k)):
			errors.append("%s — шкалы бывают trust и fear" % where)
		elif clampi(int(v[k]), int(_range[str(k)][0]), int(_range[str(k)][1])) != int(v[k]):
			errors.append("%s — %s вне пределов %s" % [where, k, _range[str(k)]])


## Шкала человека who к other (Ною или человеку): в мире — если менялась, иначе из данных.
static func value(who: String, other: String, scale: String) -> int:
	var mine: Dictionary = WorldState.rel.get(who, {})
	if mine.has(other) and (mine[other] as Dictionary).has(scale):
		return int(mine[other][scale])
	var nd: Dictionary = ArcData.npcs().get(who, {})
	var base: Dictionary = nd.get("to_noah", {}) if other == NOAH else (nd.get("relations", {}) as Dictionary).get(other, {})
	return int(base.get(scale, 0))


static func shift(who: String, other: String, scale: String, by: int) -> void:
	if by == 0 or not WorldState.npcs.has(who):
		return
	var to: int = clampi(value(who, other, scale) + by, int(_range[scale][0]), int(_range[scale][1]))
	if not WorldState.rel.has(who):
		WorldState.rel[who] = {}
	var mine: Dictionary = WorldState.rel[who]
	if not mine.has(other):
		mine[other] = {}
	(mine[other] as Dictionary)[scale] = to


## Что человек видел за Ноем в этой жизни (поступки, по разу).
static func knows(who: String, what: String) -> bool:
	return (WorldState.knows_noah.get(who, []) as Array).has(what)


## Поступок Ноя. victim — на ком (сдвиг victim), seen_by — кто точно видел; ещё видят все, кто сейчас
## видит Ноя (Perception.can_see), кроме спящих и выбывших. Каждый запоминает, что видел.
static func act(kind: String, victim: String = "", seen_by: Array = []) -> void:
	var table: Dictionary = (data().get("acts", {}) as Dictionary).get(kind, {})
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) != "":
			continue
		var is_victim: bool = who == victim
		if not is_victim and not seen_by.has(who) and not Perception.can_see(who, NOAH):
			continue
		_apply(who, kind, table.get("victim" if is_victim else "seen", {}), 0)
		_remember(who, kind)


## Сдвиг шкал человека к Ною по части таблицы и его чертам; weaker — насколько слабее (слух).
static func _apply(who: String, kind: String, part: Dictionary, weaker: int) -> void:
	for sc: String in SCALES:
		var by: int = int(part.get(sc, 0))
		if by == 0:
			continue
		by = signi(by) * maxi(0, absi(by) - weaker)
		if by == 0:
			continue
		for t: String in Faces.traits_of(Faces.subject_of(who)):
			by += int((((data().get("traits", {}) as Dictionary).get(t, {}) as Dictionary).get(kind, {}) as Dictionary).get(sc, 0))
		shift(who, NOAH, sc, by)


# --- Молва (#125, шаг 2) ------------------------------------------------------

## Раз в игровую минуту: двое, которые не спят, рядом и не враги (доверие друг к другу не ниже нуля),
## и одному есть что рассказать другому о Ное, копят минуты вместе (WorldState.talk, «a|b»); набрали
## rumor.talk_minutes — пересказали: слушатель знает поступок и сдвигает шкалы слабее увиденного.
## Пара без нового в счётчике не хранится — пассивный мир от Молвы не меняется.
static func on_minute() -> void:
	var rumor: Dictionary = data().get("rumor", {})
	var need: int = int(rumor.get("talk_minutes", 5))
	var codes: Array[String] = ArcData.npc_codes()
	var kept: Dictionary = {}
	for i: int in range(codes.size()):
		var a: String = codes[i]
		if not _can_talk(a):
			continue
		for j: int in range(i + 1, codes.size()):
			var b: String = codes[j]
			if not _can_talk(b) or _news(a, b).is_empty() and _news(b, a).is_empty():
				continue
			if Rules.dist(WorldState.person_cell(a), WorldState.person_cell(b)) > Rules.NEAR_CELLS \
					or value(a, b, "trust") < 0 or value(b, a, "trust") < 0:
				continue
			var key: String = a + "|" + b
			var minutes: int = int(WorldState.talk.get(key, 0)) + 1
			if minutes < need:
				kept[key] = minutes
				continue
			_tell(a, b)
			_tell(b, a)
	WorldState.talk = kept


static func _can_talk(who: String) -> bool:
	var n: Dictionary = WorldState.npcs[who]
	return str(n["out"]) == "" and WorldState.npc_state(who, "awake") != 0


## Что from знает о Ное, а to — нет.
static func _news(from: String, to: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in WorldState.knows_noah.get(from, []):
		if not knows(to, str(k)):
			out.append(str(k))
	return out


static func _tell(from: String, to: String) -> void:
	var weaker: int = int((data().get("rumor", {}) as Dictionary).get("weaker", 1))
	for k: String in _news(from, to):
		_apply(to, k, ((data().get("acts", {}) as Dictionary).get(k, {}) as Dictionary).get("seen", {}), weaker)
		_remember(to, k)


## Прозвище Ноя: поступок, который знают не меньше rumor.nickname_from человек (больше всего знающих,
## при равенстве — по порядку поступков); нет — noah_name. Чистая функция мира этой жизни.
static func noah_name() -> String:
	var d: Dictionary = data()
	var need: int = int((d.get("rumor", {}) as Dictionary).get("nickname_from", 3))
	var best: String = ""
	var most: int = need - 1
	for k: String in ACTS:
		var n: int = 0
		for who: Variant in WorldState.knows_noah:
			if (WorldState.knows_noah[who] as Array).has(k) and str(WorldState.npcs[str(who)]["out"]) == "":
				n += 1
		if n > most and (d.get("nicknames", {}) as Dictionary).has(k):
			most = n
			best = k
	if best == "":
		return str(d.get("noah_name", "Ной"))
	return str((d["nicknames"] as Dictionary)[best])


## Строка с {noah} — как люди зовут Ноя в этой жизни.
static func say(text: String) -> String:
	return text.replace("{noah}", noah_name()) if text.contains("{noah}") else text


## Строка журнала о прозвище (страница «Ной»); пусто — прозвища нет.
static func nickname_line() -> String:
	var name: String = noah_name()
	if name == str(data().get("noah_name", "Ной")):
		return ""
	return str(data().get("nickname_line", "")).replace("{name}", name)


static func _remember(who: String, kind: String) -> void:
	if not WorldState.knows_noah.has(who):
		WorldState.knows_noah[who] = []
	var seen: Array = WorldState.knows_noah[who]
	if not seen.has(kind):
		seen.append(kind)
		seen.sort()


## Как страница «Люди» пишет отношение человека к Ною (за эту жизнь, без чисел).
static func words(who: String) -> String:
	var w: Dictionary = data().get("words", {})
	var out: Array[String] = []
	for sc: String in SCALES:
		var text: String = str((w.get(sc, {}) as Dictionary).get(str(value(who, NOAH, sc)), ""))
		if text != "":
			out.append(text)
	return " ".join(out)
