extends RefCounted
## Тело tools/payback.gd — загружается, когда автозагрузки уже есть.

const Fuzz = preload("res://tools/fuzz_loop_impl.gd")
## Жизней в одной игре и игр на характер.
const LIVES: int = 4
const SEEDS: Array[int] = [11, 12, 13, 14, 15]
const SAVE: String = "user://payback_save.json"
const GIFT: String = "user://payback_gift.json"
const DAY_MINUTES: float = 18.0
## Игровых минут рядом с человеком и до следующего подхода к нему.
const STAY: int = 25
const AGAIN: int = 120
## Ответ мира на поступок ищем столько игровых минут.
const ECHO: int = 10
const HOUR: int = 60
## Умер не позже стольких игровых минут после поступка — поступок виноват.
const BLAME: int = 15
## Пусто — дольше стольких минут игрока без нового.
const GAP: float = 2.0
## Характер Ноя: первые слова кодов действий, которые он ищет и которых сторонится; берёт ли жестокие
## и рискованные ответы; делает ли поручения; как часто (игровые минуты) подходит к людям сам.
const STYLES: Dictionary = {
	"добряк": {"likes": ["sit_", "hilda_", "eat_", "treat_", "gather_", "put_back", "pro_give"],
			"hates": ["steal", "spike", "serve_bowl", "saw", "spite", "b:stab", "b:attack", "show_", "leave_", "cross_", "take_wine"],
			"cruel": false, "risky": false, "errands": true, "talk": 10},
	"вор": {"likes": ["steal", "take_", "find_", "peek", "check_", "pick_", "b:pick", "b:hide", "sniff"],
			"hates": ["b:stab", "b:attack", "sit_", "show_", "leave_", "cross_"],
			"cruel": false, "risky": true, "errands": true, "talk": 30},
	"злодей": {"likes": ["steal", "spike", "serve_bowl", "saw", "spite", "b:stab", "b:attack", "show_", "take_"],
			"hates": ["sit_", "put_back", "leave_", "cross_"],
			"cruel": true, "risky": true, "errands": false, "talk": 20},
	"трус": {"likes": ["eat_", "b:hide"],
			"hates": ["steal", "spike", "serve_bowl", "saw", "spite", "b:stab", "b:attack", "show_", "take_wine", "b:follow"],
			"cruel": false, "risky": false, "errands": true, "talk": 90},
}

static var _text: bool = false
static var _seen: Dictionary = {}
static var _life: Dictionary = {}
static var _lives: Array[Dictionary] = []
static var _echoes: Array[Dictionary] = []
static var _tally: Dictionary = {}
static var _done: Dictionary = {}
static var _said: Dictionary = {}
static var _rng: RandomNumberGenerator
## Что Ной сделал или сказал по памяти: [код, шаг, сколько нового было]. Ответ или поступок, после которого
## он вскоре умер, в следующих жизнях не повторяет (_fatal) — как живой игрок.
static var _used: Array[Array] = []
static var _fatal: Dictionary = {}
## Пустые промежутки (больше GAP минут игрока без нового) по часам суток: [первая жизнь, дальше].
static var _gaps: Dictionary = {}
## Шаблоны Драматурга: сколько жизней каждый попадал в план.
static var _planned: Dictionary = {}
static var _planned_lives: int = 0


static func run(text: bool) -> bool:
	_text = text
	if ArcData.dir() == str(ArcData.TEST_ARC["dir"]):
		return true  # заглушки тестов — не игра
	Catches.interactive = true
	Development.auto_depth = ""
	Settings.load_once()
	Perception.overheard.connect(_on_heard)
	Head.noah_thought.connect(_on_thought)
	Knowledge.fact_learned.connect(_on_fact)
	Actions.finished.connect(_on_done)
	_tally = {}
	_gaps = {}
	_planned = {}
	_planned_lives = 0
	print("Арка %s" % ArcData.dir())
	for style: String in STYLES:
		_lives = []
		for sd: int in SEEDS:
			_play(style, sd)
		_report(style)
	_report_gaps()
	_report_templates()
	_report_echo()
	_report_gates()
	Perception.overheard.disconnect(_on_heard)
	Head.noah_thought.disconnect(_on_thought)
	Knowledge.fact_learned.disconnect(_on_fact)
	Actions.finished.disconnect(_on_done)
	return true


# --- что считаем --------------------------------------------------------------

