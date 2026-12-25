extends Node
## Бот-тестер, сторона игры (запуск — `tools/bot_server.gd`, клиент — `tools/bot/noah_bot.py`).
##
## Протокол: строки JSON по TCP (127.0.0.1:<port>, игра подключается к боту). Запрос — {"op": …},
## ответ — {"ok": true|false, …}. Операции:
##   hello                    — что есть в арке: точки возврата, зоны, люди, предметы, исходы, число фактов;
##   new_game {seed}          — новое прохождение (голова пустая) с первой точки;
##   rewind {point}           — после итога арки: снова с точки возврата, голова та же (только для бота);
##   act {steps: [...]}       — шаги плана, как у путей (`Paths.plan_step`: near, wait_until, wait, do,
##                              talk, say, sneak, run) и ещё: {"cmd": "<команда>"} — команда ввода
##                              как есть (бой, откуп, взгляд), {"card": i} — взять карту навыка,
##                              {"step": N} — N шагов мира; выполняются по порядку до первой неудачи;
##   state                    — состояние текстом-словарём;
##   candidate                — после итога арки: эта жизнь как кандидат пути (не пишется в paths/);
##   summary                  — числа для отчёта: факты, смерти, итог лога сессии;
##   save / load              — сохранение прогона (после зависания бот перезапускает игру и грузит);
##   quit.
## Каждый ответ act несёт events — что Ной увидел, услышал, узнал (только то, что показала бы игра),
## и state. Мир и голову сервер меняет только командами игры (кроме rewind и new_game).


var _tcp: StreamPeerTCP = StreamPeerTCP.new()
var _buf: String = ""
var _events: Array[Dictionary] = []
var _dir: String = ""
var _save: String = ""
var _skill: float = 0.25


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = 0
	var test_arc: bool = false
	for i: int in range(args.size()):
		match args[i]:
			"--port":
				port = int(args[i + 1])
			"--dir":
				_dir = args[i + 1]
			"--test-arc":
				test_arc = true
			"--skill":
				_skill = float(args[i + 1])
	if port <= 0 or _dir == "":
		printerr("bot_server: нужны --port и --dir")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = _dir.path_join("bot_save.json")
	if test_arc:
		ArcData.arcs_override = [ArcData.TEST_ARC.duplicate()]
		ArcData.clear_cache()
	ArcData.use_arc(ArcData.first_arc_id())
	LoopManager.reset(_save)
	Outcomes.reset(_dir.path_join("bot_gift_memory.json"))
	Settings.load_once()
	World.load_arc()
	Catches.interactive = true
	_connect_signals()
	if _tcp.connect_to_host("127.0.0.1", port) != OK:
		printerr("bot_server: нет связи с ботом")
		get_tree().quit(3)
		return
	set_process(true)


func _process(_delta: float) -> void:
	_tcp.poll()
	var st: int = _tcp.get_status()
	if st == StreamPeerTCP.STATUS_CONNECTING:
		return
	if st != StreamPeerTCP.STATUS_CONNECTED:
		get_tree().quit(0)
		return
	var n: int = _tcp.get_available_bytes()
	if n > 0:
		var got: Array = _tcp.get_data(n)
		if int(got[0]) == OK:
			_buf += (got[1] as PackedByteArray).get_string_from_utf8()
	while _buf.contains("\n"):
		var line: String = _buf.get_slice("\n", 0)
		_buf = _buf.substr(line.length() + 1)
		if line.strip_edges() == "":
			continue
		var req: Variant = JSON.parse_string(line)
		var res: Dictionary
		if req is Dictionary:
			res = _handle(req as Dictionary)
		else:
			res = {"ok": false, "error": "не JSON: %s" % line.left(80)}
		_tcp.put_data((JSON.stringify(res) + "\n").to_utf8_buffer())
		if req is Dictionary and str((req as Dictionary).get("op", "")) == "quit":
			_tcp.disconnect_from_host()
			get_tree().quit(0)
			return


# --- операции ------------------------------------------------------------

