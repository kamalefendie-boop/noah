class_name CombatMemory
## Бой: память боя по бойцам, планы и значки над бойцами, «увидел — знаю».
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## Планы без дела (ждёт, подойдёт, ищет): в память боя пишутся, но новым для цены застоя не считаются.
const IDLE_WAYS: Array[String] = ["wait", "move", "search"]

## Ход боя, до которого Ной раньше не доживал, — новое для цены застоя и «в этот раз — дальше», но
## только если в этот ход кто-то целился в Ноя или Ной нападал: пустые ходы нового не дают и
## двойную цену смерти не обходят (ревью Fable 11.12, П9). В шаге смерти — ничего (К5).
static func note_turn(c: Dictionary) -> void:
	if not records(c) or DeathMark.pending():
		return
	var cid: String = str(c["id"])
	if int(c["turn"]) <= int(Head.combat_turns.get(cid, 0)):
		return
	Head.combat_turns[cid] = int(c["turn"])
	Head.note_new()
	Head.further += 1  # «В этот раз — дальше»


## План бойца строкой для памяти намерений и значка: «strike:цель», «shoot:цель», «move», «flee», …
static func intent(uid: String) -> String:
	return intent_of(WorldState.combat, uid)


static func intent_of(c: Dictionary, uid: String) -> String:
	var u: Dictionary = c["units"][uid]
	var p: Dictionary = u["plan"]
	if p.is_empty():
		return "none"
	var way: String = str(p["way"])
	return way + ":" + str(p["target"]) if str(p["target"]) != "" else way


## Подпись значка: «⚔ Ноя», «➶ <имя>»… target — код бойца.
static func intent_label(value: String) -> String:
	var parts: PackedStringArray = value.split(":")
	var way: String = parts[0]
	var who: String = ""
	if parts.size() > 1:
		who = "Ноя" if parts[1] == Combat.NOAH else str((WorldState.combat.get("units", {}) as Dictionary).get(parts[1], {}).get("name", parts[1]))
	match way:
		"strike":
			return "⚔ ударит " + who
		"swing":
			return "⚔ будет бить"
		"shoot":
			return "➶ выстрелит в " + who
		"move":
			return "→ подойдёт"
		"flee":
			return "↺ побежит"
		"search":
			return "? ищет " + who
		"steal":
			return "✋ стащит нож"
		"abduct":
			return "⇠ утащит " + who
		"guard":
			return "🛡 прикроет Ноя от " + who
		"grab":
			return "✋ схватит Ноя"
		"wait":
			return "· ждёт"
	return ""


# --- память боя и значки (раздел 15, «Память боя — по бойцам», «Ложные значки») -------------


## Сохраняем только увиденное самим Ноем. Никаких записей при отрисовке или симуляции.
static func observe_bushes(c: Dictionary, actor: String = "") -> void:
	if c.is_empty() or not records(c) or not Combat.active(c,Combat.NOAH):
		return
	if not is_same(c,WorldState.combat) and not is_same(c,WorldState.quiet_combat):
		return
	var candidates: Array[String] = []
	if actor == "":
		candidates = Combat.unit_ids(c)
	else:
		candidates.append(actor)
	for uid: String in candidates:
		if not Combat.active(c,uid) or not Combat.opponents(c,Combat.NOAH,uid):
			continue
		var at := Combat.pos(c,uid)
		var key := str(c.id)+":"+uid
		var old: Dictionary = Head.bush_memory.get(key,{})
		if old.get("grid", 2) != CombatGrid.kind(c):
			old = {}  # запомнил на другой сетке боя — место уже не то
		if not Grid.in_bush(CombatGrid.world(at, c)) and old.is_empty():
			continue
		var seen := Combat.sees(c,Combat.NOAH,uid,true)
		if seen and Grid.in_bush(CombatGrid.world(at, c)):
			var u: Dictionary = c.units[uid]
			var entry := {"battle":str(c.id),"uid":uid,"x":at.x,"y":at.y,"dir":int(u.dir),
					"life":Head.total_lives,"kind":str(u.get("kind","")),"ai":str(u.get("ai","")),"grid":CombatGrid.kind(c)}
			if old != entry:
				Head.bush_memory[key] = entry
				Head.dirty = true
		elif not old.is_empty() and old.life < Head.total_lives:
			var spot := Vector2i(old.x,old.y)
			if seen or (Combat.noah_sees_cell(c,spot) and not Perception.bush_hides(WorldState.noah_cell(), CombatGrid.world(spot, c), false)):
				# Проверил укрытие или увидел бойца в другом месте. До следующего возврата.
				old.life = Head.total_lives
				Head.dirty = true


