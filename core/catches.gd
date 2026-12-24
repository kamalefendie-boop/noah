class_name Catches
## Поимки Ноя (решено автором 10 декабря 2026). Кто где ловит — npcs.json → catch_zones; что
## бывает — у каждого своя лесенка (on_catch): первая поимка этим человеком, вторая…; лесенка
## кончилась — публичная порка (catches.json → flog), Ной изгой; изгоя следующая поимка кем
## угодно — петля (after_outcast). У кого own_rules — живёт по своей лесенке. Кто берёт откуп
## (bribe — вид из catches.json → bribe_items), тому при поимке можно отдать или пообещать: поимка не
## считается. У обещания срок — не отдал, кредитор сам приходит и бьёт, а обещаниям Ноя до конца жизни
## не верит никто (ревью наград R5). Доносчики (snitch) не ловят, а закладывают: в демо — по расписанию
## частей дня.

## Предлагать откуп при поимке. По умолчанию — как в игре (аудит В10); тесты (TestKit) и прогон путей
## (Paths.run) выключают: там поимка сразу идёт по лесенке. Снимки — RunState.building.
static var interactive: bool = true

static var _flog: Array[Dictionary] = []
static var _after_outcast: Array[Dictionary] = []
## Идёт наказание по лесенке (для «Ловкости рук» 3: последний нож не отбирают).
static var punishing: bool = false
## При обыске Ной уже спрятал одну вещь (поэтому нож не прячется). Только внутри punish.
static var hid_one: bool = false
## Опасность вещей при обыске, от меньшей к большей (items.json → search).
const SEARCH_DANGER: Array[String] = ["theft", "grave"]
static var _outcast_flag: String = "outcast"
static var _ladders: Dictionary = {}
static var _on_flog: Dictionary = {}
static var _zones: Dictionary = {}
static var _bribe_items: Dictionary = {}
## Обещание вина (ревью наград R5): срок в частях дня после текущей, что делает кредитор, флаг «трепло».
static var _promise_parts: int = 1
static var _broken: Dictionary = {}
static var _liar_flag: String = "liar"
static var _liar_line: String = ""
## Долг виден (решено 10 декабря 2026): мысль Ноя, когда он пообещал вино; {name} — кому.
static var _debt_thought: String = ""
## Кредитор идёт к Ною: как часто пересчитывать путь (Ной ходит) и сколько идти, пока не догонит.
static var COLLECT_MINUTES: int  # data/tuning.json (аудит В5)
## Чем подкупают доносчика заранее: catches.json → snitch_bribe — вид из bribe_items; нет поля —
## единственный вид откупа (#138). Проверяется при загрузке (О1).
static var snitch_bribe: String = ""
## Окно откупа (аудит 11.12, О2): реплика поймавшего и ответы — catches.json → offer; чего там нет —
## эти тексты, без сеттинга (#138). {item} — чем откупиться.
const OFFER_TEXTS: Dictionary = {
	"line": "Попался. Что скажешь?",
	"line_debt": "Попался. А обещанное где?",
	"give": "Отдать: {item}",
	"promise": "Пообещать принести",
	"refuse": "Принять наказание",
	"refuse_flog": "Принять наказание — выпорют при всех",
	"refuse_end": "Принять наказание — повесят",
}
static var _offer: Dictionary = {}
## Сначала окрик (решение автора 23.12.2026, #506: не понял, за что поймали). За место человек в первый
## раз только гонит словами и отворачивается на _warn_steps — время уйти; второй раз за это же место —
## поимка. catches.json → warn: {minutes, line, lines: {кто: слова}}; нет — ловят сразу.
static var _warn_steps: int = 0
static var _warn_line: String = ""
static var _warn_lines: Dictionary = {}