func _handle(req: Dictionary) -> Dictionary:
	_events = []
	var op: String = str(req.get("op", ""))
	match op:
		"hello":
			return {"ok": true, "info": _hello()}
		"new_game":
			SessionLog.stop()
			LoopManager.new_game(int(req.get("seed", 1)))
			SessionLog.start(_dir.path_join("session_logs/"))
			return {"ok": true, "events": _events, "state": _state()}
		"rewind":
			var point: String = str(req.get("point", ArcData.first_point_id()))
			Head.current_point = point
			WorldState.restore(Snapshots.for_point(point))
			Recorder.start_life()
			World.clear_queue()
			Knowledge.update_leads()
			return {"ok": true, "events": _events, "state": _state()}
		"act":
			var results: Array = _act(req.get("steps", []))
			LoopManager.save()
			return {"ok": true, "results": results, "events": _events.slice(maxi(0, _events.size() - 60)),
					"events_total": _events.size(), "state": _state()}
		"state":
			return {"ok": true, "state": _state()}
		"candidate":
			return {"ok": true, "candidate": _candidate()}
		"summary":
			return {"ok": true, "summary": _summary()}
		"save":
			LoopManager.save()
			return {"ok": true}
		"load":
			var data: Dictionary = SaveFile.read(_save)
			var loaded: bool = not data.is_empty() and LoopManager.load_save_data(data)
			if loaded:
				SessionLog.start(_dir.path_join("session_logs/"))
			return {"ok": loaded, "state": _state() if loaded else {}}
		"quit":
			SessionLog.exit()
			return {"ok": true}
	return {"ok": false, "error": "неизвестная операция «%s»" % op}


## Шаги по порядку до первой неудачи: [{step, ok, error}].
func _act(steps: Variant) -> Array:
	var out: Array = []
	if not steps is Array:
		return [{"ok": false, "error": "steps — не список"}]
	var ctx: Dictionary = {"run": false, "any_button": true}
	var life: int = Head.total_lives
	for st: Variant in steps:
		if not st is Dictionary:
			out.append({"step": st, "ok": false, "error": "шаг — не словарь"})
			break
		var step: Dictionary = st
		var errors: Array[String] = []
		var ok: bool = true
		if WorldState.arc_outcome != "":
			out.append({"step": step, "ok": false, "error": "арка уже кончилась"})
			break
		if step.has("cmd"):
			ok = _cmd(str(step["cmd"]), errors)
		elif step.has("do") and str(step["do"]).begins_with("b:"):
			# Встроенные приёмы (спрятаться, подслушать, следить…) — мгновенные: без ожидания конца.
			var bid: String = str(step["do"])
			var avail: bool = Actions.can_start(bid)
			if not avail:
				errors.append("приёма «%s» нет среди кнопок" % bid)
				ok = false
			else:
				ok = _cmd("action:" + bid, errors)
		elif step.has("card"):
			var took: String = Development.choose_card(int(step["card"]))
			ok = took != ""
			if not ok:
				errors.append("карту %s не взять" % step["card"])
		elif step.has("step"):
			for i: int in range(clampi(int(step["step"]), 1, 11520)):
				World.step()
				if Head.total_lives != life or WorldState.arc_outcome != "":
					break
		else:
			var res: String = Paths.plan_step(step, ctx, "шаг", errors)
			ok = res == "ok"
			if res == "fail":
				errors.append("не вышло")
		var died: bool = Head.total_lives != life
		out.append({"step": step, "ok": ok and not died, "error": "; ".join(errors), "died": died})
		if not ok or died or WorldState.arc_outcome != "":
			break
	return out


## Команда ввода как есть. У броска и хватки без результата полосу «играет» сервер: попадает, если
## полоса не уже `--skill` (по умолчанию 0,25) — как средний игрок.
func _cmd(cmd: String, errors: Array[String]) -> bool:
	if cmd.begins_with("debug_"):
		errors.append("отладочные команды боту нельзя")
		return false
	var c: String = cmd
	if c.begins_with("cthrow:") and c.get_slice(",", 2) == "":
		var uid: String = c.trim_prefix("cthrow:").get_slice(",", 0)
		var part: String = c.get_slice(",", 1) if c.get_slice_count(",") > 1 else "body"
		var item: String = c.get_slice(",", 3) if c.get_slice_count(",") > 3 else "knife"
		var zone: float = Combat.throw_zone(uid, part) if WorldState.combat.get("units", {}).has(uid) else 0.0
		var res: String = "auto" if zone < 0.0 else ("hit" if zone >= _skill else "miss")
		c = "cthrow:%s,%s,%s,%s" % [uid, part, res, item]
	elif c == "cgrab":
		c = "cgrab:free"
	var before: int = WorldState.step
	World.submit(c)
	World.step()
	# Ход в бою и разговор не двигают время — это нормально; остальное должно сдвинуть мир хоть на шаг.
	return WorldState.step >= before


