class_name CombatAI
## Бой: ИИ бойцов — боевой дух, выбор плана, срывы, выбор места, обход клеток под ударом, бегство.
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## ИИ: место, откуда удар не пробьёт цель (в лоб по броне), дороже — ищут бок или спину.
const PIERCE_MISS: int = 150

const MORALE_LABELS: Array[String] = ["держится", "дрогнула", "бежит"]

## Свободный противник: может ударить меня, ничем другим не занят — его план на меня
## или без цели, а сам он рядом.
static func _free_threat(c: Dictionary, o: String, me: String) -> bool:
	if o == Combat.NOAH or not Combat._active(c, o) or Combat._civilian(c, o):
		return false
	var p: Dictionary = c["units"][o]["plan"]
	if p.is_empty():
		return false
	if str(p["target"]) == me:
		return true
	return str(p["target"]) == "" and Rules.dist(Combat._pos(c, o), Combat._pos(c, me)) <= 2


# --- боевой дух -------------------------------------------------------------


## Три состояния стороны: 0 держится, 1 дрогнула, 2 бежит. Сдвигают: выбыл вожак,
## выбыла половина, остался один из нескольких, для своих — нечисть или огонь (черта fearsome у
## противника). Живой вожак на виду у своих держит сторону не ниже «дрогнула»; berserk не бежит.
static func _update_morale(c: Dictionary) -> void:
	var sides: Dictionary = {}
	for uid: String in Combat._ids(c):
		sides[str(c["units"][uid]["side"])] = true
	for s: Variant in sides:
		var side: String = str(s)
		var total: int = 0
		var gone: int = 0
		var leader_out: bool = false
		var leaders: Array[String] = []
		var fear: bool = false
		for uid: String in Combat._ids(c):
			var u: Dictionary = c["units"][uid]
			if str(u["side"]) != side:
				if str(u["out"]) == "" and (u["traits"] as Array).has("fearsome"):
					fear = true
				continue
			if str(u["ai"]) == "civilian":
				continue
			total += 1
			if (u["traits"] as Array).has("leader"):
				if str(u["out"]) != "":
					leader_out = true
				else:
					leaders.append(uid)
			if str(u["out"]) != "":
				gone += 1
		var level: int = 0
		if leader_out:
			level += 1  # вожак выбыл — сторона на ступень ниже
		if total > 0 and gone * 2 >= total:
			level += 1
		# Второй порог потерь: остался один — бежит (ревью Fable 11.12, Б6). Рядом с живым Ноем свой не
		# один: последний из своих встаёт за Ноя («защищать больше некого», раздел 15).
		if gone > 0 and total - gone == 1 and not (side == Combat.CAMP and Combat._active(c, Combat.NOAH)):
			level += 1
		if fear and side == Combat.CAMP:
			level += 1
		level = mini(level, 2)
		# Вожак (раздел 15, решено 10 декабря 2026): пока он жив и его видят свои, сторона не
		# бежит — самое большее дрогнет.
		if level >= 2 and _leader_seen(c, side, leaders):
			level = 1
		if (c["routed"] as Array).has(side):
			level = 2  # «продержаться» выполнено — враги отступают
		var before: int = int((c["morale"] as Dictionary).get(side, 0))
		c["morale"][side] = level
		if level > before:
			Combat.combat_log.emit("Сторона %s: %s" % ["своих" if side == Combat.CAMP else "врага", MORALE_LABELS[level]])


## Живого вожака видит хоть кто-то из своих (не он сам и не небоец).
static func _leader_seen(c: Dictionary, side: String, leaders: Array[String]) -> bool:
	for l: String in leaders:
		for uid: String in Combat._ids(c):
			var u: Dictionary = c["units"][uid]
			if uid != l and str(u["side"]) == side and str(u["out"]) == "" and str(u["ai"]) != "civilian" \
					and Combat._sees(c, uid, l):
				return true
	return false


static func _morale(c: Dictionary, uid: String) -> int:
	return int((c["morale"] as Dictionary).get(str(c["units"][uid]["side"]), 0))


static func _breaks(c: Dictionary, uid: String) -> bool:
	if Combat._has_trait(c, uid, "berserk"):
		return false
	var m: int = _morale(c, uid)
	return m >= 2 or (m == 1 and Combat._has_trait(c, uid, "coward"))


# --- план -------------------------------------------------------------------


