class_name CombatDodge
## Бой: уворот (решение автора 25.12.2026, #638, #641). Удар ближнего боя, который Ной видит, ждёт
## ответа: уйти на соседнюю клетку за силы или принять. Знакомый удар дешевле, и промахнувшийся открыт.
## Знакомый — удар таким оружием Ной уже видел в этом бою, в этой жизни или в прошлой.
## Вопрос лежит в WorldState.combat["blow"], пока ход стоит (phase "blow"); ответ — cdodge:x,y или cdodge:no.

const PHASE: String = "blow"
## Запись памяти боя (Head.combat_memory): вместо кода бойца — удары по виду оружия.
const BLOWS: String = "~blows"


# --- можно ли ------------------------------------------------------------------

## Спрашивать ли об ударе uid по Ною. В начальном бою, где Ноя прикрывают (noah_guard), пока нет: научит #651.
## Нет сил или некуда, в спину, держат, не видит, стрела — удар приходит сразу.
static func asks(c: Dictionary, uid: String) -> bool:
	if not CombatMemory.records(c) or str(c.get("noah_guard", "")) != "" or not Combat.active(c, Combat.NOAH) or Combat.down(c, Combat.NOAH):
		return false
	if str(c["units"][uid]["ai"]) == "ranged" or CombatHolds.holder_in(c) != "" or not Combat.noah_sees(uid):
		return false
	if CombatStrikes.side_of(CombatGrid.noah(c), WorldState.noah_heading, Combat.pos(c, uid)) == "back":
		return false
	return CombatForce.left(c) >= cost(c, uid) and not cells(c, uid).is_empty()


## В дыму замаха не разглядеть: любой удар — как незнакомый (#644).
static func known(c: Dictionary, uid: String) -> bool:
	return not CombatSmoke.inside(c, Combat.NOAH) and CombatMemory.seen_count(str(c["id"]), BLOWS, CombatMemory.weapon_kind(c, uid)) > 0


static func cost(c: Dictionary, uid: String) -> int:
	return CombatForce.N["dodge_known" if known(c, uid) else "dodge_new"]


## Куда уйти: свободная клетка рядом, в месте боя, не под этим же замахом, без масла и углей.
static func cells(c: Dictionary, uid: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var under: Array[Vector2i] = swing(c, uid)
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = CombatGrid.noah(c) + d
		var outside: bool = str(c["zone"]) != "" and not Rules.in_zone(CombatGrid.world(cell, c), str(c["zone"]))
		if not outside and Combat.can_step(c, Combat.NOAH, cell) and not under.has(cell) \
				and not Combat.oil_at(c, cell) and not Combat.embers_at(c, cell):
			out.append(cell)
	return out


## Клетки, по которым пройдёт замах, если Ноя на месте не окажется: лёгкое оружие и копьё — только его
## клетка, тяжёлое вблизи — ещё две соседние по дуге.
static func swing(c: Dictionary, uid: String) -> Array[Vector2i]:
	var at: Vector2i = CombatGrid.noah(c)
	var out: Array[Vector2i] = [at]
	var from: Vector2i = Combat.pos(c, uid)
	if str(c["units"][uid]["weapon"]) == "heavy" and Rules.dist(from, at) == 1:
		var dir: int = Rules.dir_towards(from, at)
		for side: int in [-1, 1]:
			out.append(from + WorldState.DIRS[posmod(dir + side, 8)])
	return out


# --- вопрос и ответ ----------------------------------------------------------------

static func is_asking() -> bool:
	return Combat.is_active() and str(WorldState.combat["phase"]) == PHASE


## Кто бьёт (пусто — никто не ждёт ответа).
static func striker() -> String:
	return str(WorldState.combat["blow"]["by"]) if is_asking() else ""


static func ask(c: Dictionary, uid: String) -> void:
	c["blow"] = {"by": uid, "back": str(c["phase"])}
	c["phase"] = PHASE


static func resolve(arg: String, s: int) -> void:
	var c: Dictionary = WorldState.combat
	var by: String = str(c["blow"]["by"])
	var p: PackedStringArray = arg.split(",")
	var cell: Vector2i = Vector2i(p[0].to_int(), p[1].to_int()) if p.size() == 2 else Vector2i(-1, -1)
	if arg != "no" and not cells(c, by).has(cell):
		Trace.write("blocked", ["cdodge", "cell"])
		return
	var back: String = str(c["blow"]["back"])
	c.erase("blow")
	c["phase"] = back
	Combat._show_begin(c)
	if arg == "no":
		CombatStrikes.land(c, by, Combat.NOAH)
	else:
		_evade(c, by, cell)
	Combat.sync(c, by)
	if back == "noah":
		Combat.showing = false  # удар вслед: ход Ноя продолжается
	else:
		Combat.run_queue(c, s, false)  # показ уже начат этим ударом


static func _evade(c: Dictionary, by: String, cell: Vector2i) -> void:
	var opened: bool = known(c, by)
	var under: Array[Vector2i] = swing(c, by)
	CombatForce.pay(c, cost(c, by))
	var from: Vector2i = CombatGrid.noah(c)
	Combat.show({"k": "hit", "who": by, "target": Combat.NOAH, "fx": "miss", "from": from})
	CombatGrid.move_noah(c, cell)
	CombatSmoke.watch(c)
	WorldState.noah_heading = Rules.dir_towards(cell, Combat.pos(c, by))
	WorldState.noah_dir = WorldState.noah_heading
	WorldState.hidden = false
	c["ambush"] = false
	Combat.tell("Ной уходит от удара", Combat.NOAH, "увернулся")
	CombatMemory.observe_bushes(c)
	learn(c, by)
	CombatFatigue.work(c, by)
	for id: String in Combat.unit_ids(c):
		if id != by and Combat.active(c, id) and under.has(Combat.pos(c, id)):
			_caught(c, by, id)
	if opened:
		CombatOpen.expose(c, by, "missed")
		Combat.tell("%s промахнулся и открыт" % c["units"][by]["name"], by, "открыт")


## Замах, от которого ушёл Ной, достался другому. Своего за это не невзлюбят: драки внутри стороны нет.
static func _caught(c: Dictionary, by: String, id: String) -> void:
	var u: Dictionary = c["units"][id]
	var before: Array = [u["hurt_by"], u["grudge"]]
	CombatStrikes.land(c, by, id, "", true)
	if not Combat.opponents(c, by, id):
		u["hurt_by"] = before[0]
		u["grudge"] = before[1]


## Ной увидел удар таким оружием — следующий будет знакомым, и в другой жизни тоже.
static func learn(c: Dictionary, uid: String) -> void:
	if not CombatMemory.records(c) or str(c["units"][uid]["ai"]) == "ranged" or CombatSmoke.inside(c, Combat.NOAH):
		return
	var fights: Dictionary = Head.combat_memory
	var cid: String = str(c["id"])
	if not fights.has(cid):
		fights[cid] = {}
	if not (fights[cid] as Dictionary).has(BLOWS):
		fights[cid][BLOWS] = {}
	var seen: Dictionary = fights[cid][BLOWS]
	var kind: String = CombatMemory.weapon_kind(c, uid)
	seen[kind] = int(seen.get(kind, 0)) + 1
	Head.dirty = true
