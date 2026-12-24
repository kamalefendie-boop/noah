class_name Relations
extends RefCounted
## Отношения, шаг 1 (каркас 14.12, раздел 9; #125). Каждый человек к Ною и к другим людям: доверие и
## страх (data/relations.json → trust, fear — пределы), долг — отдельная отметка (состояние debt).
## Обиды на Ноя — часть доверия. Всё в мире (FacesState.of().rel, откатывается смертью); начальные значения —
## npcs.json → to_noah {trust, fear} и relations {кто: {trust, fear}}. Поступок Ноя, который человек
## видел, сдвигает его шкалы к Ною по таблице acts с поправками на его черты; что человек видел —
## FacesState.of().knows_noah (рычаг шантажа, угроза разоблачения). Поступки узнают системы сами: удар и
## убийство (Witnesses.crime), кража, поимка, вскрытая ложь, жестокое слово, запугивание, близость,
## безделье на виду, поступок с пометкой deed.

const NOAH: String = "noah"
const SCALES: Array[String] = ["trust", "fear"]
const ACTS: Array[String] = StateSchema.RELATION_ACTS

static var _range: Dictionary = {"trust": [-3, 3], "fear": [0, 3]}


static func data() -> Dictionary:
	return ArcData.relations_data()


## Слова языка условий Отношений (реестр систем, шаг 3; #235): разбор по данным и исполнение — здесь.
## trust:кто>=N, fear:кто.другой<N (условия), trust:кто+N, fear:кто.другой-N (последствия), seen:кто.поступок.
static func register_words() -> void:
	for scale: String in SCALES:
		Rules.register_check_word(scale, _compile_scale_check, _check_scale)
		Rules.register_effect_word(scale, _compile_scale_shift, _do_scale)
	Rules.register_check_word("seen", _compile_seen, _check_seen)