static func load_arc(errors: Array[String]) -> void:
	var d: Dictionary = ArcData.catches_data()
	_flog = Rules.compile_effects(d.get("flog", []), "catches.json: flog", errors)
	_after_outcast = Rules.compile_effects(d.get("after_outcast", []), "catches.json: after_outcast", errors)
	_outcast_flag = str(d.get("outcast_flag", "outcast"))
	if not ArcData.declared_flags().has(_outcast_flag):
		errors.append("catches.json: outcast_flag — нет такого флага «%s»" % _outcast_flag)
	_promise_parts = maxi(0, int(d.get("promise_parts", 1)))
	_liar_flag = str(d.get("liar_flag", "liar"))
	if not ArcData.declared_flags().has(_liar_flag):
		errors.append("catches.json: liar_flag — нет такого флага «%s»" % _liar_flag)
	_liar_line = str(d.get("liar_line", ""))
	for code: String in ArcData.npc_codes():
		var keeps: String = str(ArcData.npcs()[code].get("keeps_at", ""))
		if keeps != "" and not ArcData.zones().has(keeps):
			errors.append("npcs.json: %s — keeps_at: нет зоны «%s»" % [code, keeps])
	for it: Variant in ArcData.items():
		var sk: String = str((ArcData.items()[it] as Dictionary).get("search", ""))
		if sk != "" and sk != "theft" and sk != "grave":
			errors.append("items.json: %s — search: theft или grave" % it)
	_debt_thought = str(d.get("debt_thought", ""))
	var warn: Dictionary = d.get("warn", {})
	_warn_steps = maxi(0, int(warn.get("minutes", 0))) * Clock.STEPS_PER_MINUTE
	_warn_line = str(warn.get("line", ""))
	_warn_lines = warn.get("lines", {})
	for who: Variant in _warn_lines:
		if not ArcData.npcs().has(str(who)):
			errors.append("catches.json: warn.lines — нет человека «%s»" % who)
	if _warn_steps > 0 and _warn_line == "":
		errors.append("catches.json: warn — нужна line")
	_offer = OFFER_TEXTS.duplicate()
	var offer: Variant = d.get("offer", {})
	if not offer is Dictionary:
		errors.append("catches.json: offer — {%s}" % ", ".join(OFFER_TEXTS.keys()))
	else:
		for k: Variant in (offer as Dictionary):
			if not OFFER_TEXTS.has(str(k)):
				errors.append("catches.json: offer — неизвестный текст «%s» (бывает %s)" % [k, ", ".join(OFFER_TEXTS.keys())])
			elif str((offer as Dictionary)[k]).strip_edges() != "":
				_offer[str(k)] = str((offer as Dictionary)[k])
	_broken = {}
	_bribe_items = {}
	var bi: Dictionary = d.get("bribe_items", {})
	for kind: Variant in bi:
		var list: Array[String] = []
		for it: Variant in bi[kind]:
			if not ArcData.items().has(str(it)):
				errors.append("catches.json: bribe_items.%s — нет вещи «%s»" % [kind, it])
			list.append(str(it))
		_bribe_items[str(kind)] = list
	snitch_bribe = str(d.get("snitch_bribe", ""))
	if snitch_bribe == "" and _bribe_items.size() == 1:
		snitch_bribe = str(_bribe_items.keys()[0])
	_ladders = {}
	_on_flog = {}
	_zones = {}
	var npcs: Dictionary = ArcData.npcs()
	var zones: Dictionary = ArcData.zones()
	for code: String in ArcData.npc_codes():
		var nd: Dictionary = npcs[code]
		var at: String = "npcs.json: %s" % code
		var lists: Array = []
		for l: Variant in nd.get("on_catch", []):
			lists.append(Rules.compile_effects(l, at + " on_catch", errors))
		_ladders[code] = lists
		_on_flog[code] = Rules.compile_effects(nd.get("on_flog", []), at + " on_flog", errors)
		var cz: Array[String] = []
		for z: Variant in nd.get("catch_zones", []):
			if str(z) != "*" and not zones.has(str(z)):
				errors.append("%s catch_zones — нет зоны «%s»" % [at, z])
			cz.append(str(z))
		_zones[code] = cz
		if nd.has("bribe") and not _bribe_items.has(str(nd["bribe"])):
			errors.append("%s bribe — бывает %s" % [at, " / ".join(_bribe_items.keys())])
		if nd.has("bribe"):
			if not nd.has("on_broken_promise"):
				errors.append("%s — кто берёт вино, тому нужен on_broken_promise (что делает, если Ной не отдал обещанное)" % at)
			_broken[code] = Rules.compile_effects(nd.get("on_broken_promise", []), at + " on_broken_promise", errors)
		if bool(nd.get("own_rules", false)) and lists.is_empty():
			errors.append("%s own_rules — нужна своя лесенка on_catch" % at)
		if nd.has("snitch"):
			if not _bribe_items.has(snitch_bribe):
				errors.append("%s snitch — нет catches.json → snitch_bribe (вид из bribe_items): этим доносчика подкупают заранее" % at)
			var sn: Dictionary = nd["snitch"]
			var sto: String = str(sn.get("to", ""))
			if sto.begins_with("@"):
				if not Roles.ids().has(sto.substr(1)):
					errors.append("%s snitch.to — нет роли «%s» (data/roles.json)" % [at, sto])
				elif Roles.base_holder(sto.substr(1)) != "" and (npcs[Roles.base_holder(sto.substr(1))] as Dictionary).has("snitch"):
					errors.append("%s snitch.to — носитель роли %s сам доносчик, а нужен тот, кто ловит" % [at, sto])
			elif not npcs.has(sto) or (npcs[sto] as Dictionary).has("snitch"):
				errors.append("%s snitch.to — нужен человек, который ловит сам" % at)
			if sn.has("parts"):
				for p: Variant in sn["parts"]:
					if not DAY_PARTS.has(str(p)):
						errors.append("%s snitch.parts — бывает %s" % [at, ", ".join(DAY_PARTS)])
			elif int(sn.get("chance", -1)) < 0 or int(sn.get("chance", -1)) > 100:
				errors.append("%s snitch — нужно parts (в какие части дня закладывает) или chance от 0 до 100" % at)