## План в начале хода — только из отпечатка боя (раздел 15, «Поведение бойцов»).
static func _choose_plan(c: Dictionary, uid: String) -> Dictionary:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = Combat._known(c, uid)
	if Combat._civilian(c, uid):
		return {"way": "flee" if not known.is_empty() else "wait", "target": "", "cell": [0, 0]}
	# С женщиной на руках — тащит её прочь, что бы ни было.
	if str(u["carry"]) != "":
		return {"way": "abduct", "target": str(u["carry"]), "cell": [0, 0]}
	if int(u["loot"]) > 0:
		return {"way": "flee", "target": "", "cell": [0, 0]}
	if _breaks(c, uid):
		# Вор подбирает нож, только когда его сторона бежит, и только если нож на пути прочь.
		return _steal_plan(c, uid, {"way": "flee", "target": "", "cell": [0, 0]})
	var way: String = "shoot" if str(u["ai"]) == "ranged" else "strike"
	if known.is_empty():
		return {"way": "wait", "target": "", "cell": [0, 0]}
	# Аура смерти на «грани»: Ной рядом — суеверный пятится.
	if _aura(c, uid) >= 2 and known.has(Combat.NOAH) and Rules.dist(Combat._pos(c, uid), Combat._pos(c, Combat.NOAH)) <= 2:
		return {"way": "flee", "target": "", "cell": [0, 0]}
	known = _aura_filter(c, uid, known)
	# 0. Похитители (черта abductor, у гоблинов — kinds.json) мужчин убивают, а женщин утаскивают
	# живыми (концепт, «Гоблины»).
	if Combat._has_trait(c, uid, "abductor"):
		var women: Array[String] = []
		for o: String in known:
			if CombatHolds._is_woman(c, o):
				women.append(o)
		if not women.is_empty():
			return {"way": "abduct", "target": _nearest(c, uid, women), "cell": [0, 0]}
	# 0а. Кто видел, как Ной режет своих, бьёт его первым (занятый бережёт спину — в _act).
	if (c["avengers"] as Array).has(uid) and known.has(Combat.NOAH) and Combat._active(c, Combat.NOAH) and _can_hurt(c, uid, Combat.NOAH):
		return {"way": way, "target": Combat.NOAH, "cell": [0, 0]}
	# 1. Открытая спина рядом — две раны без риска.
	var backs: Array[String] = []
	for o: String in known:
		if _can_hurt(c, uid, o) and Combat._reachable_now(c, uid, o) and not Combat._sees(c, o, uid) and not Combat._civilian(c, o) \
				and not (Combat._has_trait(c, uid, "abductor") and CombatHolds._is_woman(c, o)):
			backs.append(o)
	if not backs.is_empty():
		return {"way": way, "target": _nearest(c, uid, backs), "cell": [0, 0]}
	# 2. Кто бьёт по слабости (preys_on_weak), не мстит; остальные бьют того, кто их ранил.
	var grudge: String = str(u["grudge"])
	if not Combat._has_trait(c, uid, "preys_on_weak") and known.has(grudge):
		return {"way": way, "target": grudge, "cell": [0, 0]}
	# 3. Свои защищают Ноя низшим приоритетом: если им самим ничего не грозит, если между ними
	# долг (в любую сторону) или если защищать больше некого. Изгоя (после публичной порки)
	# защищают, только если между ними долг.
	var guards: bool = _in_debt(uid) if Catches.is_outcast() else \
			(not _threatened(c, uid) or _in_debt(uid) or _alone_with_noah(c, uid))
	if str(u["side"]) == Combat.CAMP and Combat._active(c, Combat.NOAH) and guards:
		var at_noah: Array[String] = []
		for o: String in known:
			var op: Dictionary = c["units"][o]["plan"] if o != Combat.NOAH else {}
			if not op.is_empty() and str(op["target"]) == Combat.NOAH:
				at_noah.append(o)
		if not at_noah.is_empty():
			return {"way": "guard", "target": _nearest(c, uid, at_noah), "cell": [0, 0]}
	# 4. По повадке: бьющий по слабости — самого слабого, остальные — самого опасного.
	var target: String = _weak_target(c, uid, known) if Combat._has_trait(c, uid, "preys_on_weak") else _human_target(c, uid, known)
	# Стрелок-перебежчик бьёт тех, кто не в укрытии, если такие есть.
	if str(u["style"]) == "skirmisher" and target != "" and _covered(c, target):
		var open: Array[String] = []
		for o: String in known:
			if not _covered(c, o) and _can_hurt(c, uid, o) and Combat._reachable_now(c, uid, o):
				open.append(o)
		if not open.is_empty():
			target = _nearest(c, uid, open)
	if target == "":
		return {"way": "wait", "target": "", "cell": [0, 0]}
	return {"way": way, "target": target, "cell": [0, 0]}


## Вор (черта thief): когда его сторона бежит, подбирает брошенный нож, если тот лежит на пути
## прочь — достать в этот ход и не ближе к противникам, чем он сейчас (решено 10 декабря 2026:
## посреди боя ножи не таскают, нож — единственное оружие Ноя).
static func _steal_plan(c: Dictionary, uid: String, plan: Dictionary) -> Dictionary:
	if not Combat._has_trait(c, uid, "thief") or (c["knives"] as Array).is_empty():
		return plan
	var known: Array[String] = Combat._known(c, uid)
	var here: int = _foe_distance(c, known, Combat._pos(c, uid))
	var reach: Dictionary = Combat._reachable(c, uid)
	var best: Array = []
	for k: Variant in c["knives"]:
		var cell: Vector2i = Vector2i(int((k as Array)[0]), int((k as Array)[1]))
		if not reach.has(cell) or _foe_distance(c, known, cell) < here:
			continue
		if best.is_empty() or int(reach[cell]) < int(best[1]):
			best = [cell, int(reach[cell])]
	if best.is_empty():
		return plan
	var at: Vector2i = best[0]
	return {"way": "steal", "target": "", "cell": [at.x, at.y]}


