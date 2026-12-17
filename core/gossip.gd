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
##   believe_trust: знает дело и сдвигает доверие слабее увиденного.
## - Молва о людях: как Молва о Ное (Relations.on_minute) — двое рядом, не спят, не враги, копят
##   rumor.talk_minutes, пересказывают друг другу, что знают о других (не о самом слушателе).
## Всё — в мире (GossipState), откатывается смертью. Систем сюжет не видит: кто и что сделал — только из данных.

const FILE: String = "res://data/gossip.json"
const NODE: String = "gossip"
const OPEN: String = "gossip.open"
const BACK: String = "gossip.back"
const TELL: String = "gossip.tell."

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
	for k: String in ["open", "ask", "tell", "back"]:
		if str(_d.get(k, "")) == "":
			errors.append("gossip.json: нет строки «%s»" % k)
	if not (_d.get("believe_trust", null) is float or _d.get("believe_trust", null) is int):
		errors.append("gossip.json: believe_trust — нужно целое")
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
			if Rules.dist(WorldState.person_cell(a), WorldState.person_cell(b)) > Rules.NEAR_CELLS \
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
				_learn(b, n.get_slice(".", 0), n.get_slice(".", 1), weaker)
			for n: String in to_a:
				_learn(a, n.get_slice(".", 0), n.get_slice(".", 1), weaker)
	GossipState.of().talk = kept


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

## Что Ной может рассказать этому человеку: дела других, которые Ной видел, о тех, кто в лагере.
static func topics(listener: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in GossipState.of().knows.get(Relations.NOAH, []):
		var about: String = str(k).get_slice(".", 0)
		if about != listener and str(WorldState.npcs[about]["out"]) == "":
			out.append(str(k))
	return out


## Ответ на первом узле разговора, который открывает узел сплетен.
static func open_option() -> Dictionary:
	return {"id": OPEN, "text": str(_d.get("open", "")), "type": "gossip", "if": [] as Array[Dictionary],
			"risky": false, "next": "end"}


## Узел сплетен: собеседник спрашивает, ответы — дела, которые Ной видел, и «ничего».
static func node(listener: String) -> Dictionary:
	var opts: Array = []
	var acts: Dictionary = _d.get("acts", {})
	for t: String in topics(listener):
		var about: String = t.get_slice(".", 0)
		var text: String = str(_d.get("tell", "")).replace("{name}", ArcData.npc_name(about)) \
				.replace("{act}", str(acts.get(t.get_slice(".", 1), "")))
		opts.append({"id": TELL + t, "text": text, "type": "", "if": [] as Array[Dictionary], "risky": false,
				"next": "end"})
	opts.append({"id": BACK, "text": str(_d.get("back", "")), "type": "", "if": [] as Array[Dictionary],
			"risky": false, "next": "end"})
	return {"lines": [{"who": listener, "text": str(_d.get("ask", "")), "if": [] as Array[Dictionary]}],
			"options": opts, "effects": [] as Array[Dictionary]}


## Ной выбрал ответ в узле сплетен. Правдивый слух: собеседник верит, если доверяет Ною не ниже
## believe_trust, — знает дело и сдвигает доверие к тому, о ком речь, слабее увиденного.
static func answer(listener: String, oid: String) -> void:
	if not oid.begins_with(TELL):
		return
	var t: String = oid.trim_prefix(TELL)
	if not topics(listener).has(t):
		return
	if Relations.value(listener, Relations.NOAH, "trust") < int(_d.get("believe_trust", 0)):
		return
	if knows_of(listener, t.get_slice(".", 0), t.get_slice(".", 1)):
		return
	var weaker: int = int((Relations.data().get("rumor", {}) as Dictionary).get("weaker", 1))
	_learn(listener, t.get_slice(".", 0), t.get_slice(".", 1), weaker)