static func _on_heard(who: String, text: String) -> void:
	_mark("слышит", "%s: %s" % [who, text])


static func _on_thought(kind: String, text: String) -> void:
	if kind == "event" or kind == "met_dead":
		_mark("думает", text)


static func _on_fact(id: String) -> void:
	_mark("узнаёт", "fact:" + id)


## Новое для игрока — то, чего не было ни в одной прошлой жизни.
static func _mark(kind: String, what: String) -> void:
	if _life.is_empty():
		return
	_life["всего"] = int(_life["всего"]) + 1
	if _seen.has(what):
		return
	_seen[what] = true
	_life["новое"] = int(_life["новое"]) + 1
	_life[kind] = int(_life.get(kind, 0)) + 1
	_note_gap(WorldState.step)
	_life["последнее"] = WorldState.step
	if _text:
		print("    %s %s %s" % [Clock.format_step(WorldState.step), kind, what])


static func _note_gap(to: int) -> void:
	var from: int = int(_life["последнее"])
	_life["пусто"] = maxi(int(_life["пусто"]), to - from)
	if _minutes(to - from) < GAP:
		return
	var late: int = 0 if int(_life["n"]) == 1 else 1
	for minute: int in range(from / Clock.STEPS_PER_MINUTE, to / Clock.STEPS_PER_MINUTE):
		var hour: int = minute % (24 * HOUR) / HOUR
		if not _gaps.has(hour):
			_gaps[hour] = [0, 0]
		_gaps[hour][late] += 1


static func _on_done(id: String, _label: String) -> void:
	_done[id] = int(_done.get(id, 0)) + 1
	_mark("делает", "action:" + _base(id))
	_echoes.append({"id": _base(id), "step": WorldState.step, "changes": ResponsesState.of().changes.size(), "rel": _to_noah()})


static func _base(id: String) -> String:
	return id if id.begins_with("b:") else id.get_slice("@", 0).get_slice(":", 0)


## Как люди относятся к Ною: снимок шкал.
static func _to_noah() -> String:
	var out: Array[String] = []
	for who: String in ArcData.npc_codes():
		out.append("%d/%d" % [Relations.value(who, Relations.NOAH, "trust"), Relations.value(who, Relations.NOAH, "fear")])
	return " ".join(out)


static func _check_echoes(all: bool) -> void:
	var kept: Array[Dictionary] = []
	for e: Dictionary in _echoes:
		var late: bool = all or WorldState.step - int(e["step"]) >= ECHO * Clock.STEPS_PER_MINUTE
		var heard: bool = ResponsesState.of().changes.size() != int(e["changes"]) or _to_noah() != str(e["rel"])
		if not late and not heard:
			kept.append(e)
			continue
		if not _tally.has(e["id"]):
			_tally[e["id"]] = [0, 0]
		_tally[e["id"]][0] += 1
		if heard:
			_tally[e["id"]][1] += 1
	_echoes = kept


## Что открыто здесь и сейчас: ответы разговора, разговоры, действия.
static func _open_now() -> Array[String]:
	var out: Array[String] = []
	if Dialogues.is_open():
		for o: Dictionary in Dialogues.options():
			out.append("say:" + str(o["id"]))
		return out
	for t: Dictionary in Dialogues.available():
		out.append(str(t["id"]))
	for a: Dictionary in Actions.available_all():
		out.append("action:" + str(a["id"]))
	return out


## То же, но Ной не помнит прошлых жизней: факты — только узнанные сейчас, без смертей и виденных дел.
static func _without_memory(skills: bool) -> Array[String]:
	var facts: Array[String] = Head.facts
	var deaths: Array[Dictionary] = Head.deaths
	var deeds: Dictionary = Head.seen_deeds
	var life: int = Head.life
	var ranks: Dictionary = Head.skills
	var points: int = Head.stress
	if skills:
		Head.skills = {}
	else:
		var now: Array[String] = []
		for f: String in facts:
			if not Knowledge.is_impossible(f):
				now.append(f)
		Head.facts = now
		Head.deaths = []
		Head.seen_deeds = {}
		Head.life = 1
	var out: Array[String] = _open_now()
	Head.facts = facts
	Head.deaths = deaths
	Head.seen_deeds = deeds
	Head.life = life
	Head.skills = ranks
	Head.stress = points
	return out