## trust:кто>=N — доверие человека к Ною; trust:кто.другой>=N — к другому человеку.
static func _compile_scale_check(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var c2: Dictionary = Rules.split_compare(arg)
	if c2.is_empty() or not str(c2["rhs"]).is_valid_int():
		errors.append("%s — нужно «%s:кто<оп>число» или «%s:кто.другой<оп>число»" % [at, kind, kind])
		return {}
	var pair: Dictionary = _pair(str(c2["lhs"]), at, errors)
	if pair.is_empty():
		return {}
	return {"k": kind, "who": pair["who"], "other": pair["other"], "op": c2["op"], "value": int(str(c2["rhs"]))}


## trust:кто+N / -N (к Ною) или trust:кто.другой+N — сдвиг шкалы.
static func _compile_scale_shift(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var m2: RegExMatch = RegEx.create_from_string("^([a-z0-9_.]+)([+\\-]\\d+)$").search(arg)
	if m2 == null:
		errors.append("%s — нужно «%s:кто+N» или «%s:кто.другой-N»" % [at, kind, kind])
		return {}
	var pr: Dictionary = _pair(m2.get_string(1), at, errors)
	if pr.is_empty():
		return {}
	return {"k": kind, "who": pr["who"], "other": pr["other"], "by": int(m2.get_string(2))}


## seen:кто.поступок — человек видел за Ноем этот поступок в этой жизни.
static func _compile_seen(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var sp: PackedStringArray = arg.split(".")
	if sp.size() != 2 or not ACTS.has(sp[1]):
		errors.append("%s — нужно «seen:кто.поступок», поступки: %s" % [at, ACTS])
		return {}
	if not Rules.known(sp[0], "persons", at, "человека", errors):
		return {}
	return {"k": "seen", "who": sp[0], "act": sp[1]}


## «кто» или «кто.другой» для шкал: {who, other}, other по умолчанию — Ной.
static func _pair(text: String, at: String, errors: Array[String]) -> Dictionary:
	var parts: PackedStringArray = text.split(".")
	var who: String = parts[0]
	var other: String = parts[1] if parts.size() == 2 else NOAH
	if parts.size() > 2 or who == NOAH or not ArcData.npcs().has(who) or (other != NOAH and not ArcData.npcs().has(other)):
		errors.append("%s — нет таких людей «%s»" % [at, text])
		return {}
	return {"who": who, "other": other}


static func _check_scale(c: Dictionary) -> bool:
	return Rules.compare(value(str(c["who"]), str(c["other"]), str(c["k"])), str(c["op"]), int(c["value"]))


static func _do_scale(e: Dictionary) -> void:
	shift(str(e["who"]), str(e["other"]), str(e["k"]), int(e["by"]))


static func _check_seen(c: Dictionary) -> bool:
	return knows(str(c["who"]), str(c["act"]))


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
	var mine: Dictionary = FacesState.of().rel.get(who, {})
	if mine.has(other) and (mine[other] as Dictionary).has(scale):
		return int(mine[other][scale])
	var nd: Dictionary = ArcData.npcs().get(who, {})
	var base: Dictionary = nd.get("to_noah", {}) if other == NOAH else (nd.get("relations", {}) as Dictionary).get(other, {})
	return int(base.get(scale, 0))


static func shift(who: String, other: String, scale: String, by: int) -> void:
	if by == 0 or not WorldState.npcs.has(who):
		return
	var to: int = clampi(value(who, other, scale) + by, int(_range[scale][0]), int(_range[scale][1]))
	if not FacesState.of().rel.has(who):
		FacesState.of().rel[who] = {}
	var mine: Dictionary = FacesState.of().rel[who]
	if not mine.has(other):
		mine[other] = {}
	(mine[other] as Dictionary)[scale] = to


## Человек сейчас идёт доносить на Ноя (донос в пути, ещё не «done») — значок «доносит» (#251).
static func reporting(who: String) -> bool:
	var what: String = str(FacesState.of().reports.get(who, ""))
	return what != "" and what != "done"


## Что человек видел за Ноем в этой жизни (поступки, по разу).
static func knows(who: String, what: String) -> bool:
	return (FacesState.of().knows_noah.get(who, []) as Array).has(what)


## Поступок Ноя. victim — на ком (сдвиг victim), seen_by — кто точно видел; ещё видят все, кто сейчас
## видит Ноя (Perception.can_see), кроме спящих и выбывших. Каждый запоминает, что видел. item — что
## украл (кража, #612).
static func act(kind: String, victim: String = "", seen_by: Array = [], item: String = "") -> void:
	Forgetting.acted(kind)  # Молва забывает мелкое, не повторённое (#300)
	var table: Dictionary = (data().get("acts", {}) as Dictionary).get(kind, {})
	var saw: Array[String] = []
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) != "":
			continue
		var is_victim: bool = who == victim
		if not is_victim and not seen_by.has(who) and not Perception.can_see(who, NOAH):
			continue
		_apply(who, kind, table.get("victim" if is_victim else "seen", {}), 0)
		_remember(who, kind)
		saw.append(who)
	if kind == "theft":
		Thefts.stolen(item, saw)
	# Поступок — повод Отклику (#123): встрявшая реплика о нём разносит слух сразу. После увиденного:
	# кто видел сам, уже знает и слабее по слуху не сдвигается.
	var said: Dictionary = {"act": kind, "cell": "%d,%d" % [WorldState.noah_x, WorldState.noah_y]}
	if victim != "":
		said["who"] = victim
	Responses.record("noah_acted", said, saw)  # встревает только тот, кто видел (#329)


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
## и одному есть что рассказать другому о Ное, копят минуты вместе (FacesState.of().talk, «a|b»); набрали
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
			if Grid.metres(WorldState.person_cell(a), WorldState.person_cell(b)) > Rules.NEAR_CELLS \
					or value(a, b, "trust") < 0 or value(b, a, "trust") < 0:
				continue
			var key: String = a + "|" + b
			var minutes: int = int(FacesState.of().talk.get(key, 0)) + 1
			if minutes < need:
				kept[key] = minutes
				continue
			_tell(a, b)
			_tell(b, a)
	FacesState.of().talk = kept


static func _can_talk(who: String) -> bool:
	var n: Dictionary = WorldState.npcs[who]
	return str(n["out"]) == "" and WorldState.npc_state(who, "awake") != 0


## Что from знает о Ное, а to — нет. Новая кража — новость и для того, кто знает о прежней (#612).
static func _news(from: String, to: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in FacesState.of().knows_noah.get(from, []):
		if not knows(to, str(k)) or str(k) == "theft" and Thefts.news(from, to):
			out.append(str(k))
	return out


static func _tell(from: String, to: String) -> void:
	for k: String in _news(from, to):
		hear(to, k, from)


## Человек услышал о поступке Ноя (пересказ или встрявшая реплика): знает его и сдвигает шкалы слабее
## увиденного. Уже знает — ничего, только узнаёт о новых кражах. from — кто рассказал.
static func hear(who: String, kind: String, from: String) -> void:
	if kind == "theft":
		Thefts.tell(from, who)
	if knows(who, kind) or not ACTS.has(kind):
		return
	var weaker: int = int((data().get("rumor", {}) as Dictionary).get("weaker", 1))
	_apply(who, kind, ((data().get("acts", {}) as Dictionary).get(kind, {}) as Dictionary).get("seen", {}), weaker)
	_remember(who, kind)


## Прозвище Ноя: поступок, который знают не меньше rumor.nickname_from человек (больше всего знающих,
## при равенстве — по порядку поступков); нет — noah_name. Чистая функция мира этой жизни.
static func noah_name() -> String:
	var d: Dictionary = data()
	var need: int = int((d.get("rumor", {}) as Dictionary).get("nickname_from", 3))
	var best: String = ""
	var most: int = need - 1
	for k: String in ACTS:
		var n: int = 0
		for who: Variant in FacesState.of().knows_noah:
			if (FacesState.of().knows_noah[who] as Array).has(k) and str(WorldState.npcs[str(who)]["out"]) == "":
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
	if not FacesState.of().knows_noah.has(who):
		FacesState.of().knows_noah[who] = []
	var seen: Array = FacesState.of().knows_noah[who]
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



## «Видел, как я…» на странице «Люди» (#440): что человек знает за Ноем, словами Ноя
## (relations.json → forget.act_words), по порядку поступков. Только показ.
static func known_words(who: String) -> Array[String]:
	var words_of: Dictionary = (data().get("forget", {}) as Dictionary).get("act_words", {})
	var out: Array[String] = []
	for k: String in ACTS:
		if knows(who, k) and words_of.has(k):
			out.append(str(words_of[k]))
	return out


# --- Влияние (#125, шаг 3) ---------------------------------------------------

static func influence() -> Dictionary:
	return data().get("influence", {})


## Друг Ноя: предупредит его и не выдаст (доверие не ниже warn_trust).
static func friend(who: String) -> bool:
	return value(who, NOAH, "trust") >= int(influence().get("warn_trust", 2))


## Страх не ниже avoid_fear: человек отходит от Ноя и не ловит его (Perception._violation).
static func avoids(who: String) -> bool:
	return value(who, NOAH, "fear") >= int(influence().get("avoid_fear", 2))


## Раз в игровую минуту (после Молвы): доносы, избегание.
static func influence_minute(s: int) -> void:
	if not WorldState.combat.is_empty():
		return  # в бою не до доносов и не до прогулок
	_reports(s)
	_avoid(s)


## Донос: кто не доверяет Ною (report_trust) и знает за ним поступок из report_acts, идёт к тому, кому
## докладывают (murder.json → report_to). Дошёл — тот посылает за Ноем (Hunts, #620): за кражу его ждёт
## лесенка главного, за удар и убийство — on_report, как по докладу свидетеля. О краже, за которую уже наказали, не доносят (Thefts,
## #612): кто шёл, останавливается. Раз за жизнь (FacesState.of().reports: кто -> поступок,
## «done» — донёс). Свидетели преступления докладывают своим путём (Perception), здесь их нет.
static func _reports(s: int) -> void:
	var to: String = Witnesses.report_to()
	if to == "":
		return
	var inf: Dictionary = influence()
	for who: String in ArcData.npc_codes():
		if who == to or str(FacesState.of().reports.get(who, "")) == "done" or not Perception._active(who):
			continue
		if str(FacesState.of().reports.get(who, "")) == "theft" and not Thefts.knows(who):
			FacesState.of().reports.erase(who)  # шёл доносить, а за это уже наказали
		if not FacesState.of().reports.has(who):
			if value(who, NOAH, "trust") > int(inf.get("report_trust", -2)):
				continue
			var what: String = _report_act(who, inf.get("report_acts", []))
			if what == "":
				continue
			FacesState.of().reports[who] = what
			_warn(who)
		if not Perception._active(to):
			continue  # докладывать некому сейчас — ждёт
		var at: Vector2i = WorldState.person_cell(to)
		if Grid.metres(WorldState.person_cell(who), at) > 1:
			Witnesses.walk_to(who, at, s)
			continue
		var what_done: String = str(FacesState.of().reports[who])
		FacesState.of().reports[who] = "done"
		if what_done == "theft":
			Hunts.order(to, Hunts.THEFT, who, s)  # за Ноем посылают (#620)
		elif Witnesses.report_ready():
			Hunts.order(to, Hunts.CRIME, who, s)


static func _report_act(who: String, acts: Array) -> String:
	for a: Variant in acts:
		if not knows(who, str(a)) or str(a) == "theft" and not Thefts.knows(who):
			continue
		if str(a) != "theft" and _witness(who):
			continue  # свидетель удара или убийства уже докладывает сам (Perception)
		return str(a)
	return ""


static func _witness(who: String) -> bool:
	for m: Variant in WorldState.murders:
		if ((m as Dictionary)["witnesses"] as Array).has(who):
			return true
	return false


## Предупредит: на Ноя пошли доносить — тот, кто ему доверяет (warn_trust) и рядом (warn_distance),
## окликает его (подслушанная реплика warn_line) — Ной думает warn_thought.
static func _warn(denouncer: String) -> void:
	if Body.asleep():
		return  # спящий не слышит (#573)
	var inf: Dictionary = influence()
	var noah: Vector2i = WorldState.noah_cell()
	for who: String in ArcData.npc_codes():
		if who == denouncer or not Perception._active(who) or not friend(who):
			continue
		if Grid.metres(WorldState.person_cell(who), noah) > int(inf.get("warn_distance", 8)):
			continue
		Perception.overheard.emit(who, say(str(inf.get("warn_line", ""))))
		if not RunState.building and not RunState.simulating and str(inf.get("warn_thought", "")) != "":
			Head.noah_thought.emit("warned", str(inf["warn_thought"]))
		return


## Избегает: страх не ниже avoid_fear — Ной ближе avoid_distance клеток, человек отходит.
static func _avoid(s: int) -> void:
	var dist: int = int(influence().get("avoid_distance", 3))
	var noah: Vector2i = WorldState.noah_cell()
	for who: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[who]
		if not avoids(who) or Hunts.holds(who) or not Perception._active(who) or FacesState.of().reports.has(who) and str(FacesState.of().reports[who]) != "done":
			continue
		var here: Vector2i = WorldState.person_cell(who)
		if Grid.metres(here, noah) > dist or not (n["goto"] as Array).is_empty():
			continue
		var away: Vector2i = Schedules._away_from(here, noah, dist + 2)
		if away != here:
			n["goto"] = [away.x, away.y, s + 3 * Clock.STEPS_PER_MINUTE]


# --- Прозвища безымянным (#125, шаг 3) ---------------------------------------

## Безымянный вид (nameless.json) или вид существ из боя («kind:вид») убил Ноя или Ной пережил его угрозу —
## прозвище в голове Ноя (Head.nicknames): слово из узнанной черты вида, иначе шаблон killer / survived.
## Убийца перекрывает пережитого, обратного нет.
static func name_nameless(by: String, why: String) -> void:
	if RunState.building or RunState.simulating or by == "":
		return
	var subject: String = Faces.subject_of(by)
	var label: String = ""
	if ArcData.nameless().has(subject):
		label = str((ArcData.nameless()[subject] as Dictionary).get("label", subject))
	elif subject.begins_with("kind:"):
		label = str((ArcData.kinds().get(subject.trim_prefix("kind:"), {}) as Dictionary).get("name", ""))
	if label == "" or (Head.nicknames.has(subject) and why != "killer"):
		return
	var nn: Dictionary = data().get("nicknames_nameless", {})
	var text: String = ""
	var adjectives: Dictionary = nn.get("traits", {})
	for t: String in Faces.traits_of(subject):
		if Faces.level(subject, t) >= Faces.SEEN and adjectives.has(t):
			text = "%s %s" % [adjectives[t], label.to_lower()]
			break
	if text == "":
		text = str(nn.get(why, "{label}")).replace("{label}", label)
	Head.nicknames[subject] = text
	Head.dirty = true


## Как Ной зовёт безымянного (вид или «kind:вид»): прозвище или подпись вида; не безымянный — "".
static func nameless_name(by: String) -> String:
	var subject: String = Faces.subject_of(by)
	return str(Head.nicknames.get(subject, ""))