# --- кто ловит --------------------------------------------------------------

## Ловит ли этот человек Ноя за место: зона в его списке (в подозрительной — если Ной стоит);
## «*» — любое запретное место.
static func catches_in(code: String, zone: String, access: String) -> bool:
	var list: Array = _zones.get(code, [])
	if list.has(zone):
		return true
	# «*» — по всему лагерю (дозорные): везде, где ловят, — в запретном сразу, в подозрительном за то,
	# что стоит или слоняется на виду (решение автора 21.12.2026, #438: ночью лагерь подозрителен).
	return access != "allowed" and list.has("*")


static func is_snitch(code: String) -> bool:
	return (ArcData.npcs()[code] as Dictionary).has("snitch")


## Заложит ли сейчас: подкупленный молчит; иначе бросок раз за прохождение на часть дня
## (в одном прохождении можно выучить, кто когда закладывает).
## Части дня (Clock.day_part) — для расписания доносчиц.
const DAY_PARTS: Array[String] = ["morning", "noon", "evening", "night", "deep_night"]


## Закладывает ли доносчица сейчас. В демо — по расписанию из данных (snitch.parts — в какие части
## дня), без броска (ревью избыточности B3); chance — бросок раз за прохождение на часть дня
## (после демо).
static func snitches_now(code: String) -> bool:
	if int(WorldState.npc_state(code, "bribed")) > 0:
		return false
	var sn: Dictionary = ArcData.npcs()[code]["snitch"]
	if sn.has("parts"):
		return (sn["parts"] as Array).has(Clock.day_part(WorldState.step))
	var day: int = WorldState.step / Clock.STEPS_PER_DAY
	var key: String = "%d:%s:%s:%d:%s" % [Head.playthrough_seed, ArcData.arc_id(), code, day, Clock.day_part(WorldState.step)]
	return Variants.roll_of(key, 100) < int(sn.get("chance", 0))


## Кому доносит: код или «@роль» — её носитель сейчас (#126); "" — роль пуста, доносить некому.
static func snitch_target(code: String) -> String:
	var to: String = Roles.resolve(str(ArcData.npcs()[code]["snitch"]["to"]))
	return "" if to == code else to


## Ловит по всему лагерю (catch_zones «*») и сам, а не закладывает.
static func catches_everywhere(code: String) -> bool:
	return (_zones.get(code, []) as Array).has("*") and not is_snitch(code)