static func _note_memory() -> void:
	if Head.life < 2 or not WorldState.combat.is_empty():
		return
	var now: Array[String] = _open_now()
	for by: String in ["память", "навык"]:
		var without: Array[String] = _without_memory(by == "навык")
		for id: String in now:
			if without.has(id) or (_life[by] as Dictionary).has(id):
				continue
			(_life[by] as Dictionary)[id] = WorldState.step
			if _text:
				print("    %s открыла %s %s" % [Clock.format_step(WorldState.step), by, id])


# --- игра ---------------------------------------------------------------------

static func _play(style: String, sd: int) -> void:
	SaveFile.remove_all(SAVE)
	SaveFile.remove_all(GIFT)
	LoopManager.reset(SAVE)
	Outcomes.reset(GIFT)
	LoopManager.new_game(sd, true)
	_rng = RandomNumberGenerator.new()
	_rng.seed = sd
	_seen = {}
	_fatal = {}
	_echoes = []
	_new_life(style, sd)
	var life: int = Head.total_lives
	var target: String = ""
	var until: int = 0
	var met: Dictionary = {}
	var talked: Dictionary = {}
	for guard: int in LIVES * 6 * Clock.STEPS_PER_DAY:
		if WorldState.arc_outcome != "":
			_end_life("конец арки")
			break
		if Head.total_lives != life or not Head.breakdown_choice.is_empty() or not Head.skill_deal.is_empty():
			_between()
		if Head.total_lives != life:
			life = Head.total_lives
			_life["заново"] = _minutes(int(Head.last_death()["step"]) - WorldState.step)
			_end_life("смерть")
			if _lives_of(sd) >= LIVES:
				break
			_new_life(style, sd)
			target = ""
			met = {}
			talked = {}
		var s: int = WorldState.step
		if not WorldState.combat.is_empty():
			if Combat.waits_for_noah():
				World.submit(Fuzz._combat_cmd(_rng))
		elif Dialogues.is_open():
			_note_memory()
			_answer(style)
		elif Catches.offer_open():
			var bribes: Array[Dictionary] = Catches.options()
			if not bribes.is_empty():
				World.submit("bribe:" + str(bribes[0]["id"]))
		elif s % Clock.STEPS_PER_MINUTE == 0 and not Body.asleep():
			var minute: int = s / Clock.STEPS_PER_MINUTE
			_check_echoes(false)
			_check_used(false)
			_note_plan()
			_note_memory()
			if _act(style):
				pass
			elif _sleepy(minute):
				_walk_zone("kitchen_tent", minute)
			elif bool(STYLES[style]["errands"]) and _errand(minute):
				target = ""
			elif _use_memory(minute, talked):
				target = ""
			else:
				if target == "" or minute >= until or str(WorldState.npcs[target].out) != "" \
						or Perception.access_at(WorldState.person_cell(target)) != "allowed":
					target = _pick(met, minute, sd * 7)
					until = minute + STAY
					if target != "":
						met[target] = minute
				if target != "":
					_approach(target, minute, talked, int(STYLES[style]["talk"]))
		World.step()
	if not _life.is_empty():
		_end_life("не дожил до смерти")


## Какие шаблоны Драматург поставил в план этой жизни.
static func _note_plan() -> void:
	for info: Variant in (DramaState.of().drama.get("inst", {}) as Dictionary).values():
		(_life["шаблоны"] as Dictionary)[str((info as Dictionary)["t"])] = true


static func _between() -> void:
	for guard: int in 40:
		if not Head.breakdown_choice.is_empty():
			Development.choose_breakdown("near")
		elif not Head.skill_deal.is_empty():
			if Development.choose_card(0) == "":
				Development.skip_cards()
		else:
			return


static func _new_life(style: String, sd: int) -> void:
	_done = {}
	_said = {}
	_used = []
	_life = {"style": style, "seed": sd, "from": WorldState.step, "последнее": WorldState.step, "пусто": 0,
			"всего": 0, "новое": 0, "память": {}, "навык": {}, "применил": 0, "плод": 0, "ступени": _ranks(), "шаблоны": {}, "заново": 0.0, "n": _lives_of(sd) + 1}


static func _ranks() -> int:
	var n: int = 0
	for r: Variant in Head.skills.values():
		n += int(r)
	return n


static func _lives_of(sd: int) -> int:
	var n: int = 0
	for l: Dictionary in _lives:
		if int(l["seed"]) == sd:
			n += 1
	return n


