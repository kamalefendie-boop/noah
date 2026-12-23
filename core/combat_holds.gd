class_name CombatHolds
## Бой: хватка («щит из мяса»), похищение, ношение.
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## Хватка (щит из мяса): полоса той же мини-игры, что у броска; центр — GRAB_CENTER_SHARE полосы.
static var GRAB_ZONE: float  # data/combat.json (аудит В5)

static var GRAB_PANIC: float  # data/combat.json (аудит В5)

static var GRAB_SURE: float  # data/combat.json (аудит В5)

## Гоблин с женщиной на руках тащит её медленнее (клеток за ход).
static var CARRY_MOVES: int  # data/combat.json (аудит В5)

## Кто держит Ноя (пусто — никто). Держащий выбыл, упал или бежит — хватка разжата.
static func holder_in(c: Dictionary) -> String:
	var h: Dictionary = c["held"]
	if h.is_empty():
		return ""
	var by: String = str(h["by"])
	if not Combat.active(c, by) or Combat.down(c, by) or not Combat.active(c, Combat.NOAH):
		c["held"] = {}
		return ""
	return by


static func holder() -> String:
	return "" if not Combat.is_active() else holder_in(WorldState.combat)


static func grip() -> String:
	return "" if holder() == "" else str(WorldState.combat["held"]["grip"])


## Хватает Ноя: черта meat_shield, человек, ранен, Ной рядом, а в бойца целятся (концепт,
## «Щит из мяса»). Гоблины не хватают.
static func wants_grab(c: Dictionary, uid: String) -> bool:
	var u: Dictionary = c["units"][uid]
	if not bool(c["noah"]) or not Combat.has_trait(c, uid, "meat_shield") or str(u["kind"]) != "human":
		return false
	if not Combat.active(c, Combat.NOAH) or not holder_in(c).is_empty():
		return false
	if Rules.dist(Combat.pos(c, uid), CombatGrid.noah(c)) != 1:
		return false
	return _about_to_die(c, uid)


## Думает, что сейчас умрёт: удары тех, кто в него метит и дотянется в этот ход, его добьют.
## Считает только тех, кого видел; Ной не в счёт — им от Ноя не прикроешься.
static func _about_to_die(c: Dictionary, uid: String) -> bool:
	var known: Array[String] = Combat.known(c, uid)
	var total: int = 0
	for o: String in Combat.unit_ids(c):
		if o == uid or not Combat.active(c, o) or not Combat.opponents(c, o, uid) or not known.has(o):
			continue
		var p: Dictionary = c["units"][o]["plan"]
		# Гоблин, который идёт утащить женщину, её не убьёт: это не «сейчас умру».
		if p.is_empty() or str(p["target"]) != uid or str(p["way"]) == "abduct" or not Combat.reachable_now(c, o, uid):
			continue
		total += CombatStrikes.would_wound(c, o, uid)
	return total > 0 and total >= Combat.wounds_left(c, uid)


## Полоса хватки: шире, если хватающий в панике (сторона дрогнула или трус), уже, если уверен;
## стресс Ноя её сужает.
static func _grab_zone(c: Dictionary, uid: String) -> float:
	var z: float = GRAB_ZONE
	if CombatAI.morale(c, uid) >= 1 or Combat.has_trait(c, uid, "coward"):
		z += GRAB_PANIC
	else:
		z -= GRAB_SURE
	z -= Combat.ZONE_TREMOR * Growth.stage_index()
	if Growth.has_scar("jumpy"):
		z += Combat.GRAB_JUMPY
	return clampf(z, 0.1, 0.9)


## Ширина полосы хватки — только для показа: считается из головы (стадия, шрам) и боя в момент хватки,
## в мире и в отпечатке не лежит (аудит 14.12, В3).
static func grab_zone() -> float:
	return 0.0 if not Combat.is_grab() else _grab_zone(WorldState.combat, str(WorldState.combat["grab"]["by"]))


## Хватает, не оборачиваясь: тянет Ноя к себе, лицом к тому, кто в него целится.
static func start_grab(c: Dictionary, uid: String) -> void:
	Combat.hit_noah[uid] = true
	CombatMemory.note_turn(c)
	Combat.show({"k": "grab", "who": uid, "target": Combat.NOAH})
	c["grab"] = {"by": uid}
	CombatFatigue.work(c, uid)
	c["phase"] = "grab"
	Combat.tell("%s хватает Ноя" % c["units"][uid]["name"], uid, "хватает")


## Ответ Ноя на хватку — ввод игрока из той же полосы: center — не схватили, band — схватили
## слабо, miss — крепко. «Вырваться из захвата» (Нож вблизи 3) поднимает результат на уровень.
static func resolve_grab(result: String, s: int) -> void:
	var c: Dictionary = WorldState.combat
	var by: String = str(c["grab"]["by"])
	var level: int = 0 if result == "center" else (1 if result == "band" else 2)
	if Head.skill_rank("knife_close") >= 3:
		level = maxi(0, level - 1)
	c["grab"] = {}
	c["phase"] = "others"
	if level == 0:
		Combat.tell("Ной вывернулся")
	else:
		c["held"] = {"by": by, "grip": "weak" if level == 1 else "firm"}
		Combat.tell("%s держит Ноя %s" % [Combat.unit_name(c, by), "слабо" if level == 1 else "крепко"])
	Combat.run_queue(c, s)  # очередь — дальше с того, кто шёл за хватавшим


## Вырваться: из слабого захвата — действие, из крепкого — весь ход.
static func can_free() -> bool:
	var c: Dictionary = WorldState.combat
	return Combat.is_noah_turn() and not bool(c["acted"]) and holder_in(c) != ""