## Окрик вместо первой поимки за место. true — окрикнул, поимки нет. Не окликают: доносчицы (они молчат
## и закладывают), в тревогу, изгоя и того, кого этот человек уже ловил или уже гнал отсюда.
static func warned(code: String, what: String, s: int) -> bool:
	if _warn_steps == 0 or not what.begins_with("zone:") or is_snitch(code) or Witnesses.alarm_on() or is_outcast():
		return false
	for o: Variant in WorldState.observations:
		var seen: Array = o
		if str(seen[1]) == code and (str(seen[2]) == "warned:" + what or str(seen[2]).begins_with("caught:")):
			return false
	WorldState.observations.append([s, code, "warned:" + what])
	var n: Dictionary = WorldState.npcs[code]
	n["cooldown"] = s + _warn_steps
	n["eyed"] = []
	n["dir"] = Rules.dir_towards(WorldState.person_cell(code), WorldState.noah_cell())
	Errands.stop_auto("noticed")
	Trace.write("notice", [code, "warned", what])
	Perception.overhear([{"id": "warn_%s" % code, "who": code, "text": str(_warn_lines.get(code, _warn_line)), "fact": ""}])
	return true


# --- откуп -------------------------------------------------------------------

static func offer_open() -> bool:
	return not WorldState.catch_offer.is_empty()


## Чем Ной может откупиться от этого человека прямо сейчас: вещь из рук или кармана, или "".
static func wine_for(code: String) -> String:
	var kind: String = str((ArcData.npcs()[code] as Dictionary).get("bribe", ""))
	for it: String in _bribe_items.get(kind, []):
		if WorldState.has_item(it):
			return it
	return ""


static func takes_bribes(code: String) -> bool:
	return (ArcData.npcs()[code] as Dictionary).has("bribe")


## Пообещать можно, если этому человеку Ной ещё не должен и Ноя ещё не назвали треплом
## (не отдал обещанное в срок — до конца жизни не верит никто).
static func can_promise(code: String) -> bool:
	return takes_bribes(code) and int(WorldState.npc_state(code, "debt")) == 0 \
			and not bool(WorldState.flags.get(_liar_flag, false))


## Срок обещания: до конца promise_parts-й части дня после текущей (catches.json; 1 — следующей).
static func promise_deadline(s: int) -> int:
	var t: int = s
	for i: int in range(_promise_parts + 1):
		t = Clock.next_day_part_step(t)
	return t


## Ной должен этому человеку и срок ещё не вышел: кредитор бережёт должника (раздел 15, «Защита Ноя»).
static func owed_in_time(code: String) -> bool:
	var n: Dictionary = WorldState.npcs.get(code, {})
	return not n.is_empty() and int((n["states"] as Dictionary).get("debt", 0)) > 0 \
			and int(n.get("debt_until", 0)) > WorldState.step


## Выборы при поимке: give / promise / refuse. Окно обыска без поимки (#297) — ответы Searches.
static func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not offer_open():
		return out
	if is_search():
		return Searches.options()
	var by: String = str(WorldState.catch_offer["by"])
	var wine: String = wine_for(by)
	if wine != "":
		out.append({"id": "give", "text": offer_text("give").replace("{item}", ArcData.item_name(wine))})
	if can_promise(by):
		out.append({"id": "promise", "text": offer_text("promise")})
	# Чем это кончится, игрок должен знать до ответа (#537): порка и петля — не очередной подзатыльник.
	var next: String = str(standing_with(Hunts.judge(by, str(WorldState.catch_offer.get("what", ""))))["next"])
	out.append({"id": "refuse", "text": offer_text("refuse_" + next if next in ["flog", "end"] else "refuse")})
	return out


## Текст окна откупа (catches.json → offer, иначе OFFER_TEXTS).
static func offer_text(key: String) -> String:
	return str(_offer.get(key, OFFER_TEXTS.get(key, "")))


## Окно открыто обыском без поимки (Searches, #297), а не поимкой.
static func is_search() -> bool:
	return str(WorldState.catch_offer.get("what", "")) == Searches.WHAT