## end — шаг, на котором жизнь кончилась (после смерти мир уже откатился).
static func _end_life(why: String) -> void:
	_echoes = []
	_check_used(true)
	var end: int = WorldState.step
	if why == "смерть":
		end = int(Head.last_death()["step"])
	_life["минут"] = float(end - int(_life["from"])) / Clock.STEPS_PER_DAY * DAY_MINUTES
	_note_gap(end)
	_life["чем"] = why
	if why == "смерть":
		_life["чем"] = Head.death_way_of(Head.last_death())
		for u: Array in _used:
			if end - int(u[1]) <= BLAME * Clock.STEPS_PER_MINUTE and end >= int(u[1]):
				_fatal[u[0]] = true
				_life["убила"] = 1
	_lives.append(_life)
	_planned_lives += 1
	for tid: Variant in (_life["шаблоны"] as Dictionary):
		_planned[tid] = int(_planned.get(tid, 0)) + 1
	_life = {}


static func _sleepy(minute: int) -> bool:
	var hour: int = (minute % (24 * HOUR)) / HOUR
	return hour >= 22 or hour < 5


static func _walk_zone(zone: String, minute: int) -> void:
	var spots: Array = Schedules.spots.get(zone, [])
	if minute % 5 == 0 and not spots.is_empty() and not Rules.in_zone(WorldState.noah_cell(), zone):
		_go(spots[0])


static func _errand(minute: int) -> bool:
	var e: Dictionary = Errands.current()
	if e.is_empty() or str(WorldState.errand.get("status", "")) == "done":
		return false
	_walk_zone(str(e["target"]), minute)
	return true


## Действие по характеру: любимое — сразу, нейтральное — изредка. Каждое — раз за жизнь.
static func _act(style: String) -> bool:
	if WorldState.busy_action != "":
		return true
	var st: Dictionary = STYLES[style]
	for a: Dictionary in Actions.available_all():
		var id: String = str(a["id"])
		if id == "sleep_bedding":
			if _sleepy(WorldState.step / Clock.STEPS_PER_MINUTE):
				World.submit("action:" + id)
				return true
			continue
		if id in ["b:cache", Actions.CACHE_BUTTON, "b:unhide", "b:unfollow", "b:stone"] or id.begins_with("b:follow"):
			continue
		var remembered: bool = (_life["память"] as Dictionary).has("action:" + id)
		if _done.has(id) or _fatal.has("action:" + id) or (_starts(id, st["hates"]) and not remembered):
			continue
		if remembered or _starts(id, st["likes"]) or _rng.randf() < 0.02:
			_done[id] = 0
			if remembered:
				_apply_memory("action:" + id)
			World.submit("action:" + id)
			return true
	return false


static func _starts(id: String, list: Array) -> bool:
	for p: Variant in list:
		if id.begins_with(str(p)):
			return true
	return false


## Игрок с памятью идёт туда, где знание прошлой жизни что-то открывает: к месту или к человеку.
static func _use_memory(minute: int, talked: Dictionary) -> bool:
	if Head.life < 2:
		return false
	for id: Variant in Actions.actions:
		var a: Dictionary = Actions.actions[id]
		if _done.has(str(id)) or _fatal.has("action:" + str(id)) or not _by_memory(a["requires"]) or not Rules.check(a["requires"]):
			continue
		match str(a["kind"]):
			"zone":
				_walk_zone(str(a["target"]), minute)
			"object":
				if minute % 5 == 0:
					_go(Actions.object_cells[a["target"]])
			"npc":
				if str(WorldState.npcs[a["target"]]["out"]) != "":
					continue
				if minute % 5 == 0:
					_go(WorldState.person_cell(str(a["target"])))
			_:
				continue
		return true
	for did: Variant in Dialogues.dialogues:
		var d: Dictionary = Dialogues.dialogues[did]
		var who: String = str(d["who"])
		if talked.has("m:" + str(did)) or str(WorldState.npcs[who]["out"]) != "" or WorldState.npc_state(who, "awake") == 0 \
				or Perception.access_at(WorldState.person_cell(who)) != "allowed" or not Rules.check(d["if"]):
			continue
		for o: Dictionary in (d["nodes"][d["start"]] as Dictionary).get("options", []):
			if _by_memory(o["if"]) and Rules.check(o["if"]) and not _said.has(str(o["id"])) and not _fatal.has("say:" + str(o["id"])):
				if _talk("talk:" + str(did)):
					talked["m:" + str(did)] = true
				elif minute % 5 == 0:
					_go(WorldState.person_cell(who))
				return true
	return false


