class_name CombatGoals
## Бой: цели боя (combats/*.json → goals).
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## Цели боя (раздел 15, «Цели боя»): код знает только виды, сами цели — данные боя.
const GOAL_KINDS: Array[String] = ["hold", "reach", "protect", "kill", "leave", "free"]

## Цели боя из данных: [{id, kind, turns, until, object, state, who, known_if, thought, on_success,
## on_fail}]. kind — GOAL_KINDS: hold (turns ходов или до until), reach (предмет на поле в состоянии
## state — сделано действием с ним), protect (who жив и не утащен), kill (who убит), leave (Ной ушёл
## за край поля), free (пленница на воле, CombatCaptive). known_if — Ной знает цель (мысль в начале боя); без условий — знает всегда.
static func compile_goals(raw: Array, units: Array, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = {}
	var unit_ids: Dictionary = {}
	for u: Variant in units:
		unit_ids[str((u as Dictionary).get("id", ""))] = true
	for g: Variant in raw:
		var gd: Dictionary = g
		var gid: String = str(gd.get("id", ""))
		var at: String = "%s goals: %s" % [where, gid]
		if gid == "" or ids.has(gid):
			errors.append("%s — у цели нужен свой id" % at)
			continue
		ids[gid] = true
		var kind: String = str(gd.get("kind", ""))
		if not GOAL_KINDS.has(kind):
			errors.append("%s — kind бывает %s" % [at, ", ".join(GOAL_KINDS)])
			continue
		var until: int = -1
		if gd.has("until"):
			until = Clock.try_parse_time(str(gd["until"]))
			if until < 0:
				errors.append("%s — не разобрать until" % at)
		if kind == "hold" and int(gd.get("turns", 0)) <= 0 and until < 0:
			errors.append("%s — hold: нужно turns или until" % at)
		var obj: String = str(gd.get("object", ""))
		if kind == "reach":
			var states: Array = []
			for o: Variant in ArcData.objects():
				if str((o as Dictionary)["id"]) == obj:
					states = (o as Dictionary).get("states", [])
			if states.is_empty() or not states.has(str(gd.get("state", ""))):
				errors.append("%s — reach: нужен предмет (objects.json) и его состояние" % at)
		var who: String = str(gd.get("who", ""))
		if ["protect", "kill"].has(kind) and not unit_ids.has(who) and not ArcData.npcs().has(who):
			errors.append("%s — %s: нет бойца или человека «%s»" % [at, kind, who])
		out.append({
			"id": gid, "kind": kind, "turns": int(gd.get("turns", 0)), "until": until, "object": obj,
			"state": str(gd.get("state", "")), "who": who, "thought": str(gd.get("thought", "")),
			"known_if": Rules.compile_conditions(gd.get("known_if", []), at + " known_if", errors),
			"on_success": Rules.compile_effects(gd.get("on_success", []), at + " on_success", errors),
			"on_fail": Rules.compile_effects(gd.get("on_fail", []), at + " on_fail", errors),
		})
	return out


## Начало боя: Ной вспоминает цель строкой мысли, если знает её (known_if), — первую такую по
## порядку в данных. На экране цели нет (раздел 15). Только интерфейс: в прогонах молчит.
static func announce_goals(cd: Dictionary) -> void:
	if RunState.building or RunState.simulating:
		return
	for g: Dictionary in cd.get("goals", []):
		if str(g["thought"]) != "" and Rules.check(g["known_if"]):
			Head.noah_thought.emit("combat_goal", str(g["thought"]))
			return


## Конец раунда: цели проверяются по миру; решённая — её последствия в мир. Проваленная цель
## бой не кончает (поражение одно — смерть Ноя).
static func check_goals(c: Dictionary) -> void:
	var fx: Array = []
	for g: Dictionary in Combat.combats.get(str(c["id"]), {}).get("goals", []):
		if str((c["goals"] as Dictionary).get(g["id"], "")) != "":
			continue
		var st: String = _goal_now(c, g)
		if st != "":
			c["goals"][g["id"]] = st
			Combat.tell(goal_line(str(c["id"]), str(g["id"]), st))
			fx.append(g["on_success"] if st == "done" else g["on_fail"])
			if st == "done" and str(g["kind"]) == "hold":
				_rout_enemies(c)  # продержались — враги отступают: их сторона бежит
	for f: Variant in fx:
		Rules.apply(f)


## Конец раунда: засчитать ход «продержаться», если хоть один враг (не бегущий) видит кого-то со
## стороны Ноя или знает, где его видел, — ищет (решено автором 13 декабря 2026: отсидеться не выйдет,
## но и ходы, пока о тебе не знают, не идут).
static func count_engaged(c: Dictionary) -> void:
	if not bool(c["noah"]):
		return
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or Combat.unit_side(c, uid) == Combat.OURS or Combat.civilian(c, uid) or CombatAI.breaks(c, uid):
			continue
		for o: String in Combat.all(c):
			if Combat.active(c, o) and Combat.unit_side(c, o) == Combat.OURS and not CombatCaptive.is_captive(c, o) and (Combat.sees(c, uid, o) or (c["units"][uid]["seen"] as Dictionary).has(o)):
				c["engaged_turns"] = int(c["engaged_turns"]) + 1
				return


## Враги отступают: их стороны бегут до конца боя (вожак уже не удержит).
static func _rout_enemies(c: Dictionary) -> void:
	for uid: String in Combat.unit_ids(c):
		var side: String = Combat.unit_side(c, uid)
		if side != Combat.OURS and not (c["routed"] as Array).has(side):
			(c["routed"] as Array).append(side)
	CombatAI.update_morale(c)


## Что с целью сейчас: done / failed / "" (ещё не ясно).
static func _goal_now(c: Dictionary, g: Dictionary) -> String:
	match str(g["kind"]):
		"hold":
			# Ходы «продержаться» идут, только пока враги знают о стороне Ноя (count_engaged).
			if (int(g["turns"]) > 0 and int(c["engaged_turns"]) >= int(g["turns"])) \
					or (int(g["until"]) >= 0 and WorldState.step >= int(g["until"])):
				return "done"
		"reach":
			if str(WorldState.objects.get(g["object"], "")) == str(g["state"]):
				return "done"
		"protect":
			if ["dead", "abducted"].has(_goal_out(c, str(g["who"]))):
				return "failed"
		"free":
			return CombatCaptive.goal(c)
		"kill":
			var out: String = _goal_out(c, str(g["who"]))
			if out == "dead":
				return "done"
			if out != "" and out != "carried":
				return "failed"
	return ""


## Конец боя: что осталось нерешённым, решается по исходу. Возвращает [[цель, последствия]] —
## применяются после того, как бой убран из мира.
static func close_goals(c: Dictionary, outcome: String) -> Array[Array]:
	var out: Array[Array] = []
	for g: Dictionary in Combat.combats.get(str(c["id"]), {}).get("goals", []):
		if str((c["goals"] as Dictionary).get(g["id"], "")) != "":
			continue
		var st: String = _goal_now(c, g)
		if st == "" and str(g["kind"]) == "free":
			continue  # она ещё связана: что с ней, решает исход боя (on_win, on_flee)
		if st == "":
			match str(g["kind"]):
				"hold":
					st = "done" if outcome == "win" else "failed"
				"protect":
					st = "failed" if outcome == "flee" and _foes_stay(c) else "done"
				"leave":
					st = "done" if outcome == "flee" else "failed"
				_:
					st = "failed"
		c["goals"][g["id"]] = st
		out.append([g["id"], g["on_success"] if st == "done" else g["on_fail"]])
	return out


## Остались ли на месте враги, которые ещё дерутся: тот, кого Ной защищал, достался им.
static func _foes_stay(c: Dictionary) -> bool:
	return Combat.unit_ids(c).any(func(uid: String) -> bool:
		return Combat.active(c, uid) and Combat.unit_side(c, uid) != Combat.OURS and not Combat.civilian(c, uid) and not CombatAI.breaks(c, uid))


## Строка ленты о цели боя: «Цель выполнена: <мысль Ноя о ней>» / «Цель провалена…».
static func goal_line(combat_id: String, goal_id: String, st: String) -> String:
	var head: String = "Цель выполнена" if st == "done" else "Цель провалена"
	for g: Dictionary in Combat.combats.get(combat_id, {}).get("goals", []):
		if str(g["id"]) == goal_id and str(g.get("thought", "")) != "":
			return "%s: %s" % [head, str(g["thought"])]
	return head


## Выбыл ли боец или человек лагеря (код бойца или человека): причина или "".
static func _goal_out(c: Dictionary, who: String) -> String:
	if (c["units"] as Dictionary).has(who):
		return str(c["units"][who]["out"])
	if WorldState.npcs.has(who):
		return str(WorldState.npcs[who]["out"])
	return ""


## Состояние цели боя для тестов и интерфейса отладки: done / failed / "".
static func goal_status(id: String) -> String:
	if not Combat.is_active():
		return ""
	return str((WorldState.combat["goals"] as Dictionary).get(id, ""))


# --- подготовка доходит до боя ------------------------------------------------