## До ближайшего известного противника из клетки (никого не знает — далеко).
static func _foe_distance(c: Dictionary, known: Array[String], cell: Vector2i) -> int:
	var d: int = 1 << 20
	for o: String in known:
		d = mini(d, Rules.dist(cell, Combat._pos(c, o)))
	return d


## Ной должен этому человеку, и срок ещё не вышел: кредитор бережёт должника — мёртвый не заплатит
## (раздел 15, «Защита Ноя»; изменено по ревью наград R5: раньше долг в любую сторону).
static func _in_debt(uid: String) -> bool:
	return Catches.owed_in_time(uid)


## Из своих в бою больше некого защищать, кроме Ноя.
static func _alone_with_noah(c: Dictionary, uid: String) -> bool:
	for o: String in Combat._ids(c):
		if o != uid and Combat._active(c, o) and str(c["units"][o]["side"]) == Combat.CAMP:
			return false
	return true


static func _covered(c: Dictionary, id: String) -> bool:
	return Perception.zone_flag(Combat._pos(c, id), "cover") != ""


## Кому сейчас что-то грозит: кто-то из противников планирует бить его.
static func _threatened(c: Dictionary, uid: String) -> bool:
	for o: String in Combat._all(c):
		if o == Combat.NOAH or not Combat._opponents(c, uid, o):
			continue
		var p: Dictionary = c["units"][o]["plan"]
		if not p.is_empty() and str(p["target"]) == uid:
			return true
	return false


## Лёгким оружием латника не ранить, пока он стоит: такого не выбирают целью
## (гоблины латника не трогают — у них всё оружие лёгкое).
static func _can_hurt(c: Dictionary, uid: String, o: String) -> bool:
	if str(c["units"][uid]["weapon"]) != "heavy" and CombatStrikes._armor(c, o) == "plate" and not Combat._down(c, o):
		return false
	return true


## Гоблины: самого слабого, до кого дотянутся — небойца, лежащего, потом без брони, потом
## в лёгкой. Никого не достать — ближайшего из тех, кого можно.
static func _weak_target(c: Dictionary, uid: String, known: Array[String]) -> String:
	var tiers: Dictionary = {}
	var fallback: Array[String] = []
	for o: String in known:
		if not _can_hurt(c, uid, o) or CombatHolds._is_woman(c, o):
			continue
		fallback.append(o)
		if not Combat._reachable_now(c, uid, o):
			continue
		var tier: int = 0 if (Combat._civilian(c, o) or Combat._down(c, o)) else (1 if CombatStrikes._armor(c, o) == "none" else 2)
		if not tiers.has(tier):
			tiers[tier] = [] as Array[String]
		(tiers[tier] as Array[String]).append(o)
	for t: int in [0, 1, 2]:
		if tiers.has(t):
			return _nearest(c, uid, tiers[t])
	return _nearest(c, uid, fallback) if not fallback.is_empty() else ""


## Люди: самого опасного, потом ближайшего. Небойцов не бьют, пока есть бойцы.
static func _human_target(c: Dictionary, uid: String, known: Array[String]) -> String:
	var fighters: Array[String] = []
	for o: String in known:
		if not Combat._civilian(c, o):
			fighters.append(o)
	if fighters.is_empty():
		fighters = known
	var best: Array[String] = []
	var top: int = -1
	for o: String in fighters:
		var d: int = Combat._danger(c, o)
		if d > top:
			top = d
			best = [o]
		elif d == top:
			best.append(o)
	return _nearest(c, uid, best)


## Ближайший; между равными — поток боя.
static func _nearest(c: Dictionary, uid: String, ids: Array[String]) -> String:
	if ids.is_empty():
		return ""
	var me: Vector2i = Combat._pos(c, uid)
	var best: Array[String] = []
	var bd: int = 1 << 20
	for o: String in ids:
		var d: int = Rules.dist(me, Combat._pos(c, o))
		if d < bd:
			bd = d
			best = [o]
		elif d == bd:
			best.append(o)
	best.sort()
	return best[Rng.combat_roll(str(c["start_fp"]), uid, 0, best.size())]


