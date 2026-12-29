class_name Gossip
extends RefCounted
## Сплетни (#279, решение автора 17.12, вариант Б): рычаг Ноя в смуте. Доверие людей друг к другу
## (Relations, шкалы к другому человеку) двигают дела людей, слухи о них и слова Ноя. Шаг 1: дела
## людей, правдивый слух Ноя, Молва о людях цепочкой. Данные — data/gossip.json (общие), числа сдвигов —
## relations.json → acts.<поступок>.seen и traits (как за поступки Ноя), слабее по слуху — rumor.weaker.
##
## - Дело человека — последствие в данных did:кто.поступок (поступки — StateSchema.RELATION_ACTS).
##   Кто видит его в этот миг (Perception.can_see), знает; доверие видевшего к нему сдвигается.
##   Ной тоже знает, если видел.
## - Правдивый слух: в разговоре на первом узле есть ответ gossip.json → open; за ним — дела людей,
##   которые Ной видел (кроме дел самого собеседника). Собеседник верит, если доверяет Ною не ниже
##   believe_trust: знает дело и сдвигает доверие слабее увиденного на told_weaker.
## - Молва о людях: как Молва о Ное (Relations.on_minute) — двое рядом, не спят, не враги, копят
##   rumor.talk_minutes, пересказывают друг другу, что знают о других (не о самом слушателе).
## - Наговор (шаг 2): «Наговорить на…» → человек → поступок из slander_acts. Верит — как правдивому.
##   Собеседник и тот, на кого наговорил, пробыли рядом LIE_EXPOSE_MINUTES (как ложь об источнике,
##   Dialogues) — ложь вскрылась: сдвиг доверия к оговорённому возвращается, дело забыто, а у Ноя —
##   поступок lie_exposed (собеседник — жертва). Кому собеседник успел пересказать, те помнят.
## - Заступничество (шаг 2): «Заступиться за…» → человек. Собеседник, который доверяет Ною не ниже
##   vouch_trust, доверяет ему на vouch_shift больше.
## - Подстава (шаг 3): у Ноя в руках или в кармане чужая вещь (items.json → search: theft), он рядом
##   с человеком, который его не видит, — кнопка «Подсунуть» (b:frame:<кто>). Вещь пропадает. Кто
##   видит того человека, но не видит Ноя, — видел кражу (как did:кто.theft); кто видел Ноя, — видел
##   его поступок deed.
## - Прошлая жизнь (#279): дела, которые Ной видел, голова помнит во всех жизнях арки (Head.seen_deeds).
##   Рассказать о деле, которого в этой жизни не видел, — невозможное знание: собеседник спрашивает
##   «Откуда знаешь?»; соврать с источником (ложь может вскрыться) или промолчать (witchcraft +1).
## Всё — в мире (GossipState), откатывается смертью. Систем сюжет не видит: кто и что сделал — только из данных.

const FILE: String = "res://data/gossip.json"
const NODE: String = "gossip"
const OPEN: String = "gossip.open"
const BACK: String = "gossip.back"
const TELL: String = "gossip.tell."
const SLANDER: String = "gossip.slander"
const LIE: String = "gossip.lie."
const VOUCH: String = "gossip.vouch"
const FOR: String = "gossip.for."
const HOW: String = "gossip.how."
const SRC: String = "gossip.src."
const SILENT: String = "gossip.silent."

static var _d: Dictionary = {}


static func data() -> Dictionary:
	return _d


static func load_arc(errors: Array[String]) -> void:
	_d = {}
	var raw: Variant = ArcData.load_json(FILE)
	if not raw is Dictionary:
		errors.append("gossip.json: не прочитать")
		return
	for k: Variant in (raw as Dictionary):
		if not str(k).begins_with("_"):
			_d[str(k)] = (raw as Dictionary)[k]
	for k: String in ["open", "ask", "tell", "back", "slander", "slander_who", "slander_what", "vouch", "vouch_who",
			"vouch_for", "frame"]:
		if str(_d.get(k, "")) == "":
			errors.append("gossip.json: нет строки «%s»" % k)
	for k: String in ["believe_trust", "told_weaker", "vouch_trust", "vouch_shift"]:
		if not (_d.get(k, null) is float or _d.get(k, null) is int):
			errors.append("gossip.json: %s — нужно целое" % k)
	for a: Variant in _d.get("slander_acts", []):
		if not Relations.ACTS.has(str(a)):
			errors.append("gossip.json: slander_acts — нет такого поступка «%s»" % a)
	var acts: Dictionary = _d.get("acts", {})
	for a: String in Relations.ACTS:
		if str(acts.get(a, "")) == "":
			errors.append("gossip.json: acts.%s — нет слов о поступке" % a)
	for a: Variant in acts:
		if not Relations.ACTS.has(str(a)):
			errors.append("gossip.json: acts — нет такого поступка «%s»" % a)