## Что говорит поймавший в окне откупа: должен ему Ной — про обещанное вино. Обыск — свой повод.
static func offer_line(by: String) -> String:
	if is_search():
		return Searches.offer_line()
	if str(WorldState.catch_offer.get("what", "")) == Hunts.WHAT and Hunts.line() != "":
		return Hunts.line()
	return offer_text("line_debt" if int(WorldState.npc_state(by, "debt")) > 0 else "line")


## Поимка (Perception.catch уже прервал Ноя и записал её): откуп или лесенка.
static func handle(code: String, what: String, s: int) -> void:
	if interactive and not RunState.building and not RunState.simulating and not (what == Hunts.WHAT and Hunts.grave()) \
			and takes_bribes(code) and (wine_for(code) != "" or can_promise(code)):
		WorldState.catch_offer = {"by": code, "what": what}
		return
	if what == Hunts.WHAT and Hunts.line() != "":
		Perception.overhear([{"id": "hunt_" + code, "who": code, "text": Hunts.line(), "fact": ""}])
	_answered(code, what)
	Perception.throw_out(s)


## Наказали: по доносу — тот, кто послал (Hunts), иначе — сам поймавший.
static func _answered(code: String, what: String) -> void:
	if what == Hunts.WHAT and Hunts.active():
		Hunts.settle(code)
	else:
		punish(code, false, what)


## Пометка долга при наведении на человека (значка над головой нет): пусто — Ной ему не должен.
static func debt_mark(code: String) -> String:
	if int(WorldState.npc_state(code, "debt")) == 0:
		return ""
	return "я должен вина" if owed_in_time(code) else "я должен вина — срок вышел"


## Ответ Ноя на поимку: give — отдал вино, поимка не считается; promise — пообещал (долг),
## поимка не считается; refuse — по лесенке. Потом Ноя выгоняют.
static func answer(choice: String, s: int) -> void:
	if not offer_open():
		return
	if is_search():
		Searches.answer(choice, s)
		return
	var by: String = str(WorldState.catch_offer["by"])
	var what: String = str(WorldState.catch_offer["what"])
	var ok: bool = false
	for o: Dictionary in options():
		if o["id"] == choice:
			ok = true
	if not ok:
		return
	WorldState.catch_offer = {}
	if choice != "refuse":
		_averted(by, next_punishment(by, 1))  # шёл бить, а откупился или наобещал (#562)
		if what == Hunts.WHAT:
			Hunts.bought(by)  # «не нашёл» (#620)
	match choice:
		"give":
			Trace.write("promise", [by, "given"])
			WorldState.take_item(wine_for(by))
		"promise":
			Trace.write("promise", [by, "promised"])
			WorldState.set_npc_state(by, "debt", 1)
			WorldState.npcs[by]["debt_until"] = promise_deadline(s)
			if _debt_thought != "":
				Head.noah_thought.emit("debt", _debt_thought.replace("{name}", ArcData.npc_name(by)))
		_:
			_answered(by, what)
	Perception.throw_out(s)


## Ступень лесенки у этого человека: число поимок плюс сдвиг от порядка главного (Roles.ladder_shift,
## #280), не ниже первой. Яд или письмо — всегда порка, порядок её не смягчает.
static func ladder_step(catches: int, grave: bool) -> int:
	return 1_000_000 if grave else maxi(1, catches + Roles.ladder_shift())


## Чем кончится, если этот человек накажет Ноя сейчас: ступень лесенки, порка или петля — с тем, что лежит
## у Ноя в карманах. extra — засчитается ли сама поимка (1) или это только обыск (0). Мир не меняет.
## Посланный за Ноем бьёт не от себя (Hunts).
static func next_punishment(code: String, extra: int) -> Array[Dictionary]:
	return Hunts.punishment() if Hunts.holds(code) else ladder_of(code, extra)