static func _by_memory(conds: Array) -> bool:
	for c: Dictionary in conds:
		if str(c["k"]) == "fact" and not bool(c.get("neg", false)) and Knowledge.is_impossible(str(c["name"])):
			return true
		if str(c["k"]) == "death" and not bool(c.get("neg", false)):
			return true
	return false


static func _talk(id: String) -> bool:
	for t: Dictionary in Dialogues.available():
		if str(t["id"]) == id:
			World.submit(id)
			return true
	return false


static func _approach(target: String, minute: int, talked: Dictionary, every: int) -> void:
	for t: Dictionary in Dialogues.available():
		if str(t["who"]) == target and minute - int(talked.get(t["id"], -9999)) >= every * 12:
			talked[t["id"]] = minute
			World.submit(str(t["id"]))
			return
	if minute % 5 == 0 and Grid.metres(WorldState.person_cell(target), WorldState.noah_cell()) > 3:
		_go(WorldState.person_cell(target))


## Сначала то, что открыла память, потом новое для этой жизни по характеру, потом последний ответ (уйти).
static func _answer(style: String) -> void:
	var st: Dictionary = STYLES[style]
	var says: Array[Dictionary] = Dialogues.options()
	var pick: String = ""
	for o: Dictionary in says:
		var id: String = str(o["id"])
		if _said.has(id) or id.begins_with("gossip.") or _fatal.has("say:" + id):
			continue
		if (_life["память"] as Dictionary).has("say:" + id):
			pick = id
			_apply_memory("say:" + id)
			break
		if pick == "" and (bool(st["cruel"]) or not bool(o.get("cruel", false))) and (bool(st["risky"]) or not bool(o["risky"])):
			pick = id
	if pick == "":
		# Всё безобидное уже сказано: реже всего выбранный ответ, при равенстве — последний (уйти).
		for i: int in range(says.size() - 1, -1, -1):
			var id: String = str(says[i]["id"])
			if pick == "" or _weight(id) < _weight(pick):
				pick = id
	if pick != "":
		_said[pick] = int(_said.get(pick, 0)) + 1
		_mark("отвечает", "say:" + pick)
		World.submit("say:" + pick)


static func _weight(id: String) -> int:
	return int(_said.get(id, 0)) + (1000 if _fatal.has("say:" + id) else 0)


static func _apply_memory(id: String) -> void:
	_life["применил"] = int(_life["применил"]) + 1
	_used.append([id, WorldState.step, int(_life["новое"])])


## Через ECHO игровых минут смотрим, принесло ли сделанное по памяти что-то, чего игрок ещё не видел.
static func _check_used(all: bool) -> void:
	for u: Array in _used:
		if u.size() == 3 and (all or WorldState.step - int(u[1]) >= ECHO * Clock.STEPS_PER_MINUTE):
			if int(_life["новое"]) - int(u[2]) > 1:  # сам ответ — тоже новое, он не в счёт
				_life["плод"] = int(_life["плод"]) + 1
			u.append(true)


## Ближайший человек, к которому давно не подходили (не спит, не в запретном месте).
static func _pick(met: Dictionary, minute: int, shift: int) -> String:
	var best: String = ""
	var best_d: int = 1 << 30
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if str(n["out"]) != "" or str(n["activity"]) == "sleep" or minute - int(met.get(code, -AGAIN)) < AGAIN:
			continue
		if Perception.access_at(WorldState.person_cell(code)) != "allowed":
			continue
		var d: int = Grid.metres(WorldState.person_cell(code), WorldState.noah_cell()) + absi(code.hash() + shift) % 9
		if d < best_d:
			best_d = d
			best = code
	return best


static func _go(cell: Vector2i) -> void:
	World.submit("move:%d,%d" % [cell.x, cell.y])


# --- отчёт --------------------------------------------------------------------