# --- что видно ---------------------------------------------------------------

func _connect_signals() -> void:
	Perception.overheard.connect(func(who: String, text: String) -> void:
		_note("heard", "%s: %s" % [_name(who), text]))
	Perception.caught.connect(func(who: String, what: String) -> void:
		_note("caught", "Поймал: %s (%s)" % [_name(who), what]))
	Perception.body_found.connect(func(finder: String, victim: String) -> void:
		_note("alarm", "%s нашёл тело: %s" % [_name(finder), _name(victim)]))
	Knowledge.fact_learned.connect(func(id: String) -> void:
		_note("fact", "Запомнил: " + ArcData.fact_text(id)))
	Knowledge.guessed.connect(func(_id: String, thought: String) -> void:
		_note("guess", thought))
	Knowledge.guess_checked.connect(func(_id: String, confirmed: bool, thought: String) -> void:
		_note("guess", ("подтвердилось: " if confirmed else "не так: ") + thought))
	Knowledge.chain_found.connect(func(text: String) -> void: _note("chain", "Цепочка: " + text))
	Head.noah_thought.connect(func(_kind: String, text: String) -> void: _note("thought", text))
	Head.relieved_now.connect(func(kind: String, amount: int) -> void:
		_note("relief", "Стало легче (%s, %d)" % [kind, amount]))
	Errands.auto_stopped.connect(func(reason: String) -> void: _note("stop", "Ожидание/автопоручение встало: " + reason))
	Actions.finished.connect(func(id: String, label: String) -> void: _note("done", "Сделал: %s (%s)" % [label, id]))
	LoopManager.world_restored.connect(func(info: Dictionary) -> void:
		if str(info.get("reason", "")) == "death" and not Head.last_death().is_empty():
			var d: Dictionary = Head.last_death()  # настоящая смерть, не запись срыва после неё
			_note("death", "СМЕРТЬ: %s — «%s». Новая: %s. Вернулся в точку %s." % [
					ArcData.death_label(str(d["cause"])), ArcData.death_words(str(d["cause"])),
					"да" if bool(d.get("new", false)) else "нет", str(d.get("to", ""))]))
	LoopManager.arc_ended.connect(func(outcome: String, _rec: Dictionary) -> void:
		_note("outcome", "АРКА КОНЧИЛАСЬ: %s (%s)" % [outcome, str(Outcomes.catalog.get(outcome, {}).get("title", ""))]))


func _note(kind: String, text: String) -> void:
	if RunState.building or RunState.simulating:
		return
	_events.append({"t": Clock.format_step(WorldState.step), "kind": kind, "text": text})


func _name(code: String) -> String:
	return ArcData.npc_name(code) if ArcData.npcs().has(code) else code


func _place(cell: Vector2i) -> String:
	var best: String = ""
	var best_area: int = 1 << 30
	var zones: Dictionary = ArcData.zones()
	for z: Variant in zones:
		var r: Array = (zones[z] as Dictionary).get("rect", [])
		if r.size() < 4:
			continue
		var area: int = int(r[2]) * int(r[3])
		if cell.x >= int(r[0]) and cell.y >= int(r[1]) and cell.x < int(r[0]) + int(r[2]) \
				and cell.y < int(r[1]) + int(r[3]) and area < best_area:
			best = str(z)
			best_area = area
	return best


func _hello() -> Dictionary:
	var points: Array = []
	for p: Dictionary in ArcData.return_points():
		points.append({"id": p["id"], "time": Clock.format_step(int(p["step"])), "label": p.get("label", "")})
	var zones: Array = []
	var zd: Dictionary = ArcData.zones()
	var zcodes: Array = zd.keys()
	zcodes.sort()
	for z: Variant in zcodes:
		var d: Dictionary = zd[z]
		zones.append({"code": z, "label": d.get("label", ""), "access": d.get("access", "allowed")})
	var people: Array = []
	for c: String in ArcData.npc_codes():
		people.append({"code": c, "name": ArcData.npc_name(c)})
	var objects: Array = []
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		objects.append({"code": od["id"], "label": od.get("label", ""), "zone": _place(Actions.object_cells.get(str(od["id"]), Vector2i(-1, -1)))})
	var outcomes: Array = []
	for o: Variant in Outcomes.catalog:
		outcomes.append({"id": o, "title": Outcomes.catalog[o].get("title", ""), "kind": Outcomes.catalog[o].get("kind", "")})
	var skills: Array = []
	for s: Variant in ArcData.skills():
		skills.append({"id": s, "name": ArcData.skills()[s].get("name", s)})
	return {"arc": ArcData.arc_id(), "dir": ArcData.dir(), "points": points, "zones": zones, "people": people,
			"objects": objects, "outcomes": outcomes, "skills": skills, "facts_total": ArcData.facts().size(),
			"existing_paths": _existing_paths()}


