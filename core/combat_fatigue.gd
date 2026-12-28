class_name CombatFatigue
## Бой: усталость, бой затихает, «Напасть» (раздел 15).
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## Ступени усталости словами (при наведении): свежий — без слова.
const TIER_WORDS: Array[String] = ["", "запыхался", "выдохся"]
## Мысль Ноя при своей новой ступени (если в fatigue.json нет noah_thoughts).
const TIER_THOUGHTS: Array[String] = ["", "Дышать нечем. Долго так не выстою.", "Ноги не держат. Ещё удар — и упаду."]

## Усталость (fatigue.json): прибавка по каждой выносливости, пороги по порядку. Нет файла — никто не устаёт.
static func check_fatigue(errors: Array[String]) -> void:
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return
	var gain: Dictionary = f.get("gain", {})
	for st: String in Combat.STAMINAS:
		if not gain.has(st) or int(gain[st]) < 0:
			errors.append("fatigue.json: gain — нужна прибавка для %s (целое, не меньше 0)" % st)
	if int(f.get("winded", 0)) <= 0 or int(f.get("spent", 0)) <= int(f.get("winded", 0)):
		errors.append("fatigue.json: нужны winded > 0 и spent > winded")
	if int(f.get("spent_moves", 0)) < 0:
		errors.append("fatigue.json: spent_moves — не меньше 0")


## Видел ли кто-то из врагов (ещё в бою) в этом бою кого-нибудь со стороны Ноя.
static func _noticed(c: Dictionary) -> bool:
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or Combat.unit_side(c, uid) == Combat.OURS:
			continue
		for k: Variant in c["units"][uid]["seen"]:
			var o: String = str(k)
			if o == Combat.NOAH or ((c["units"] as Dictionary).has(o) and Combat.unit_side(c, o) == Combat.OURS \
					and not CombatCaptive.is_captive(c, o)):
				return true
	return false


## Бежит ли кто-то из врагов: бегущий уходит, а не ждёт (#675).
static func _running(c: Dictionary) -> bool:
	return Combat.unit_ids(c).any(func(uid: String) -> bool:
		return Combat.active(c, uid) and Combat.unit_side(c, uid) != Combat.OURS and CombatAI.breaks(c, uid))


## Начало хода: если враги никого со стороны Ноя в этом бою не видели — бой затихает. true — затих.
static func maybe_quiet(c: Dictionary) -> bool:
	if Combat.no_quiet or not bool(c["noah"]) or bool(c["ended"]) or not (c["smoke"] as Array).is_empty() or _noticed(c) or _running(c):
		return false  # пока висит дым, ищут: конец будет видно, когда он разойдётся
	_go_quiet(c)
	return true


## Пошаговый режим кончается, бой ждёт в мире (WorldState.quiet_combat): враги на своих клетках и
## смотрят туда же, раны прежние, усталость сброшена, силы Ноя вернутся с новым боем. Люди лагеря возвращаются к распорядку (снова
## вступят, когда бой начнётся). Брошенные ножи — на землю. Отложенный бой начинается.
static func _go_quiet(c: Dictionary) -> void:
	Combat.sync_all(c)
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		if Combat.unit_side(c, uid) == Combat.OURS:
			var code: String = str(u["npc"])
			if code != "" and WorldState.npcs.has(code):
				WorldState.npcs[code]["entry"] = -3
			(c["units"] as Dictionary).erase(uid)
			continue
		u["tired"] = 0
		u["worked"] = false
		u["down"] = 0
		u.erase("open")
		u["lost"] = 0
		u["plan"] = {}
	c.erase("captive")  # проснётся бой — войдёт снова, если ещё связана (CombatCaptive.begin)
	c["noah_down"] = 0
	c.erase("noah_open")
	for k: Variant in c["knives"]:
		var ground := CombatGrid.world(Vector2i(k[0], k[1]), c)
		WorldState.ground.append([ground.x, ground.y, Combat.KNIFE_ITEM])
	c["knives"] = []
	c["smoke"] = []
	c["oil"] = []
	c.erase("embers")
	c["chase"] = 0
	c["phase"] = "quiet"
	if not CombatGrid.same(c):
		c["subcell"] = 0
	var pending: Array = (c["pending"] as Array).duplicate()
	c["pending"] = []
	WorldState.quiet_combat = c
	WorldState.combat = {}
	Combat.show_events.clear()
	Combat.showing = false
	Combat.tell("Бой затих: Ноя никто не заметил")
	for id: Variant in pending:
		Combat.start(str(id))


## Был ли в затихшем бою хоть один сыгранный ход; первый ход — Ноя так и не заметили, боя не было.
static func _fought(c: Dictionary) -> bool:
	return int(c["turn"]) > 1