static func ladder_of(code: String, extra: int) -> Array[Dictionary]:
	var held: Array = [str(WorldState.items["hands"])] + (WorldState.items["pockets"] as Array)
	var danger: int = 0
	for it: Variant in held:
		danger = maxi(danger, SEARCH_DANGER.find(str((ArcData.items().get(str(it), {}) as Dictionary).get("search", ""))) + 1)
	if extra == 0 and danger == 0:
		return []  # обыскал, ничего не нашёл — ничего и не было
	var lists: Array = _ladders.get(code, [])
	var caught: int = int(WorldState.npcs[code]["catches"]) + extra + (1 if danger > 0 else 0)
	var grave: bool = danger == SEARCH_DANGER.size()
	if bool((ArcData.npcs()[code] as Dictionary).get("own_rules", false)):
		return lists[mini(lists.size() if grave else caught, lists.size()) - 1]
	if is_outcast():
		return _after_outcast
	var step: int = ladder_step(caught, grave)
	if step <= lists.size():
		return lists[step - 1]
	return (_on_flog.get(code, [] as Array[Dictionary]) as Array[Dictionary]) + _flog


## Человек бил бы Ноя (punishment), а Ной его остановил — разошлись без крови (#562). Окрик и подзатыльник
## не в счёт: только то, от чего рана, бой или смерть.
static func _averted(code: String, punishment: Array) -> void:
	var found: Dictionary = CloseCalls.strikes(punishment)
	if not (found["hits"] as Array).is_empty() or not (found["foes"] as Array).is_empty():
		Growth.parted(code, found["hits"])


## Кредитор, которому Ной не отдал обещанное, уже идёт бить.
static func collecting(code: String) -> bool:
	return int(WorldState.npc_state(code, "debt")) > 0 and int(WorldState.npcs[code].get("debt_until", 0)) == -1


## Лесенка: изгоя — петля; своя лесенка (own_rules) — по ней; иначе ступень этого человека, а за
## концом лесенки — публичная порка (Ной изгой) и то, что этот человек добавляет к порке. Ступень
## сдвигает порядок главного (ladder_step), своя лесенка (own_rules) от порядка не зависит.
## searched_only — Ной сам показал карманы (обыск без поимки, #297): поимка не считается, ступень —
## только за найденное, ничего не нашли — ничего не было. hand — кто догнал Ноя по приказу code (#620).
## Что нашли худшего: «grave», «theft» или пусто.
static func punish(code: String, searched_only: bool = false, what: String = "", hand: String = "") -> String:
	if not searched_only:
		DeathChain.note("caught", code if hand == "" else hand, what)  # строка-цепочка смерти (#121): только показ
	var n: Dictionary = WorldState.npcs[code]
	var nd: Dictionary = ArcData.npcs()[code]
	var lists: Array = _ladders.get(code, [])
	# Обыск (раздел 13, «Вещи Ноя»): чужая вещь — кража, ступень дальше; яд или письмо — сразу
	# конец лесенки (порка). Отобранное лежит там, куда унёс отобравший (npcs.json → keeps_at).
	var found: String = ""
	if searched_only:
		found = search(code)
		if found == "":
			return found
	Relations.act("caught", "", [code])  # попался — отношения (#125)
	if not searched_only:
		n["catches"] = int(n["catches"]) + 1
		found = search(code)
	if found == "theft":
		n["catches"] = int(n["catches"]) + 1
	elif found == "grave":
		n["catches"] = maxi(int(n["catches"]), lists.size() + (0 if bool(nd.get("own_rules", false)) else 1))
	punishing = true
	if bool(nd.get("own_rules", false)):
		Rules.apply(lists[mini(int(n["catches"]), lists.size()) - 1])
	elif bool(WorldState.flags.get(_outcast_flag, false)):
		Rules.apply(_after_outcast)
	elif ladder_step(int(n["catches"]), found == "grave") <= lists.size():
		Rules.apply(lists[ladder_step(int(n["catches"]), false) - 1])
	else:
		Rules.apply(_on_flog.get(code, []))
		Rules.apply(_flog)
	punishing = false
	Growth.survived(code, "catch")  # снова поймал и решал он, а Ной жив (копилка, #120)
	return found