func _existing_paths() -> Array:
	var out: Array = []
	for p: Dictionary in Paths.load_all():
		out.append({"id": p["id"], "outcome": p["outcome"], "from": p["from"], "keys": p["keys"]})
	return out


func _state() -> Dictionary:
	var s: Dictionary = {}
	var cell: Vector2i = WorldState.noah_cell()
	s["time"] = Clock.format_step(WorldState.step)
	s["life"] = Head.life
	s["lives_total"] = Head.total_lives
	s["point"] = Head.current_point
	s["outcome"] = WorldState.arc_outcome
	s["limit"] = bool(LoopManager.last_record().get("limit", false))  # арку кончил второй предел (#119)
	s["noah"] = {"cell": [cell.x, cell.y], "zone": _place(cell), "access": Perception.access_at(cell) if WorldState.combat.is_empty() else "",
			"sneak": WorldState.sneak, "hidden": WorldState.hidden, "busy": WorldState.busy_action,
			"frozen": WorldState.noah_frozen(),  # застыл после возврата: команды не принимаются
			"sleep": WorldState.noah_sleep, "hungry": Body.hungry(), "tired": Body.tiredness(),
			"wounds_halves": WorldState.noah_wounds, "poisoned": WorldState.noah_poison >= 0,
			"stress": Head.stress, "stage": str(Growth.stage()["id"]), "cracked": Head.cracked,
			"skills": Head.skills.duplicate(), "skill_points": Head.skill_points, "outcast": Catches.is_outcast()}
	var items: Dictionary = WorldState.items
	s["items"] = {"hands": items["hands"], "pockets": items["pockets"], "knives": items["knives"]}
	var e: Dictionary = Errands.current()
	s["errand"] = {} if e.is_empty() else {"id": e["id"], "label": e.get("label", ""), "status": WorldState.errand.get("status", ""),
			"target": e.get("target", "")}
	var buttons: Array = []
	if WorldState.combat.is_empty() and not Dialogues.is_open():
		for b: Dictionary in Actions.available_all():
			if b["id"] == Actions.CACHE_BUTTON:
				continue  # «Тайник» — выбор в интерфейсе; боту — сами выборы ниже
			buttons.append({"id": b["id"], "label": b.get("label", ""), "hint": Actions.hint(str(b["id"]))})
		for b: Dictionary in Actions.cache_choices():
			buttons.append({"id": b["id"], "label": b.get("label", ""), "hint": ""})
	s["buttons"] = buttons
	var people: Array = []
	for c: String in ArcData.npc_codes():
		if not Perception.can_see("noah", c):
			continue
		var n: Dictionary = WorldState.npcs[c]
		var pc: Vector2i = Vector2i(int(n["x"]), int(n["y"]))
		var st: Dictionary = n["states"]
		people.append({"code": c, "name": ArcData.npc_name(c), "cell": [pc.x, pc.y], "zone": _place(pc),
				"dist": Rules.dist(cell, pc), "doing": str(n.get("activity", "")), "drunk": int(st.get("drunk", 0)),
				"mood": str(st.get("mood", "")), "asleep": int(st.get("awake", 1)) == 0,
				"alert": int(st.get("alert", 0)) > 0, "notice": Perception.notice_mark(c), "out": str(n.get("out", ""))})
	s["people_seen"] = people
	if Dialogues.is_open():
		var lines: Array = []
		for l: Dictionary in Dialogues.current_lines():
			lines.append("%s: %s" % [_name(str(l["who"])), l["text"]])
		var opts: Array = []
		for o: Dictionary in Dialogues.options():
			opts.append({"id": o["id"], "text": o["text"], "type": o["type"], "risky": o["risky"], "prev": o["prev"]})
		s["dialogue"] = {"id": WorldState.dialogue.get("id", ""), "node": WorldState.dialogue.get("node", ""),
				"lines": lines, "options": opts}
	if Catches.offer_open():
		s["catch_offer"] = {"by": WorldState.catch_offer["by"], "what": WorldState.catch_offer.get("what", ""),
				"options": Catches.options(), "answer_with": "cmd bribe:<id>"}
	if not Head.skill_deal.is_empty():
		var cards: Array = []
		for i: int in range(Head.skill_deal.size()):
			var cd: Dictionary = Head.skill_deal[i]
			cards.append({"i": i, "skill": "?" if bool(cd["closed"]) else str(cd["skill"]), "cracked": bool(cd["blot"])})
		s["cards"] = cards
	if not WorldState.combat.is_empty():
		s["combat"] = _combat_state()
	var known: Array = []
	for f: String in Head.facts:
		known.append(ArcData.fact_text(f) if ArcData.fact_text(f) != "" else f)
	s["journal"] = known
	var leads: Array = []
	for l: Dictionary in Knowledge.open_leads():
		leads.append(str(l.get("text", l["id"])))
	s["leads"] = leads
	s["deaths"] = Head.deaths.size()
	s["outcomes_found"] = Outcomes.found_outcomes(ArcData.arc_id())
	return s