## Ной ушёл из затихшего боя, в котором уже дрался: бой кончен бегством, с его последствиями (#675).
static func _leave_quiet(c: Dictionary) -> void:
	WorldState.quiet_combat = {}
	WorldState.combat = c
	Combat.tell("Ной ушёл из боя")
	Combat._end(c, "flee")


## Затихший бой забыт (начался другой): враги остаются, где стояли, — как люди в мире их больше нет.
static func forget_quiet() -> void:
	var c: Dictionary = WorldState.quiet_combat
	if not c.is_empty():
		for k: Array in c["knives"]:
			var ground := CombatGrid.world(Vector2i(k[0], k[1]), c)
			WorldState.ground.append([ground.x, ground.y, Combat.KNIFE_ITEM])
	WorldState.quiet_combat = {}


## Каждый шаг мира: не видит ли кто-то из врагов затихшего боя Ноя или кого-то из лагеря — тогда бой
## снова, первыми ходят враги.
static func watch_quiet(_s: int) -> void:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty() or DeathMark.pending():
		return
	if _fought(c) and Combat.noah_outside(c):
		_leave_quiet(c)
		return
	CombatMemory.observe_bushes(c)
	var codes: Array[String] = ArcData.npc_codes()
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or Combat.unit_side(c, uid) == Combat.OURS or Combat.civilian(c, uid):
			continue
		if Combat.sees(c, uid, Combat.NOAH) or Combat.remembers_bush(c, uid, Combat.NOAH):
			resume(c, "enemy", "")
			return
		var at: Vector2i = Combat.pos(c, uid)
		for code: String in codes:
			var w: Dictionary = WorldState.npcs[code]
			if str(w["out"]) != "":
				continue
			var cell: Vector2i = Vector2i(int(w["x"]), int(w["y"]))
			if Combat.see(c, at, Combat.unit_dir(c, uid), CombatGrid.from_world(cell, c)):
				resume(c, "enemy", code)
				return


## Затихший бой начинается снова. attacker — кто напал и ходит первым (enemy или noah); spotted — кого
## из лагеря увидели враги (вступает сразу).
static func resume(c: Dictionary, attacker: String, spotted: String) -> void:
	WorldState.quiet_combat = {}
	c["attacker"] = attacker
	c["turn"] = int(c["turn"]) + 1
	c["phase"] = "noah"
	CombatForce.begin(c)
	WorldState.noah_dir = WorldState.noah_heading
	if not CombatGrid.same(c):
		var at := CombatGrid.free_near(CombatGrid.noah(c), Combat.occupied(c, Combat.NOAH), c)
		CombatGrid.move_noah(c, at)
	WorldState.combat = c
	Combat.collect_knives(c)
	Combat.show_events.clear()
	Combat.show_from = {}
	if spotted != "":
		Combat.join(c, spotted)
	for n: String in Combat.combats.get(str(c["id"]), {}).get("ours", []):
		Combat.join(c, n)
	CombatCaptive.begin(c)
	Combat.begin_turn(c)
	Combat.enter_noah()
	Combat.tell(("Ной нападает: %s" if attacker == Combat.NOAH else "Бой снова: %s")
			% str(Combat.combats.get(str(c["id"]), {}).get("label", c["id"])))
	if not bool(c["announced"]) and Combat.combats.has(str(c["id"])):
		c["announced"] = true
		CombatGoals.announce_goals(Combat.combats[str(c["id"])])
	Combat.run_queue(c, WorldState.step)


## Ной шагнул в куст не крадучись — шорох слышат враги затихшего боя (вызов из списка систем).
static func bush_rustle(from: Vector2i) -> void:
	var cell: Vector2i = WorldState.noah_cell()
	if cell != from and Grid.in_bush(cell) and not WorldState.sneak:
		hear_bush(cell, Senses.step_noise(WorldState.gait, cell))


## У затихшего боя нет обычных ходов. Слышавшие шорох запоминают только его источник.
static func hear_bush(cell: Vector2i, radius: int) -> void:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty():
		return
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or Combat.unit_side(c, uid) == Combat.OURS or Combat.civilian(c, uid):
			continue
		var at := Combat.pos(c, uid)
		if Perception.heard_from(CombatGrid.world(at, c), cell, radius):
			var heard := CombatGrid.from_world(cell, c)
			c.units[uid].dir = Rules.dir_towards(at, heard)
			c.units[uid].seen[Combat.NOAH] = [heard.x, heard.y]


## «Напасть» (b:attack:<боец>): боец затихшего боя, которого Ной видит и до которого дотянется
## ножом вплотную или броском.
static func can_attack(uid: String) -> bool:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty() or Combat.is_active() or not (c["units"] as Dictionary).has(uid) or not Combat.active(c, uid):
		return false
	if Combat.unit_side(c, uid) == Combat.OURS or not Combat.sees(c, Combat.NOAH, uid, true):
		return false
	var d: int = Rules.dist(CombatGrid.noah(c), Combat.pos(c, uid))
	if d <= 1 and int(WorldState.items["knives"]) > 0:
		return true
	return not CombatStrikes.throwables().is_empty() and CombatStrikes.can_hit_from(c, CombatGrid.noah(c), Combat.pos(c, uid))