## did:кто.поступок (последствие) и knows_of:кто.о_ком.поступок (условие; кто — человек или noah).
static func register_words() -> void:
	Rules.register_effect_word("did", _compile_did, _do_did)
	Rules.register_check_word("knows_of", _compile_knows_of, _check_knows_of)


static func _compile_did(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var sp: PackedStringArray = arg.split(".")
	if sp.size() != 2 or not Relations.ACTS.has(sp[1]):
		errors.append("%s — нужно «did:кто.поступок», поступки: %s" % [at, Relations.ACTS])
		return {}
	if not ArcData.npcs().has(sp[0]):
		errors.append("%s — нет такого человека «%s»" % [at, sp[0]])
		return {}
	return {"k": "did", "who": sp[0], "act": sp[1]}


static func _do_did(e: Dictionary) -> void:
	did(str(e["who"]), str(e["act"]))


static func _compile_knows_of(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var sp: PackedStringArray = arg.split(".")
	if sp.size() != 3 or not Relations.ACTS.has(sp[2]):
		errors.append("%s — нужно «knows_of:кто.о_ком.поступок», поступки: %s" % [at, Relations.ACTS])
		return {}
	if (sp[0] != Relations.NOAH and not ArcData.npcs().has(sp[0])) or not ArcData.npcs().has(sp[1]):
		errors.append("%s — нет таких людей «%s»" % [at, arg])
		return {}
	return {"k": "knows_of", "who": sp[0], "about": sp[1], "act": sp[2]}


static func _check_knows_of(c: Dictionary) -> bool:
	return knows_of(str(c["who"]), str(c["about"]), str(c["act"]))


# --- дела и знание -------------------------------------------------------------

## Знает ли кто (человек или noah), что о_ком сделал это, — в этой жизни.
static func knows_of(who: String, about: String, act: String) -> bool:
	return (GossipState.of().knows.get(who, []) as Array).has(about + "." + act)


## Дело человека: видевшие знают, их доверие к нему сдвигается как от увиденного. Ной знает, если видел.
static func did(who: String, act: String) -> void:
	if str(WorldState.npcs[who]["out"]) != "":
		return
	for w: String in ArcData.npc_codes():
		if w != who and Perception.can_see(w, who) and not knows_of(w, who, act):
			_learn(w, who, act, 0)
	if Perception.can_see(Relations.NOAH, who):
		_remember(Relations.NOAH, who, act)
		# Голова помнит дело во всех жизнях арки (#279): рассказать о нём в жизни, где Ной его не
		# видел, — невозможное знание. В расчётах без игрока голову не трогаем.
		if not RunState.building and not RunState.simulating:
			Head.seen_deeds[who + "." + act] = true
			Head.dirty = true


## Слушатель узнал дело: знает и сдвигает доверие к тому, кто сделал (слабее на weaker).
static func _learn(listener: String, about: String, act: String, weaker: int) -> void:
	_remember(listener, about, act)
	var part: Dictionary = (((Relations.data().get("acts", {}) as Dictionary).get(act, {}) as Dictionary).get("seen", {}))
	var corr: Dictionary = Relations.data().get("traits", {})
	for sc: String in Relations.SCALES:
		var by: int = int(part.get(sc, 0))
		if by == 0:
			continue
		by = signi(by) * maxi(0, absi(by) - weaker)
		if by == 0:
			continue
		for t: String in Faces.traits_of(Faces.subject_of(listener)):
			by += int((((corr.get(t, {}) as Dictionary).get(act, {})) as Dictionary).get(sc, 0))
		Relations.shift(listener, about, sc, by)


static func _remember(who: String, about: String, act: String) -> void:
	var k: Dictionary = GossipState.of().knows
	if not k.has(who):
		k[who] = []
	var list: Array = k[who]
	if not list.has(about + "." + act):
		list.append(about + "." + act)
		list.sort()


# --- Молва о людях --------------------------------------------------------------

## Раз в игровую минуту, после Молвы о Ное. Пара без нового в счётчике не хранится.
static func on_minute() -> void:
	var rumor: Dictionary = Relations.data().get("rumor", {})
	var need: int = int(rumor.get("talk_minutes", 5))
	var weaker: int = int(rumor.get("weaker", 1))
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
					or Relations.value(a, b, "trust") < 0 or Relations.value(b, a, "trust") < 0:
				continue
			var key: String = a + "|" + b
			var minutes: int = int(GossipState.of().talk.get(key, 0)) + 1
			if minutes < need:
				kept[key] = minutes
				continue
			var to_b: Array[String] = _news(a, b)
			var to_a: Array[String] = _news(b, a)
			for n: String in to_b:
				_learn(b, n.get_slice(".", 0), n.get_slice(".", 1), _weaker(n, weaker))
			for n: String in to_a:
				_learn(a, n.get_slice(".", 0), n.get_slice(".", 1), _weaker(n, weaker))
	GossipState.of().talk = kept
	_expose_lies()


## «Жаден» (#440): слуху о краже жадного верят, как увиденному.
static func _weaker(news: String, weaker: int) -> int:
	return 0 if news.get_slice(".", 1) == "theft" and Faces.has_trait(news.get_slice(".", 0), "greedy") else weaker


## Наговор вскрывается, когда собеседник и оговорённый пробыли рядом (оба на месте) LIE_EXPOSE_MINUTES.
static func _expose_lies() -> void:
	for l: Variant in GossipState.of().lies:
		var lie: Array = l
		if int(lie[3]) < 0:
			continue
		var listener: String = str(lie[0])
		var about: String = str(lie[1])
		if not (Perception.present(listener) and Perception.present(about)) \
				or Grid.metres(WorldState.person_cell(listener), WorldState.person_cell(about)) > Rules.NEAR_CELLS:
			continue
		lie[3] = int(lie[3]) + 1
		if int(lie[3]) < Dialogues.LIE_EXPOSE_MINUTES:
			continue
		lie[3] = -1
		Relations.shift(listener, about, "trust", -int(lie[4]))
		Relations.shift(listener, about, "fear", -int(lie[5]))
		(GossipState.of().knows.get(listener, []) as Array).erase(about + "." + str(lie[2]))
		Relations.act("lie_exposed", listener, [listener])
		if not RunState.building and not RunState.simulating and not DeathMark.pending():
			Head.noah_thought.emit("lie_exposed", Thoughts.how_text("lie_exposed"))


static func _can_talk(who: String) -> bool:
	return str(WorldState.npcs[who]["out"]) == "" and WorldState.npc_state(who, "awake") != 0


## Что from знает о делах других, а to — нет; о самом to ему не рассказывают.
static func _news(from: String, to: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in GossipState.of().knows.get(from, []):
		var s: String = str(k)
		if s.get_slice(".", 0) != to and not (GossipState.of().knows.get(to, []) as Array).has(s):
			out.append(s)
	return out


# --- слух Ноя в разговоре ---------------------------------------------------------

## Что Ной может рассказать этому человеку: дела других, которые Ной видел в этой жизни или в прошлых
## жизнях арки (голова), о тех, кто в лагере, по порядку.
static func topics(listener: String) -> Array[String]:
	var all: Dictionary = {}
	for k: Variant in GossipState.of().knows.get(Relations.NOAH, []):
		all[str(k)] = true
	for k: Variant in Head.seen_deeds:
		all[str(k)] = true
	var out: Array[String] = []
	for k: Variant in all:
		var about: String = str(k).get_slice(".", 0)
		if about != listener and WorldState.npcs.has(about) and str(WorldState.npcs[about]["out"]) == "":
			out.append(str(k))
	out.sort()
	return out


## Ной видел это дело только в прошлой жизни — рассказать о нём значит знать невозможное (#279).
static func impossible(t: String) -> bool:
	return not knows_of(Relations.NOAH, t.get_slice(".", 0), t.get_slice(".", 1))


## Есть ли с этим собеседником о ком говорить (кроме него в лагере есть люди).
static func can_open(listener: String) -> bool:
	return not _others(listener).is_empty()


## Ответ на первом узле разговора, который открывает узел сплетен.
static func open_option() -> Dictionary:
	return _opt(OPEN, str(_d.get("open", "")))


static func _opt(id: String, text: String) -> Dictionary:
	return {"id": id, "text": text, "type": "", "if": [] as Array[Dictionary], "risky": false, "next": "end"}


## Узел ли это сплетен (NODE, SLANDER, SLANDER.<кто>, VOUCH).
static func is_node(id: String) -> bool:
	return id == NODE or id.begins_with(SLANDER) or id == VOUCH or id.begins_with(HOW)


## Люди, о ком можно говорить с этим собеседником: в лагере, не он сам, по порядку кодов.
static func _others(listener: String) -> Array[String]:
	var out: Array[String] = []
	for who: String in ArcData.npc_codes():
		if who != listener and str(WorldState.npcs[who]["out"]) == "":
			out.append(who)
	return out


## Узлы сплетен. NODE: дела, которые Ной видел, «наговорить», «заступиться», «ничего».
## SLANDER — на кого; SLANDER.<кто> — что; VOUCH — за кого.
static func node(listener: String, id: String = NODE) -> Dictionary:
	var opts: Array = []
	var line: String = str(_d.get("ask", ""))
	if id == NODE:
		for t: String in topics(listener):
			var o: Dictionary = _opt(TELL + t, _tell_text(t.get_slice(".", 0), t.get_slice(".", 1)))
			o["impossible"] = impossible(t)  # пометка «спросит, откуда знаю»
			opts.append(o)
		opts.append(_opt(SLANDER, str(_d.get("slander", ""))))
		opts.append(_opt(VOUCH, str(_d.get("vouch", ""))))
	elif id == SLANDER or id == VOUCH:
		line = str(_d.get("slander_who" if id == SLANDER else "vouch_who", ""))
		for who: String in _others(listener):
			if id == SLANDER:
				opts.append(_opt(SLANDER + "." + who, ArcData.npc_name(who)))
			else:
				opts.append(_opt(FOR + who, str(_d.get("vouch_for", "")).replace("{name}", ArcData.npc_name(who))))
	elif id.begins_with(SLANDER + "."):
		var about: String = id.trim_prefix(SLANDER + ".")
		line = str(_d.get("slander_what", ""))
		for a: Variant in _d.get("slander_acts", []):
			opts.append(_opt(LIE + about + "." + str(a), _tell_text(about, str(a))))
	elif id.begins_with(HOW):
		# «Откуда знаешь?» о деле из прошлой жизни: сослаться на того, кто мог рассказать, или промолчать.
		var t: String = id.trim_prefix(HOW)
		line = Dialogues.HOW_LINE
		for who: String in _others(listener):
			if who != t.get_slice(".", 0):
				opts.append(_opt(SRC + who + "." + t, "%s рассказал." % ArcData.npc_name(who)))
		opts.append(_opt(SILENT + t, "…(промолчать)"))
		return {"lines": [{"who": listener, "text": line, "if": [] as Array[Dictionary]}],
				"options": opts, "effects": [] as Array[Dictionary]}
	opts.append(_opt(BACK, str(_d.get("back", ""))))
	return {"lines": [{"who": listener, "text": line, "if": [] as Array[Dictionary]}],
			"options": opts, "effects": [] as Array[Dictionary]}


static func _tell_text(about: String, act: String) -> String:
	return str(_d.get("tell", "")).replace("{name}", ArcData.npc_name(about)) \
			.replace("{act}", str((_d.get("acts", {}) as Dictionary).get(act, "")))


static func _believes(listener: String, need: String) -> bool:
	if Faces.has_trait(listener, "superstitious"):
		# «Суеверен» (#440): поверит любому слуху; поверил вопреки недоверию — черта видна.
		if Relations.value(listener, Relations.NOAH, "trust") < int(_d.get(need, 0)):
			Faces.showed(listener, "superstitious")
		return true
	return Relations.value(listener, Relations.NOAH, "trust") >= int(_d.get(need, 0))


## Ной выбрал ответ в узле сплетен. Возвращает узел, куда идти дальше; пусто — назад, откуда пришёл.
static func answer(listener: String, oid: String) -> String:
	if oid == SLANDER or oid == VOUCH:
		return oid
	if oid.begins_with(SLANDER + "."):
		return oid if _others(listener).has(oid.trim_prefix(SLANDER + ".")) else ""
	if oid.begins_with(TELL):
		var t: String = oid.trim_prefix(TELL)
		if topics(listener).has(t) and impossible(t):
			return HOW + t
		_tell(listener, t)
	elif oid.begins_with(SRC):
		_tell_lie(listener, oid.trim_prefix(SRC))
	elif oid.begins_with(SILENT):
		_tell_silent()
	elif oid.begins_with(LIE):
		_slander(listener, oid.trim_prefix(LIE))
	elif oid.begins_with(FOR):
		_vouch(listener, oid.trim_prefix(FOR))
	return ""


## Правдивый слух: верит, если доверяет Ною не ниже believe_trust, — знает дело, доверие слабее увиденного
## на told_weaker (слово Ноя в глаза; Молва дальше слабее на rumor.weaker).
static func _tell(listener: String, t: String) -> void:
	if not topics(listener).has(t) or not _believes(listener, "believe_trust"):
		return
	if knows_of(listener, t.get_slice(".", 0), t.get_slice(".", 1)):
		return
	_learn(listener, t.get_slice(".", 0), t.get_slice(".", 1), int(_d.get("told_weaker", 0)))


## Ответ на «Откуда знаешь?» ложью с источником: верит, как правдивому, но ложь может вскрыться, когда
## собеседник и тот, на кого сослался Ной, побудут рядом (WorldState.lies — как ложь об источнике, Dialogues).
static func _tell_lie(listener: String, rest: String) -> void:
	var source: String = rest.get_slice(".", 0)
	var t: String = rest.trim_prefix(source + ".")
	if not _others(listener).has(source) or not topics(listener).has(t):
		return
	if str(WorldState.npcs[source]["out"]) != "":
		_tell_silent()  # сослался на выбывшего — не поверили, как при молчании
		return
	WorldState.lies.append([listener, source, "gossip:" + t, WorldState.step, 0])
	Growth.relieve("deceit:" + listener, "deceit")  # ложь сошла с рук — опора трикстера (#120)
	if _believes(listener, "believe_trust") and not knows_of(listener, t.get_slice(".", 0), t.get_slice(".", 1)):
		_learn(listener, t.get_slice(".", 0), t.get_slice(".", 1), int(_d.get("told_weaker", 0)))


## Промолчал на «Откуда знаешь?» — это и есть колдовство (раздел 8, «Невозможное знание»).
static func _tell_silent() -> void:
	WorldState.witchcraft += 1
	if not RunState.building and not RunState.simulating and not DeathMark.pending():
		Head.noah_thought.emit("disbelieved", Thoughts.how_text("disbelieved"))


## Наговор: как правдивый слух, но запоминается ложью — со сдвигом, который вернётся при вскрытии.
static func _slander(listener: String, t: String) -> void:
	var about: String = t.get_slice(".", 0)
	var act: String = t.get_slice(".", 1)
	if not _others(listener).has(about) or not (_d.get("slander_acts", []) as Array).has(act):
		return
	if not _believes(listener, "believe_trust") or knows_of(listener, about, act):
		return
	var trust: int = Relations.value(listener, about, "trust")
	var fear: int = Relations.value(listener, about, "fear")
	_learn(listener, about, act, int(_d.get("told_weaker", 0)))
	Head.life_pages.betray(about)
	GossipState.of().lies.append([listener, about, act, 0, Relations.value(listener, about, "trust") - trust,
			Relations.value(listener, about, "fear") - fear])


## Заступничество: доверяет Ною не ниже vouch_trust — доверяет тому, за кого заступился, больше.
static func _vouch(listener: String, about: String) -> void:
	if _others(listener).has(about) and _believes(listener, "vouch_trust"):
		Relations.shift(listener, about, "trust", int(_d.get("vouch_shift", 1)))




# --- подстава ------------------------------------------------------------------------

## Чужая вещь у Ноя: в руках, иначе первая в карманах; нет — пусто.
static func _stolen_item() -> String:
	var held: Array[String] = []
	if str(WorldState.items["hands"]) != "":
		held.append(str(WorldState.items["hands"]))
	for it: Variant in WorldState.items["pockets"]:
		held.append(str(it))
	for it: String in held:
		if str(ArcData.items().get(it, {}).get("search", "")) == "theft":
			return it
	return ""


## Кнопки «Подсунуть»: рядом стоит человек на месте, который Ноя не видит.
static func builtin_actions(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var item: String = _stolen_item()
	if item == "":
		return out
	for who: String in ArcData.npc_codes():
		if Perception.present(who) and Grid.metres(cell, WorldState.person_cell(who)) <= 1 \
				and not Perception.can_see(who, Relations.NOAH):
			out.append({"id": "b:frame:" + who, "label": str(_d.get("frame", "")) \
					.replace("{item}", ArcData.item_name(item)).replace("{name}", ArcData.npc_name(who))})
	return out


## Подсунуть краденое: вещь пропадает; видевшие человека, но не Ноя, видели его кражу.
static func frame(who: String) -> void:
	var item: String = _stolen_item()
	if item == "" or not Perception.present(who):
		return
	WorldState.take_item(item)
	Head.life_pages.betray(who)
	var saw_noah: Array = []
	for w: String in ArcData.npc_codes():
		if w != who and Perception.can_see(w, Relations.NOAH):
			saw_noah.append(w)
	Relations.act("deed", "", saw_noah)
	for w: String in ArcData.npc_codes():
		if w != who and not saw_noah.has(w) and Perception.can_see(w, who) and not knows_of(w, who, "theft"):
			_learn(w, who, "theft", 0)