static func _report(style: String) -> void:
	print("\n%s" % style)
	print("  жизнь | сколько | минут | нового | повторов | пусто до, мин | память открыла | применил | из них с новым | убила, жизней | впервые, мин | ступеней навыков | навыки открыли | заново до той же смерти, мин | чем кончилась")
	for n: int in range(1, LIVES + 1):
		var ls: Array[Dictionary] = []
		for l: Dictionary in _lives:
			if int(l["n"]) == n:
				ls.append(l)
		if ls.is_empty():
			continue
		var sum: Dictionary = {}
		var ends: Dictionary = {}
		var firsts: Array[float] = []
		for l: Dictionary in ls:
			for key: String in ["минут", "новое", "всего", "пусто", "применил", "заново", "плод", "убила", "ступени"]:
				sum[key] = float(sum.get(key, 0.0)) + float(l.get(key, 0.0))
			for key: String in ["память", "навык"]:
				sum[key] = float(sum.get(key, 0.0)) + (l[key] as Dictionary).size()
			var steps: Array = (l["память"] as Dictionary).values()
			if not steps.is_empty():
				firsts.append(_minutes(int(steps.min()) - int(l["from"])))
			ends[l["чем"]] = int(ends.get(l["чем"], 0)) + 1
		var k: float = ls.size()
		var first: float = 0.0
		for f: float in firsts:
			first += f / firsts.size()
		print("  %d | %d | %.0f | %.1f | %.0f%% | %.1f | %.1f | %.1f | %.1f | %d | %s | %.1f | %.1f | %.1f | %s" % [n, ls.size(), sum["минут"] / k,
				sum["новое"] / k, 100.0 * (1.0 - sum["новое"] / maxf(1.0, sum["всего"])), _minutes(int(sum["пусто"] / k)),
				sum["память"] / k, sum["применил"] / k, sum["плод"] / k, int(sum["убила"]), "—" if firsts.is_empty() else "%.1f (%d из %d)" % [first, firsts.size(), ls.size()],
				sum["ступени"] / k, sum["навык"] / k, sum["заново"] / k, ends])


static func _minutes(steps: int) -> float:
	return float(steps) / Clock.STEPS_PER_DAY * DAY_MINUTES


## Часы суток, где дольше GAP минут не случается ничего нового: доля пустого времени в среднем по жизням.
static func _report_gaps() -> void:
	var hours: Array = _gaps.keys()
	hours.sort()
	var parts: Array[String] = []
	for h: Variant in hours:
		parts.append("%02d ч: %d / %d" % [h, _gaps[h][0], _gaps[h][1]])
	print("\nПустые игровые минуты по часам (первая жизнь / дальше, сумма всех прогонов): " + ", ".join(parts))


static func _report_templates() -> void:
	var parts: Array[String] = []
	for tid: Variant in Drama._templates:
		parts.append("%s %d%%" % [tid, 100 * int(_planned.get(tid, 0)) / maxi(1, _planned_lives)])
	print("Шаблоны Драматурга, в скольких жизнях попали в план: " + ", ".join(parts))


static func _report_echo() -> void:
	var total: int = 0
	var heard: int = 0
	var silent: Array[String] = []
	for id: String in _tally:
		total += int(_tally[id][0])
		heard += int(_tally[id][1])
		if int(_tally[id][1]) == 0:
			silent.append("%s ×%d" % [id, _tally[id][0]])
	print("\nПоступков %d, мир ответил за %d игровых минут на %d. Видов поступков %d, из них без единого ответа %d."
			% [total, ECHO, heard, _tally.size(), silent.size()])
	if _text:
		print("  без ответа: " + ", ".join(silent))


## Сколько в данных арки вообще держится на памяти: условия fact: у действий, ответов, разговоров.
static func _report_gates() -> void:
	var acts: int = 0
	for id: Variant in Actions.actions:
		if _needs_fact(Actions.actions[id]["requires"]):
			acts += 1
	var says: int = 0
	var all: int = 0
	for did: Variant in Dialogues.dialogues:
		for node: Variant in (Dialogues.dialogues[did]["nodes"] as Dictionary).values():
			for o: Dictionary in (node as Dictionary).get("options", []):
				all += 1
				if _needs_fact(o["if"]):
					says += 1
	print("В данных: действий на фактах %d из %d, ответов на фактах %d из %d, фактов %d."
			% [acts, Actions.actions.size(), says, all, ArcData.facts().size()])


static func _needs_fact(conds: Array) -> bool:
	for c: Dictionary in conds:
		if str(c["k"]) in ["fact", "death"]:
			return true
		if c.has("list") and _needs_fact(c["list"]):
			return true
	return false