## Кого из затихшего боя Ной может атаковать сейчас (по коду).
static func attack_targets() -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty():
		return out
	for uid: String in Combat.unit_ids(c):
		if can_attack(uid):
			out.append(uid)
	return out


static func quiet_name(uid: String) -> String:
	var c: Dictionary = WorldState.quiet_combat
	return Combat.unit_name(c, uid) if not c.is_empty() and (c["units"] as Dictionary).has(uid) else uid


## Ной нападает первым: бой снова, его сторона начинает, он — первый.
static func attack(uid: String) -> void:
	if can_attack(uid):
		resume(WorldState.quiet_combat, Combat.NOAH, "")


## Ступень усталости бойца: свежий, запыхался, выдохся (fatigue.json → winded, spent). У Ноя — по силам.
static func tier_in(c: Dictionary, id: String) -> int:
	if id == Combat.NOAH:
		return CombatForce.tier(c)
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return Combat.FRESH
	var t: int = int((c["units"][id] as Dictionary).get("tired", 0))
	if t >= int(f.get("spent", 1 << 20)):
		return Combat.SPENT
	if t >= int(f.get("winded", 1 << 20)):
		return Combat.WINDED
	return Combat.FRESH


## Ступень усталости в идущем бою (для показа: поза, слово при наведении, значок Ноя). -1 — нет боя.
static func tier(id: String) -> int:
	var c: Dictionary = WorldState.combat
	if c.is_empty() or (id != Combat.NOAH and not (c["units"] as Dictionary).has(id)):
		return -1
	return tier_in(c, id)


## Слово при наведении: «запыхался», «выдохся»; свежий и вне боя — пусто. Чисел нет.
static func tier_word(id: String) -> String:
	var t: int = tier(id)
	return TIER_WORDS[t] if t > 0 else ""


## Строка о Ное рядом с ранами, голодом и сном: ступень словом, без чисел.
static func noah_tired_icon() -> String:
	var t: int = tier(Combat.NOAH)
	return "≈ " + TIER_WORDS[t] if t > 0 else ""


## Шагов за ход: выдохся — меньше на fatigue.json → spent_moves (не меньше одного).
static func moves(c: Dictionary, uid: String) -> int:
	var m: int = int(c["units"][uid]["moves"])
	if tier_in(c, uid) >= Combat.SPENT:
		m = maxi(1, m - int(ArcData.fatigue_data().get("spent_moves", 0)))
	return CombatGrid.steps(m + CombatChase.run_bonus(c, uid), c)


static func noah_moves(c: Dictionary) -> int:
	return CombatGrid.steps(Combat.NOAH_MOVES, c)


## Удар (и мимо тоже), хватка, бег в погоне — работа: от неё устают в конце раунда. Удар вне очереди и шаги
## в бою не в счёт: беготнёй Ноя враг сам себя не открывает (решение автора 27.12.2026, #707).
static func work(c: Dictionary, uid: String) -> void:
	if uid == Combat.actor and (c["units"] as Dictionary).has(uid):
		c["units"][uid]["worked"] = true


## Выдохся — любой пришедшийся удар, даже не ранивший, сбивает с ног: лежит до своего хода и весь
## свой ход встаёт (раздел 15, «Усталость»). Ноя без сил не сбивает: он открыт, и этого довольно.
static func knock(c: Dictionary, target: String) -> void:
	if target == Combat.NOAH or not Combat.active(c, target) or tier_in(c, target) < Combat.SPENT or Combat.down(c, target):
		return
	c["units"][target]["down"] = 1
	Combat.tell("%s падает без сил" % Combat.unit_name(c, target), target, "без сил")


## Конец раунда: кто в этот ход бил или был ранен, устаёт на прибавку по выносливости. Прочие — нет.
static func tire(c: Dictionary) -> void:
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return
	var gain: Dictionary = f.get("gain", {})
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		if Combat.active(c, uid) and bool(u["worked"]):
			u["tired"] = int(u["tired"]) + int(gain.get(str(u["stamina"]), 0))


## Мысль Ноя, когда сил у него стало заметно меньше (#4): fatigue.json → noah_thoughts [свежий, запыхался,
## выдохся], иначе слова по умолчанию. Только показ.
static func tier_thought(t: int) -> String:
	var own: Array = ArcData.fatigue_data().get("noah_thoughts", [])
	if t < own.size() and str(own[t]) != "":
		return str(own[t])
	return TIER_THOUGHTS[clampi(t, 0, TIER_THOUGHTS.size() - 1)]


# --- мир между ходами -----------------------------------------------------