static func noah_free() -> void:
	if not can_free():
		return
	var c: Dictionary = WorldState.combat
	Combat.spend_action(c)
	if str(c["held"]["grip"]) == "firm":
		c["moves"] = 0
	Combat.tell("Ной вырвался", Combat.NOAH, "вырвался")
	c["held"] = {}


# --- гоблины утаскивают женщин ---------------------------------------------


static func is_woman(c: Dictionary, id: String) -> bool:
	return id != Combat.NOAH and bool(c["units"][id]["woman"])


## Подойти к женщине и схватить (вплотную). Схваченная выбывает из боя на время: её тащат.
static func abduct(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	if not Combat.active(c, target):
		return
	if Rules.dist(Combat.pos(c, uid), Combat.pos(c, target)) > 1:
		var spot: Vector2i = _next_to(c, uid, target)
		if spot != Vector2i(-1, -1):
			Combat.walk(c, uid, CombatAI._route(c, uid, spot), CombatFatigue.moves(c, uid))
		else:
			CombatAI.approach(c, uid, target)
	if Combat.active(c, uid) and not Combat.down(c, uid) and Combat.active(c, target) and Rules.dist(Combat.pos(c, uid), Combat.pos(c, target)) <= 1:
		var w: Dictionary = c["units"][target]
		w["out"] = "carried"
		u["carry"] = target
		Combat.show({"k": "hit", "who": uid, "target": target})
		Combat.tell("%s хватает %s и тащит прочь" % [u["name"], w["name"]])
		_carry_along(c, uid)


## Клетка рядом с целью, куда дойти за ход, не подставившись насмерть.
static func _next_to(c: Dictionary, uid: String, target: String) -> Vector2i:
	var moves: int = CombatFatigue.moves(c, uid)
	var occ: Array[Vector2i] = Combat.occupied(c, uid)
	var tc: Dictionary = CombatAI.threat_cells(c, uid)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: int = 1 << 20
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = Combat.pos(c, target) + d
		if occ.has(cell) or not CombatGrid.walkable(cell, c):
			continue
		var route: Array[Vector2i] = CombatAI._route(c, uid, cell, tc, occ)
		if cell != Combat.pos(c, uid) and (route.is_empty() or route.size() > moves):
			continue
		var risk: int = CombatAI.route_risk(c, uid, route)
		if risk > 0 and risk >= Combat.wounds_left(c, uid):
			continue
		var score: int = risk * Combat.RISK + route.size()
		if score < best_score:
			best_score = score
			best = cell
	return best


## Тащит прочь от тех, кого видел, медленнее обычного; вышел из места боя — утащил.
static func drag(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = Combat.known(c, uid)
	var reach: Dictionary = Combat.reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = Combat.pos(c, uid)
	var best_d: int = -1
	for cv: Variant in cells:
		var cell: Vector2i = cv
		if int(reach[cell]) > CombatGrid.steps(CARRY_MOVES, c):
			continue
		var d: int = 1 << 20
		for o: String in known:
			d = mini(d, Rules.dist(cell, Combat.pos(c, o)))
		if known.is_empty():
			d = 0
		var outside: bool = str(c["zone"]) != "" and not Rules.in_zone(CombatGrid.world(cell, c), str(c["zone"]))
		d += 100 if outside else 0
		if d > best_d:
			best_d = d
			best = cell
	Combat.walk(c, uid, Combat.unit_path(c, uid, best), CombatGrid.steps(CARRY_MOVES, c))
	if not Combat.active(c, uid) or str(u["carry"]) == "":
		return
	_carry_along(c, uid)
	var zone: String = str(c["zone"])
	if zone != "" and not Rules.in_zone(CombatGrid.world(Combat.pos(c, uid), c), zone):
		var w: Dictionary = c["units"][u["carry"]]
		w["out"] = "abducted"
		Combat.tell("%s утащил %s" % [u["name"], w["name"]])
		Combat.sync(c, str(u["carry"]))
		u["carry"] = ""
		u["out"] = "fled"


## Схваченная — там же, где тот, кто её тащит.
static func _carry_along(c: Dictionary, uid: String) -> void:
	var w: Dictionary = c["units"][c["units"][uid]["carry"]]
	w["x"] = int(c["units"][uid]["x"])
	w["y"] = int(c["units"][uid]["y"])
	Combat.sync(c, str(c["units"][uid]["carry"]))


## Того, кто тащит, убили или свалили — схваченная вырывается рядом.
static func release(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	if str(u["carry"]) == "":
		return
	var wid: String = str(u["carry"])
	var w: Dictionary = c["units"][wid]
	u["carry"] = ""
	w["out"] = ""
	var at: Vector2i = Combat.pos(c, uid)
	var occ: Array[Vector2i] = Combat.occupied(c, wid)
	var spot: Vector2i = at
	for d: Vector2i in WorldState.DIRS:
		if CombatGrid.walkable(at + d, c) and not occ.has(at + d):
			spot = at + d
			break
	if occ.has(spot):
		spot = CombatGrid.free_near(at, occ, c)
	w["x"] = spot.x
	w["y"] = spot.y
	Combat.tell("%s вырвалась" % w["name"])
	Combat.sync(c, wid)


## Держащий Ноя стоит и бьёт того из противников, кто рядом (не Ноя).
static func hold_act(c: Dictionary, uid: String) -> void:
	CombatFatigue.work(c, uid)  # держать Ноя — тоже работа
	var near: Array[String] = []
	for o: String in Combat.known(c, uid):
		if o != Combat.NOAH and Combat.active(c, o) and Combat.in_reach(c, uid, Combat.pos(c, uid), o):
			near.append(o)
	var t: String = CombatAI.nearest(c, uid, near)
	if t != "":
		CombatStrikes.face_and_strike(c, uid, t)