## У воспоминания нет доступа к сегодняшней позиции скрытого врага.
static func remembered_bushes(c: Dictionary) -> Dictionary:
	var result := {}
	if c.is_empty() or not c.get("noah",false) or DeathMark.pending():
		return result
	for key: String in Head.bush_memory:
		var m: Dictionary = Head.bush_memory[key]
		if m.battle != c.id or m.get("grid", 2) != CombatGrid.kind(c) or m.life >= Head.total_lives:
			continue
		var spot := Vector2i(m.x,m.y)
		if not Grid.in_bush(CombatGrid.world(spot, c)) or not Combat.noah_sees_cell(c,spot) or not Perception.bush_hides(WorldState.noah_cell(), CombatGrid.world(spot, c), false):
			continue
		if not Combat.active(c,m.uid) or not Combat.sees(c,Combat.NOAH,m.uid,true):
			result[key] = m
	return result


static func _shown_key(c: Dictionary) -> String:
	return "%s:%d:%d" % [str(c["id"]), int(c["turn"]), Head.total_lives]


## Пишет ли бой в голову: только бой с Ноем и не пассивный прогон.
static func records(c: Dictionary) -> bool:
	return bool(c["noah"]) and not RunState.building and not RunState.simulating


## Ной видел, как боец выполнял план: +1 в памяти этого боя у этого бойца. hit — боец ударил,
## выстрелил или схватил самого Ноя: помнится и в шаге смерти (убийца). Новым для цены застоя
## план без дела (IDLE_WAYS) не считается, а в шаге смерти нового нет вовсе (Head.note_new).
static func remember(c: Dictionary, uid: String, plan: String, hit: bool = false) -> void:
	if not records(c) or plan == "none" or (DeathMark.pending() and not hit):
		return
	var cid: String = str(c["id"])
	if not Head.combat_memory.has(cid):
		Head.combat_memory[cid] = {}
	var units: Dictionary = Head.combat_memory[cid]
	if not units.has(uid):
		units[uid] = {}
	var plans: Dictionary = units[uid]
	# Пустой план (ждёт, подойдёт, ищет) — не новое (ревью Fable 11.12, П9); в шаге смерти — тоже.
	var fresh: bool = not IDLE_WAYS.has(plan.get_slice(":", 0)) and not DeathMark.pending()
	if int(plans.get(plan, 0)) == 0 and fresh:
		Trace.write("combat_new", [plan])  # лог: новое в памяти боя — награда жизни
	if int(plans.get(plan, 0)) < 3 and fresh:
		# План или реакция этого бойца в первый, второй или третий раз — для цены застоя это новое
		# («стало твёрже», ревью наград R1); с четвёртого — уже застой.
		Head.note_new()
	plans[plan] = int(plans.get(plan, 0)) + 1
	Head.dirty = true


## Сколько раз Ной видел у этого бойца этот план (в этом бою).
static func seen_count(cid: String, uid: String, plan: String) -> int:
	return int(((Head.combat_memory.get(cid, {}) as Dictionary).get(uid, {}) as Dictionary).get(plan, 0))


static func weapon_kind(c: Dictionary, uid: String) -> String:
	var u: Dictionary = c["units"][uid]
	if int(u["reach"]) >= 2:
		return "reach"
	return "heavy" if str(u["weapon"]) == "heavy" else "light"


## Значки хода: над бойцом — его настоящий план, если Ной этот план у него уже видел. На стрессе
## значок может врать (правило трёх раз): виденный раз — с шансом из stress.json, дважды — реже,
## трижды — никогда. Врёт ли — решает голова один раз за жизнь на план бойца (без мигания).
static func compute_shown(c: Dictionary) -> void:
	Combat.shown = {}
	Combat.shown_for = _shown_key(c)
	var cid: String = str(c["id"])
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		if str(u["out"]) != "" or (u["plan"] as Dictionary).is_empty():
			continue
		var real: String = intent(uid)
		var n: int = seen_count(cid, uid, real)
		if n <= 0:
			# Тяжёлый замах видно всегда — что будет бить; кого и куда, знает только тот, кто видел.
			if str(u["weapon"]) == "heavy" and str((u["plan"] as Dictionary)["way"]) == "strike":
				Combat.shown[uid] = {"value": "swing", "seen": 1}
			continue
		var value: String = real
		if _lies(cid, uid, real, n):
			value = _false_plan(cid, uid, real)
		Combat.shown[uid] = {"value": value, "seen": mini(n, 3)}