## Обыск при поимке: вещи с items.json → search («theft» — чужая, «grave» — яд, письмо)
## отбираются и лежат там, где их держит поймавший (npcs.json → keeps_at, иначе — где поймал).
## «Ловкость рук» 3 — «Пусто в карманах»: одну вещь Ной прячет, самую опасную (hidden_kind).
## Что нашли худшего: «grave», «theft» или пусто.
static func search(code: String) -> String:
	var found: String = ""
	hid_one = false
	var held: Array[String] = []
	if str(WorldState.items["hands"]) != "":
		held.append(str(WorldState.items["hands"]))
	for it: Variant in WorldState.items["pockets"]:
		held.append(str(it))
	var zone: String = str(ArcData.npcs()[code].get("keeps_at", ""))
	var hidden_item: String = hidden_item_of(held)
	for it: String in held:
		var kind: String = str(ArcData.items().get(it, {}).get("search", ""))
		if kind == "":
			continue
		if it == hidden_item:
			hidden_item = ""  # спрятан (одна такая вещь за обыск)
			hid_one = true
			continue
		if zone != "":
			confiscate(it, zone)
		else:
			WorldState.take_item(it)
			var at: Vector2i = WorldState.person_cell(code)
			WorldState.ground.append([at.x, at.y, it])
		Thefts.punished_with(it)  # нашли краденое — за эту кражу ответил (#612)
		if kind == "grave" or found == "":
			found = kind
	return found


## «Ловкость рук» 3: какую вещь из найденных Ной прячет — самую опасную: «grave» важнее «theft»
## (первая по порядку: руки, потом карманы). Без навыка или без таких вещей — пусто.
static func hidden_item_of(held: Array[String]) -> String:
	if Head.skill_rank("sleight") < 3:
		return ""
	var best: String = ""
	var best_rank: int = 0
	for it: String in held:
		var rank: int = SEARCH_DANGER.find(str(ArcData.items().get(it, {}).get("search", ""))) + 1
		if rank > 0 and (best == "" or rank > best_rank):
			best = it
			best_rank = rank
	return best


## «Ловкость рук» 3: если прятать из найденного нечего, прячется последний нож — его не отбирают
## (WorldState.confiscate). Одна вещь за обыск: спрятал яд или краденое — нож отберут.
static func hides_last_knife() -> bool:
	return punishing and not hid_one and Head.skill_rank("sleight") >= 3


static func is_outcast() -> bool:
	return bool(WorldState.flags.get(_outcast_flag, false))


static func is_liar() -> bool:
	return bool(WorldState.flags.get(_liar_flag, false))


## Для показа у портрета (решение автора 21.12.2026: счётчики видны без текста): как Ной стоит
## с этим человеком. {catches — сколько раз он ловил Ноя в этой жизни; next — чем кончится
## следующая поимка: rung (ступень лесенки), flog (публичная порка, Ной станет изгоем), own (своя
## лесенка этого человека), end (Ной изгой — следующая поимка ведёт в петлю); left — сколько
## поимок им ещё до порки (0 — следующая и есть порка; -1 — у него порки нет)}. Мир не меняет.
static func standing_with(code: String) -> Dictionary:
	var caught: int = int(WorldState.npcs[code]["catches"])
	var lists: Array = _ladders.get(code, [])
	if is_outcast():
		return {"catches": caught, "next": "end", "left": 0}
	if bool((ArcData.npcs()[code] as Dictionary).get("own_rules", false)):
		return {"catches": caught, "next": "own", "left": -1}
	var step: int = ladder_step(caught + 1, false)
	var left: int = maxi(0, lists.size() + 1 - step)
	return {"catches": caught, "next": "flog" if step > lists.size() else "rung", "left": left}


## Долги Ноя для показа (песочные часы у портрета): [{who, until — шаг, когда выйдет срок
## (-1 — вышел, кредитор идёт взыскивать), left — шагов до срока (0, если вышел)}], по коду.
static func debts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if int((n["states"] as Dictionary).get("debt", 0)) == 0:
			continue
		var until: int = int(n.get("debt_until", 0))
		var left: int = maxi(0, until - WorldState.step) if until > 0 else 0
		out.append({"who": code, "until": until if until > 0 else -1, "left": left})
	return out


# --- долг и подкуп заранее -------------------------------------------------------