func _combat_state() -> Dictionary:
	var c: Dictionary = WorldState.combat
	var units: Array = []
	var ids: Array = (c["units"] as Dictionary).keys()
	ids.sort()
	for uid: Variant in ids:
		var u: Dictionary = c["units"][uid]
		if str(uid) == "noah" or str(u.get("out", "")) != "":
			continue
		if not Combat.noah_sees(str(uid)):
			continue
		units.append({"id": uid, "name": u.get("name", uid), "side": u.get("side", "enemy"), "cell": [int(u["x"]), int(u["y"])],
				"wounds": int(u.get("wounds", 0)), "down": bool(u.get("down", false)), "intent": Combat.icon(str(uid), true),
				"can_stab": Combat.can_stab(str(uid)), "can_throw": Combat.can_throw(str(uid)), "can_push": CombatPush.can_push(str(uid)),
				"open": CombatOpen.why(c, str(uid), Combat.NOAH), "precise_zone": snappedf(Combat.throw_zone(str(uid), "precise"), 0.01)})
	var field: Array = []
	for f: Dictionary in Combat.field_actions():
		field.append(f)
	var blow: Dictionary = {}  # удар по Ною ждёт ответа: кто бьёт, куда и почём уйти
	if CombatDodge.is_asking():
		blow = {"by": CombatDodge.striker(), "cost": CombatDodge.cost(c, CombatDodge.striker()), 
				"cells": CombatDodge.cells(c, CombatDodge.striker()).map(func(at: Vector2i) -> Array: return [at.x, at.y])}
	return {"turn": int(c.get("turn", 0)), "phase": c.get("phase", ""), "noah_turn": Combat.is_noah_turn(),
			"grab": Combat.is_grab(), "blow": blow, "force": CombatForce.left(WorldState.combat), "units_seen": units, "throwables": Combat.throwables(), "field": field,
			"commands": "cmove:x,y | cstab:<id> | cpush:<id> | cthrow:<id>[,body|precise] | chide | cfree | cface:<0-7> | cuse:<предмет>,<действие> | cgrab:free | cgrab:hold | cdodge:x,y | cdodge:no | cdash | crest | cend"}


func _candidate() -> Dictionary:
	if WorldState.arc_outcome == "":
		return {}
	var keys: Array = []
	for cmd0: Variant in Recorder.commands:
		var cmd: String = str((cmd0 as Array)[2])
		if (cmd.begins_with("action:") and not cmd.begins_with("action:b:")) or cmd.begins_with("say:"):
			var k: String = cmd.get_slice("#", 0)
			if not keys.has(k):
				keys.append(k)
	var facts: Array = []
	for i: int in range(Head.facts_at_life_start):
		facts.append(Head.facts[i])
	return {"outcome": WorldState.arc_outcome, "from": Head.current_point, "keys": keys,
			"head": {"facts": facts, "skills": Head.skills.duplicate()}, "variants": Head.variants.duplicate(),
			"commands": Recorder.commands.duplicate(true)}


func _summary() -> Dictionary:
	var learned: Array = []
	for f: String in Head.facts:
		learned.append(f)
	var all_facts: Array = []
	for f: Variant in ArcData.facts():
		all_facts.append(str((f as Dictionary)["id"]))
	return {"facts_all": all_facts, "facts_known": learned, "deaths": Head.deaths.size(), "lives": Head.total_lives,
			"log": SessionLog.summary().duplicate(true)}