static func _lies(cid: String, uid: String, plan: String, seen: int) -> bool:
	if seen >= 3:
		return false
	var odds: Array = Growth.stage().get("false_icons", [])
	if odds.size() < seen or int(odds[seen - 1]) <= 1:
		return false
	var key: String = "lie:%s:%d:%s:%s:%s" % [str(Rng.head.seed), Head.total_lives, cid, uid, plan]
	return Variants.roll_of(key, int(odds[seen - 1])) == 0


## Неверный значок: другой план, который Ной у этого бойца видел, а если других не было —
## «подойдёт» вместо удара и удар по Ною вместо всего остального.
static func _false_plan(cid: String, uid: String, real: String) -> String:
	var others: Array = ((Head.combat_memory.get(cid, {}) as Dictionary).get(uid, {}) as Dictionary).keys()
	others.erase(real)
	others.erase(Combat.REACT_KEY)
	others.sort()
	if not others.is_empty():
		var key: String = "lie_pick:%s:%d:%s:%s:%s" % [str(Rng.head.seed), Head.total_lives, cid, uid, real]
		return str(others[Variants.roll_of(key, others.size())])
	return "move" if not real.begins_with("move") else "strike:" + Combat.NOAH


## Значки хода (для тестов и интерфейса): боец -> {value, seen}.
static func shown_icons() -> Dictionary:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return {}
	if Combat.shown_for != _shown_key(c):
		compute_shown(c)
	return Combat.shown


## План с Ноем: ударит или выстрелит в Ноя, схватит, прикроет, утащит. Тяжёлый замах — тоже: в кого, не ясно.
static func involves_noah(value: String) -> bool:
	return value == "swing" or value.ends_with(":" + Combat.NOAH) or value.begins_with("guard") or value.begins_with("grab")


## Значок над бойцом (только интерфейс), одинаково для врагов и своих: постоянно — только планы
## с Ноем, остальные — у бойца под курсором (решено 10 декабря 2026).
static func icon(uid: String, hovered: bool) -> String:
	var shown: Dictionary = shown_icons()
	if not shown.has(uid):
		return ""
	var value: String = str(shown[uid]["value"])
	if not hovered and not involves_noah(value):
		return ""
	return intent_label(value)


## Насколько твёрд значок: 1 — бледный (видел раз), 2 — плотнее, 3 — твёрдый с контуром.
static func icon_strength(uid: String) -> int:
	var shown: Dictionary = shown_icons()
	return int(shown[uid]["seen"]) if shown.has(uid) else 0


## «Увидел — знаю» (раздел 15): клетки, которые видимые противники Ноя держат под ударом, — только
## у тех, чей вид оружия Ной хоть раз видел в реакции (зона удара, удар вне очереди).
static func known_threat_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c: Dictionary = WorldState.combat
	if c.is_empty() or not bool(c["noah"]):
		return out
	for uid: String in Combat.unit_ids(c):
		if not Combat.active(c, uid) or not Combat.opponents(c, uid, Combat.NOAH) or not Combat.noah_sees(uid):
			continue
		if int(Head.reactions_seen.get(weapon_kind(c, uid), 0)) <= 0:
			continue
		var at: Vector2i = Combat.pos(c, uid)
		var r: int = CombatStrikes.reach(c, uid)
		var near: int = CombatStrikes.nearest_reach(c, uid)
		for dx: int in range(-r, r + 1):
			for dy: int in range(-r, r + 1):
				var cell: Vector2i = at + Vector2i(dx, dy)
				if cell == at or out.has(cell) or not CombatGrid.walkable(cell, c):
					continue
				var d: int = Rules.dist(at, cell)
				if d < near:
					continue  # копью вплотную не размахнуться
				if d > 1 and not CombatGrid.clear(c, at, cell):
					continue
				if Combat.see(c, at, Combat.unit_dir(c, uid), cell):
					out.append(cell)
	return out


# --- кто где, кто кого видит ------------------------------------------------