## В начале хода боец поворачивается к цели плана: так он и стоит, пока ходит Ной.
static func _face_plan(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var p: Dictionary = u["plan"]
	if p.is_empty() or str(p["target"]) == "" or not Combat._active(c, str(p["target"])):
		return
	if Rules.dist(Combat._pos(c, uid), Combat._pos(c, str(p["target"]))) > CombatFatigue._moves(c, uid) + int(u["reach"]) + 1:
		return
	var dir: int = Rules.dir_towards(Combat._pos(c, uid), Combat._pos(c, str(p["target"])))
	# В начале хода боец не поворачивается спиной к тому, кто его держит: это он сделает
	# только в свой ход, под удар вне очереди.
	var me: Vector2i = Combat._pos(c, uid)
	for a: String in CombatStrikes._reactors(c):
		if CombatStrikes._can_react(c, a) and CombatStrikes._threatens(c, a, uid) and not CombatStrikes._busy(c, a, uid) \
				and Perception.can_see_cell(me, int(u["dir"]), Combat._pos(c, a)) and not Perception.can_see_cell(me, dir, Combat._pos(c, a)):
			return
	u["dir"] = dir


# --- команды Ноя ----------------------------------------------------------
# Ход Ноя — перемещение и одно действие (концепт, «Ход Ноя»). Действий три: идти (cmove),
# ударить или бросить (клик по врагу: рядом — cstab, дальше — cthrow того, что выбрано в
# полоске; пригвоздить и точный — режимы броска), затаиться (chide). Схватили — cfree
# (вырваться) или, со ступенью навыка, удар по держащему. Ответ на хватку — cgrab.


## Клетки, уйти с которых бойцу стоит удара: в досягаемости и в конусе не занятого противника.
static func _threat_cells(c: Dictionary, uid: String) -> Dictionary:
	var out: Dictionary = {}
	for a: String in CombatStrikes._reactors(c):
		if a == uid or not CombatStrikes._can_react(c, a) or not Combat._opponents(c, a, uid) or CombatStrikes._busy(c, a, uid):
			continue
		var at: Vector2i = Combat._pos(c, a)
		var r: int = CombatStrikes._reach(c, a)
		for dx: int in range(-r, r + 1):
			for dy: int in range(-r, r + 1):
				var cell: Vector2i = at + Vector2i(dx, dy)
				if cell != at and Combat._see(c, at, Combat._dir(c, a), cell) \
						and (Rules.dist(at, cell) <= 1 or Perception.line_clear(at, cell)):
					out[cell] = true
	return out


## Путь к клетке в обход клеток под ударом: они не закрыты, а дороги, поэтому мимо них
## можно пройти по диагонали, а сквозь — только если обхода нет.
## threats и occ — клетки под ударом и занятые клетки, если уже посчитаны для этого бойца (поиск места
## перебирает десятки клеток при том же положении всех; аудит Fable 11 декабря 2026, П7).
static func _route(c: Dictionary, uid: String, to: Vector2i, threats: Variant = null, occ: Variant = null) -> Array[Vector2i]:
	var me: Vector2i = Combat._pos(c, uid)
	if to == me:
		return []
	var marked: Array[Vector2i] = []
	var tc: Dictionary = threats if threats != null else _threat_cells(c, uid)
	for cell: Variant in tc:
		var v: Vector2i = cell
		if v != to and v != me and World.grid.is_in_boundsv(v):
			World.grid.set_point_weight_scale(v, 100.0)
			marked.append(v)
	for k: Variant in c["oil"]:
		var v: Vector2i = Vector2i(int((k as Array)[0]), int((k as Array)[1]))
		if v != to and not marked.has(v) and World.grid.is_in_boundsv(v):
			World.grid.set_point_weight_scale(v, 50.0)
			marked.append(v)
	var p: Array[Vector2i] = Combat._path(c, uid, to, true, occ)
	for v: Vector2i in marked:
		World.grid.set_point_weight_scale(v, 1.0)
	return p


## Цена пути в ранах: уход с клеток под ударом и вход в чужие зоны.
static func _route_risk(c: Dictionary, uid: String, route: Array[Vector2i]) -> int:
	var cost: int = 0
	var prev: Vector2i = Combat._pos(c, uid)
	for cell: Vector2i in route:
		cost += CombatStrikes._leave_cost(c, uid, prev) + CombatStrikes._zone_cost(c, uid, prev, cell)
		prev = cell
	return cost


## Ход бойца: план или его срыв (четыре причины), с бережением спины.
static func _act(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	if int(u["lost"]) > 0:
		u["lost"] = int(u["lost"]) - 1
		Combat.combat_log.emit("%s пропускает действие" % u["name"])
		return
	if int(u["down"]) > 0:
		u["down"] = int(u["down"]) - 1
		return
	if CombatHolds._holder(c) == uid:
		if not _breaks(c, uid):
			CombatHolds._hold_act(c, uid)
			return
		c["held"] = {}  # сторона бежит — бросает Ноя и бежит сам
	if CombatHolds._wants_grab(c, uid):
		CombatHolds._start_grab(c, uid)
		return
	var plan: Dictionary = u["plan"]
	if plan.is_empty():
		return
	var way: String = str(plan["way"])
	if str(u["carry"]) != "":
		CombatHolds._drag(c, uid)
		return
	if way == "abduct" and not _breaks(c, uid):
		CombatHolds._abduct(c, uid, str(plan["target"]))
		return
	# Срыв: сторона дрогнула или бежит (вор при бегстве сначала хватает нож — план steal).
	if way == "flee" or (way != "steal" and _breaks(c, uid)):
		_flee(c, uid)
		return
	if way == "grab":
		# Схватить не вышло (Ной отошёл или смерть уже не грозит) — бьёт того, кто метит в него.
		var at_me: Array[String] = []
		for o: String in Combat._known(c, uid):
			var op: Dictionary = c["units"][o]["plan"] if o != Combat.NOAH else {}
			if not op.is_empty() and str(op["target"]) == uid and Combat._active(c, o):
				at_me.append(o)
		var t: String = _nearest(c, uid, at_me)
		if t != "":
			_engage(c, uid, t)
		return
	if way == "wait":
		if str(u["hurt_by"]) != "" and Combat._active(c, str(u["hurt_by"])):
			_engage(c, uid, str(u["hurt_by"]))
		return
	if way == "steal":
		_steal(c, uid, Vector2i(int((plan["cell"] as Array)[0]), int((plan["cell"] as Array)[1])))
		return
	var target: String = str(plan["target"])
	if not Combat._active(c, target):
		var known: Array[String] = Combat._known(c, uid)
		target = _nearest(c, uid, known)
		if target == "":
			return
	# «Кто режет наших»: занятый (на него метит свободный противник) к Ною поворачивается, только если
	# найдёт место, откуда видны оба; не нашёл — держит фронт, Ной у него следующий.
	if target == Combat.NOAH and (c["avengers"] as Array).has(uid):
		var busy: Array[String] = _free_threats(c, uid, Combat.NOAH)
		if not busy.is_empty():
			var front: String = _nearest(c, uid, busy)
			if _cover_both(c, uid, Combat.NOAH, front):
				return
			Combat.combat_log.emit("%s держит фронт: перед ним %s, Ной — следующий" % [u["name"], Combat._name(c, front)])
			_engage(c, uid, front)
			return
	# Срыв: ранили в этот ход — бьёт обидчика. Но спину свободному противнику не подставит.
	var x: String = str(u["hurt_by"])
	if x != "" and x != target and Combat._active(c, x):
		if _free_threat(c, target, uid):
			if _cover_both(c, uid, x, target):
				return
			Combat.combat_log.emit("%s не оборачивается: перед ним %s" % [u["name"], Combat._name(c, target)])
		else:
			target = x
	# Срыв: цель спряталась — идёт туда, где видел её последний раз.
	if target == Combat.NOAH and WorldState.hidden and Rules.dist(Combat._pos(c, uid), Combat._pos(c, Combat.NOAH)) > Perception.VIEW_HIDDEN:
		var seen: Dictionary = u["seen"]
		if seen.has(Combat.NOAH):
			var last: Vector2i = _free_near(c, uid, Vector2i(int((seen[Combat.NOAH] as Array)[0]), int((seen[Combat.NOAH] as Array)[1])))
			if last != Vector2i(-1, -1):
				Combat._walk(c, uid, Combat._path(c, uid, last), CombatFatigue._moves(c, uid))
		return
	_engage(c, uid, target)


## Куда идти к клетке cell: она сама, если свободна (или боец уже там); занята — соседняя свободная
## с самым коротким путём (первая по WorldState.DIRS из равных); некуда — (-1, -1).
static func _free_near(c: Dictionary, uid: String, cell: Vector2i) -> Vector2i:
	var me: Vector2i = Combat._pos(c, uid)
	var occ: Array[Vector2i] = Combat._occupied(c, uid)
	if cell == me or (World.is_walkable(cell) and not occ.has(cell)):
		return cell
	var best: Vector2i = Vector2i(-1, -1)
	var best_len: int = 1 << 20
	for d: Vector2i in WorldState.DIRS:
		var near: Vector2i = cell + d
		if near == me:
			return me
		if occ.has(near) or not World.is_walkable(near):
			continue
		var p: Array[Vector2i] = Combat._path(c, uid, near, true, occ)
		if not p.is_empty() and p.size() < best_len:
			best_len = p.size()
			best = near
	return best


## Подойти и ударить (или выстрелить). Место выбирается так, чтобы свободные противники
## оставались в конусе; путь перекрыт противником — бьёт того, кто перекрыл.
static func _engage(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	if str(u["ai"]) == "ranged":
		_engage_ranged(c, uid, target)
		return
	if Combat._in_reach(c, uid, Combat._pos(c, uid), target):
		# Копейщик вплотную отступает на свою дистанцию, обходчик заходит за спину —
		# если это не стоит удара вне очереди (место выбирает _best_spot с ценой риска).
		if str(u["style"]) != "":
			var spot: Vector2i = _best_spot(c, uid, target)
			if spot != Vector2i(-1, -1) and spot != Combat._pos(c, uid):
				Combat._walk(c, uid, _route(c, uid, spot), CombatFatigue._moves(c, uid))
		CombatStrikes._face_and_strike(c, uid, target)
		return
	var cell: Vector2i = _best_spot(c, uid, target)
	if cell != Vector2i(-1, -1):
		Combat._walk(c, uid, _route(c, uid, cell), CombatFatigue._moves(c, uid))
		CombatStrikes._face_and_strike(c, uid, target)
		return
	# Цель не достать за ход: путь перекрыт противником — бьёт его.
	var blocker: String = _blocker(c, uid, target)
	if blocker != "":
		Combat.combat_log.emit("%s бьёт того, кто встал на пути: %s" % [u["name"], Combat._name(c, blocker)])
		if Combat._in_reach(c, uid, Combat._pos(c, uid), blocker):
			CombatStrikes._face_and_strike(c, uid, blocker)
			return
		var bspot: Vector2i = _best_spot(c, uid, blocker)
		if bspot != Vector2i(-1, -1):
			Combat._walk(c, uid, _route(c, uid, bspot), CombatFatigue._moves(c, uid))
			CombatStrikes._face_and_strike(c, uid, blocker)
			return
	# Иначе — ближе к цели одним из одинаково коротких подходов.
	_approach(c, uid, target)
	if Combat._active(c, uid) and Combat._active(c, target):
		Combat._turn(c, uid, Rules.dir_towards(Combat._pos(c, uid), Combat._pos(c, target)))


static func _engage_ranged(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	# Перебежчик: к нему подошли — отходит, если отход не стоит удара вне очереди.
	if str(u["style"]) == "skirmisher":
		_skirmish_back(c, uid, target)
		if not Combat._active(c, uid) or not Combat._active(c, target):
			return
	if not _can_shoot_from(c, uid, Combat._pos(c, uid), target):
		# Цель далеко или за укрытием (оно держит издалека) — перебегает туда, откуда достанет.
		var spot: Vector2i = _shot_spot(c, uid, target)
		if spot != Vector2i(-1, -1):
			Combat.combat_log.emit("%s перебегает" % u["name"])
			Combat._walk(c, uid, _route(c, uid, spot), CombatFatigue._moves(c, uid))
		else:
			_approach(c, uid, target)
	if not Combat._active(c, uid) or not Combat._active(c, target):
		return
	Combat._turn(c, uid, Rules.dir_towards(Combat._pos(c, uid), Combat._pos(c, target)))
	if Combat._active(c, uid) and Combat._active(c, target) and _can_shoot_from(c, uid, Combat._pos(c, uid), target):
		CombatStrikes._strike(c, uid, target)


## Выстрел из клетки: в дальности, линия чиста, дыма нет; по цели в укрытии — только вблизи.
static func _can_shoot_from(c: Dictionary, uid: String, from: Vector2i, target: String) -> bool:
	var to: Vector2i = Combat._pos(c, target)
	var d: int = Rules.dist(from, to)
	if d > int(c["units"][uid]["range"]) or not Perception.line_clear(from, to) or Combat._smoke_between(c, from, to):
		return false
	return not _covered(c, target) or d <= Combat.COVER_CLOSE


## Куда перебежать за ход, чтобы выстрелить: меньше ран по пути, короче путь.
static func _shot_spot(c: Dictionary, uid: String, target: String) -> Vector2i:
	var reach: Dictionary = Combat._reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var tc: Dictionary = _threat_cells(c, uid)
	var occ: Array[Vector2i] = Combat._occupied(c, uid)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: int = 1 << 20
	for cv: Variant in cells:
		var cell: Vector2i = cv
		if not _can_shoot_from(c, uid, cell, target):
			continue
		var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
		if cell != Combat._pos(c, uid) and (route.is_empty() or route.size() > CombatFatigue._moves(c, uid)):
			continue
		var risk: int = _route_risk(c, uid, route)
		if risk > 0 and risk >= Combat._wounds_left(c, uid):
			continue
		var score: int = risk * Combat.RISK + route.size()
		if score < best_score:
			best_score = score
			best = cell
	return best


## Стрелок отходит от тех, кто подошёл вплотную, на клетку, откуда цель ещё в досягаемости.
static func _skirmish_back(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	var close: Array[String] = []
	for o: String in Combat._all(c):
		if o != uid and Combat._opponents(c, uid, o) and not Combat._civilian(c, o) and Rules.dist(Combat._pos(c, uid), Combat._pos(c, o)) <= 1:
			close.append(o)
	if close.is_empty() or CombatStrikes._leave_cost(c, uid, Combat._pos(c, uid)) > 0:
		return
	var reach: Dictionary = Combat._reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = Combat._pos(c, uid)
	var best_score: int = 1 << 20
	for cv: Variant in cells:
		var cell: Vector2i = cv
		var near: int = 1 << 20
		for o: String in close:
			near = mini(near, Rules.dist(cell, Combat._pos(c, o)))
		if near < 2:
			continue
		var tgt: Vector2i = Combat._pos(c, target)
		var shoots: bool = Rules.dist(cell, tgt) <= int(u["range"]) and Perception.line_clear(cell, tgt)
		var score: int = (0 if shoots else 100) + CombatStrikes._zone_cost(c, uid, Combat._pos(c, uid), cell) * Combat.RISK + int(reach[cell])
		if score < best_score:
			best_score = score
			best = cell
	if best != Combat._pos(c, uid):
		Combat.combat_log.emit("%s отходит" % u["name"])
		Combat._walk(c, uid, Combat._path(c, uid, best), CombatFatigue._moves(c, uid))


## Лучшее место для удара по цели в пределах хода: меньше ран по пути (атака по возможности,
## зоны), меньше открытой спины, короче путь, плюс стиль бойца; между равными — поток боя.
## (-1, -1) — не дойти, не подставившись насмерть.
static func _best_spot(c: Dictionary, uid: String, target: String) -> Vector2i:
	var me: Vector2i = Combat._pos(c, uid)
	var moves: int = CombatFatigue._moves(c, uid)
	var occ: Array[Vector2i] = Combat._occupied(c, uid)
	var threats: Array[String] = _free_threats(c, uid, target)
	var tc: Dictionary = _threat_cells(c, uid)
	var best: Array[Vector2i] = []
	var best_score: int = 1 << 20
	for dy: int in range(-moves, moves + 1):
		for dx: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell != me and (occ.has(cell) or not World.is_walkable(cell)):
				continue
			if not Combat._in_reach(c, uid, cell, target):
				continue
			var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
			if cell != me and (route.is_empty() or route.size() > moves):
				continue
			var risk: int = _route_risk(c, uid, route)
			if risk > 0 and risk >= Combat._wounds_left(c, uid):
				continue
			var dir: int = Rules.dir_towards(cell, Combat._pos(c, target))
			var exposed: int = 0
			for t: String in threats:
				if not Perception.can_see_cell(cell, dir, Combat._pos(c, t)):
					exposed += 1
			# Кто не пробивает цель с этой клетки (в лоб), ищет место сбоку или сзади, как обходчик.
			var pierce: int = 0 if str(c["units"][uid]["ai"]) == "ranged" else (0 if CombatStrikes._would_wound(c, uid, target, cell) > 0 else PIERCE_MISS)
			var score: int = risk * Combat.RISK + exposed * 100 + pierce + route.size() + _style_score(c, uid, cell, target)
			if score < best_score:
				best_score = score
				best = [cell]
			elif score == best_score:
				best.append(cell)
	if best.is_empty():
		return Vector2i(-1, -1)
	return best[Rng.combat_roll(str(c["start_fp"]), uid, 1, best.size())]


## Стиль из данных: копейщик держится на своей досягаемости, обходчик ищет спину цели.
static func _style_score(c: Dictionary, uid: String, cell: Vector2i, target: String) -> int:
	match str(c["units"][uid]["style"]):
		"keep_distance":
			return 40 if Rules.dist(cell, Combat._pos(c, target)) < int(c["units"][uid]["reach"]) else 0
		"flanker":
			return -60 if not Perception.can_see_cell(Combat._pos(c, target), Combat._dir(c, target), cell) else 0
	return 0


## Аура смерти (раздел 16): суеверные и трусы при стадии «кошмары» и выше ставят Ноя
## последней целью, на «грани» отступают, когда он рядом.
static func _aura(c: Dictionary, uid: String) -> int:
	if not bool(c["noah"]) or not (Combat._has_trait(c, uid, "superstitious") or Combat._has_trait(c, uid, "coward")):
		return 0
	return maxi(0, Development.stage_index() - 1)


static func _aura_filter(c: Dictionary, uid: String, ids: Array[String]) -> Array[String]:
	if _aura(c, uid) <= 0 or not ids.has(Combat.NOAH) or ids.size() < 2:
		return ids
	var out: Array[String] = ids.duplicate()
	out.erase(Combat.NOAH)
	return out


## Свободные противники бойца, кроме цели: те, кто может ударить его в спину.
static func _free_threats(c: Dictionary, uid: String, target: String) -> Array[String]:
	var out: Array[String] = []
	for o: String in Combat._all(c):
		if o != target and o != uid and Combat._opponents(c, uid, o) and _free_threat(c, o, uid):
			out.append(o)
	return out


## Бережёт спину: ищет место в пределах хода, откуда видны и обидчик x, и свободный
## противник t. Нашёл — встаёт туда и бьёт обидчика (или t, если x не достать). Нет — false.
static func _cover_both(c: Dictionary, uid: String, x: String, t: String) -> bool:
	var me: Vector2i = Combat._pos(c, uid)
	var moves: int = CombatFatigue._moves(c, uid)
	var occ: Array[Vector2i] = Combat._occupied(c, uid)
	var tc: Dictionary = _threat_cells(c, uid)
	var best: Array = []
	var best_score: int = 1 << 20
	for dy: int in range(-moves, moves + 1):
		for dx: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell != me and (occ.has(cell) or not World.is_walkable(cell)):
				continue
			var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
			if cell != me and (route.is_empty() or route.size() > moves):
				continue
			var risk: int = _route_risk(c, uid, route)
			# Уйти можно, только если удары вне очереди не добьют.
			if risk >= Combat._wounds_left(c, uid):
				continue
			for d: int in range(8):
				if not Combat._cone_has(c, cell, d, [x, t] as Array[String]):
					continue
				var can_hit: bool = Combat._in_reach(c, uid, cell, x) or Combat._in_reach(c, uid, cell, t)
				var score: int = risk * Combat.RISK + (0 if can_hit else 1000) + route.size() * 10 \
						+ (0 if d == Rules.dir_towards(cell, Combat._pos(c, x)) else 1)
				if score < best_score:
					best_score = score
					best = [[cell, d]]
				elif score == best_score:
					best.append([cell, d])
	if best.is_empty():
		return false
	var pick: Array = best[Rng.combat_roll(str(c["start_fp"]), uid, 2, best.size())]
	var u: Dictionary = c["units"][uid]
	Combat._walk(c, uid, _route(c, uid, pick[0]), moves)
	if not Combat._active(c, uid):
		return true
	Combat._turn(c, uid, int(pick[1]))
	if not Combat._active(c, uid):
		return true
	Combat.combat_log.emit("%s пятится, чтобы видеть обоих: %s и %s" % [u["name"], Combat._name(c, x), Combat._name(c, t)])
	if Combat._in_reach(c, uid, Combat._pos(c, uid), x):
		CombatStrikes._strike(c, uid, x)
	elif Combat._in_reach(c, uid, Combat._pos(c, uid), t):
		CombatStrikes._strike(c, uid, t)
	return true


## Кто стоит на пути к цели: первая занятая противником клетка на пути без учёта бойцов.
static func _blocker(c: Dictionary, uid: String, target: String) -> String:
	var free_path: Array[Vector2i] = Combat._path(c, uid, Combat._pos(c, target), false)
	for cell: Vector2i in free_path:
		for o: String in Combat._all(c):
			if o != uid and o != target and Combat._pos(c, o) == cell:
				return o if Combat._opponents(c, uid, o) else ""
	return ""


## Ближе к цели: все кратчайшие подходы, между равными — поток боя.
static func _approach(c: Dictionary, uid: String, target: String) -> void:
	var ties: Array = []
	var to: Vector2i = Combat._pos(c, target)
	for d: Vector2i in WorldState.DIRS:
		var goal: Vector2i = to + d
		if not World.is_walkable(goal):
			continue
		var p: Array[Vector2i] = Combat._path(c, uid, goal)
		if p.is_empty():
			continue
		if ties.is_empty() or p.size() < (ties[0] as Array).size():
			ties = [p]
		elif p.size() == (ties[0] as Array).size():
			ties.append(p)
	if ties.is_empty():
		return
	var best: Array = ties[Rng.combat_roll(str(c["start_fp"]), uid, 0, ties.size())]
	var path: Array[Vector2i] = []
	for cell: Variant in best:
		path.append(cell)
	Combat._walk(c, uid, path, CombatFatigue._moves(c, uid))


static func _steal(c: Dictionary, uid: String, cell: Vector2i) -> void:
	Combat._walk(c, uid, Combat._path(c, uid, cell), CombatFatigue._moves(c, uid))


## Бежит: подальше от известных противников; ушёл из места боя — выбыл.
static func _flee(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = Combat._known(c, uid)
	var reach: Dictionary = Combat._reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = Combat._pos(c, uid)
	var best_d: int = -1
	for cv: Variant in cells:
		var cell: Vector2i = cv
		var d: int = 1 << 20
		for o: String in known:
			d = mini(d, Rules.dist(cell, Combat._pos(c, o)))
		if known.is_empty():
			d = 0
		if d > best_d:
			best_d = d
			best = cell
	Combat._walk(c, uid, Combat._path(c, uid, best), CombatFatigue._moves(c, uid))
	var zone: String = str(c["zone"])
	if zone != "" and not Rules.in_zone(Combat._pos(c, uid), zone):
		u["out"] = "fled"
		Combat.combat_log.emit("%s сбежал%s" % [u["name"], " с ножом" if int(u["loot"]) > 0 else ""])


# --- усталость ----------------------------------------------------------------