## Кнопки рядом с человеком: отдать обещанное вино; подкупить доносчицу заранее.
static func builtin_actions(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		if not Perception.present(code) or Grid.metres(cell, WorldState.person_cell(code)) > 1:
			continue
		if int(WorldState.npc_state(code, "debt")) > 0 and takes_bribes(code) and wine_for(code) != "":
			out.append({"id": "b:pay:" + code, "label": "Отдать обещанное вино: " + ArcData.npc_name(code)})
		elif is_snitch(code) and int(WorldState.npc_state(code, "bribed")) == 0 and _any_wine() != "":
			out.append({"id": "b:bribe:" + code, "label": "Дать вина, чтобы молчала: " + ArcData.npc_name(code)})
	return out


static func pay(code: String) -> void:
	var wine: String = wine_for(code)
	if wine == "" or int(WorldState.npc_state(code, "debt")) == 0:
		return
	if collecting(code):
		_averted(code, _broken.get(code, []))  # шёл бить за долг — и получил своё (#562)
	WorldState.take_item(wine)
	WorldState.set_npc_state(code, "debt", 0)
	Trace.write("promise", [code, "paid"])
	_settle(code)


## Долг закрыт (отдал или кредитор своё взял): срок снят, кредитор возвращается к распорядку.
static func _settle(code: String) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["debt_until"] = 0
	if int(n["entry"]) == -2:
		n["goto"] = []
		n["entry"] = -3


## Каждый шаг (World.step): срок обещания вышел — кредитор идёт к Ною; дошёл — бьёт, при всех зовёт
## треплом, обещаниям Ноя больше не верят (ревью наград R5). Долг на этом закрыт.
static func on_step(s: int) -> void:
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if int((n["states"] as Dictionary).get("debt", 0)) == 0:
			continue
		var until: int = int(n.get("debt_until", 0))
		if until > 0 and s >= until:
			n["debt_until"] = -1  # срок вышел: идёт взыскивать
			Trace.write("promise", [code, "broken"])
			until = -1
		if until != -1 or not Perception.present(code):
			continue
		var noah: Vector2i = WorldState.noah_cell()
		if Grid.metres(WorldState.person_cell(code), noah) <= 1:
			_collect(code)
			continue
		var goto: Array = n["goto"]
		if goto.is_empty() or s % Clock.STEPS_PER_MINUTE == 0 \
				and (int(goto[0]) != noah.x or int(goto[1]) != noah.y):
			n["goto"] = [noah.x, noah.y, s + COLLECT_MINUTES * Clock.STEPS_PER_MINUTE]
			n["entry"] = -3  # Schedules проложит путь заново


static func _collect(code: String) -> void:
	WorldState.set_npc_state(code, "debt", 0)
	_settle(code)
	WorldState.flags[_liar_flag] = true
	Rules.apply(_broken.get(code, [] as Array[Dictionary]))
	if _liar_line != "":
		Perception.overhear([{"id": "liar_" + code, "who": code, "text": _liar_line, "fact": ""}])


static func bribe(code: String) -> void:
	var wine: String = _any_wine()
	if wine == "" or not is_snitch(code):
		return
	WorldState.take_item(wine)
	WorldState.set_npc_state(code, "bribed", 1)


static func _any_wine() -> String:
	for it: String in _bribe_items.get(snitch_bribe, []):
		if WorldState.has_item(it):
			return it
	return ""


## Отобрать у Ноя вещь и положить на землю в этом месте (последствие item_drop): отобранное лежит
## в указанном месте — оттуда его можно стащить обратно. Нечего отбирать — ничего не происходит.
static func confiscate(id: String, zone: String) -> void:
	var slot: String = str(ArcData.items().get(id, {}).get("slot", "pocket"))
	if (slot == "knives" and int(WorldState.items["knives"]) <= 0) or (slot != "knives" and not WorldState.has_item(id)):
		return
	if slot == "knives" and int(WorldState.items["knives"]) <= 1 and hides_last_knife():
		return  # «Ловкость рук» 3: последний нож спрятан при обыске
	WorldState.take_item(id)
	var spots: Array = Schedules.spots.get(zone, [])
	var cell: Vector2i = spots[0] if not spots.is_empty() else WorldState.noah_cell()
	WorldState.ground.append([cell.x, cell.y, id])
