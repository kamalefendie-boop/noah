class_name CombatDodge
## Бой: уворот (решение автора 25.12.2026, #638, #641). Удар ближнего боя, который Ной видит, ждёт
## ответа: уйти на соседнюю клетку за силы или принять. Знакомый удар дешевле, и промахнувшийся открыт.
## Знакомый — такой удар Ноя уже ранил или он видел его в прошлой жизни, в любом бою (#676). Удар вслед
## промахом не открывает: иначе отход от врага — лучшая атака.
## Вопрос лежит в WorldState.combat["blow"], пока ход стоит (phase "blow"); ответ — cdodge:x,y или cdodge:no.
## В нём: by — кто бьёт, back — чей ход стоит, parting — удар вслед, target — в кого он метит, если не в Ноя: по Ною
## придётся край замаха (#679).

const PHASE: String = "blow"
## Запись памяти боя (Head.combat_memory) вместо кода боя: удары помнятся для всех боёв сразу. Внутри SEEN:
## вид удара -> жизнь, в которой Ной увидел его впервые; 0 — ранил, знаком сразу.
const BLOWS: String = "~blows"
const SEEN: String = "seen"


# --- можно ли ------------------------------------------------------------------

## Спрашивать ли об ударе uid по Ною.
## Нет сил или некуда, в спину, держат, не видит, стрела — удар приходит сразу.
static func asks(c: Dictionary, uid: String, target: String = Combat.NOAH) -> bool:
	if not CombatMemory.records(c) or not Combat.active(c, Combat.NOAH) or Combat.down(c, Combat.NOAH):
		return false
	if str(c["units"][uid]["ai"]) == "ranged" or CombatHolds.holder_in(c) != "" or not Combat.noah_sees(uid):
		return false
	if CombatStrikes.side_of(CombatGrid.noah(c), WorldState.noah_heading, Combat.pos(c, uid)) == "back":
		return false
	return CombatForce.left(c) >= cost(c, uid) and not cells(c, uid, target).is_empty()


## В дыму замаха не разглядеть: любой удар — как незнакомый (#644).
static func known(c: Dictionary, uid: String) -> bool:
	return not CombatSmoke.inside(c, Combat.NOAH) and knows(CombatBlows.kind(c, uid))


## Помнит ли Ной такой удар (CombatBlows.kind).
static func knows(kind: String) -> bool:
	return int(_seen().get(kind, Head.total_lives)) < Head.total_lives


## Откроется ли бьющий, если Ной уйдёт от этого удара. Попал в соседа — не промах.
static func opens(c: Dictionary, uid: String) -> bool:
	return known(c, uid) and not bool(c["blow"].get("parting", false)) and target_of(c) == Combat.NOAH


## Уйдёт от этого удара последними силами: останется открыт, пока не отдышится (#732).
static func drains(c: Dictionary, uid: String) -> bool:
	return CombatForce.left(c) <= cost(c, uid)


## Принять этот удар — смерть.
static func kills(c: Dictionary, uid: String) -> bool:
	return target_of(c) == Combat.NOAH and not CombatStrikes.guarded(c, uid) \
			and CombatStrikes.would_wound(c, uid, Combat.NOAH) >= Combat.wounds_left(c, Combat.NOAH)


## В кого метит удар, о котором спрашивают.
static func target_of(c: Dictionary) -> String:
	return str((c.get("blow", {}) as Dictionary).get("target", Combat.NOAH))


static func _seen() -> Dictionary:
	return (Head.combat_memory.get(BLOWS, {}) as Dictionary).get(SEEN, {})


static func cost(c: Dictionary, uid: String) -> int:
	return CombatForce.N["dodge_known" if known(c, uid) else "dodge_new"]


## Куда уйти: свободная клетка рядом, в месте боя (в погоне, за его краем, — любая), не под этим же замахом, без
## масла и углей.
static func cells(c: Dictionary, uid: String, target: String = target_of(c)) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var under: Array[Vector2i] = swing(c, uid, target)
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = CombatGrid.noah(c) + d
		if not leaves(c, CombatGrid.noah(c), cell) and Combat.can_step(c, Combat.NOAH, cell) and not under.has(cell) \
				and not Combat.oil_at(c, cell) and not Combat.embers_at(c, cell):
			out.append(cell)
	return out


## Шаг с from на to уводит с места боя.
static func leaves(c: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	var zone: String = str(c["zone"])
	return zone != "" and Rules.in_zone(CombatGrid.world(from, c), zone) and not Rules.in_zone(CombatGrid.world(to, c), zone)


## Клетки под замахом, от которого уходят.
static func swing(c: Dictionary, uid: String, target: String = target_of(c)) -> Array[Vector2i]:
	return CombatBlows.swing(c, uid, Combat.pos(c, target))


# --- вопрос и ответ ----------------------------------------------------------------

static func is_asking() -> bool:
	return Combat.is_active() and str(WorldState.combat["phase"]) == PHASE


## Кто бьёт (пусто — никто не ждёт ответа).
static func striker() -> String:
	return str(WorldState.combat["blow"]["by"]) if is_asking() else ""


static func ask(c: Dictionary, uid: String, target: String = Combat.NOAH) -> void:
	c["blow"] = {"by": uid, "back": str(c["phase"])}
	if target != Combat.NOAH:
		c["blow"]["target"] = target
	c["phase"] = PHASE


## Удар, о котором спрашивают, — вслед или за поворот.
static func part(c: Dictionary) -> void:
	if c.has("blow"):
		c["blow"]["parting"] = true


static func resolve(arg: String, s: int) -> void:
	var c: Dictionary = WorldState.combat
	var by: String = str(c["blow"]["by"])
	var p: PackedStringArray = arg.split(",")
	var cell: Vector2i = Vector2i(p[0].to_int(), p[1].to_int()) if p.size() == 2 else Vector2i(-1, -1)
	if arg != "no" and not cells(c, by).has(cell):
		Trace.write("blocked", ["cdodge", "cell"])
		return
	var back: String = str(c["blow"]["back"])
	var ground_price := int(c["blow"].get("ground_price", 0))
	var opened: bool = opens(c, by)
	var target: String = target_of(c)
	c.erase("blow")
	c["phase"] = back
	Combat._show_begin(c)
	if target != Combat.NOAH:  # замах по соседу идёт своим чередом, Ной успел или нет
		CombatStrikes.land(c, by, target)
		if arg != "no":
			_evade(c, by, cell, false, true)
		CombatBlows.sweep(c, by, target)
	elif arg == "no":
		CombatStrikes.land(c, by, target)
		CombatBlows.sweep(c, by, target)
	else:
		_evade(c, by, cell, opened)
	if ground_price != 0 and arg == "no" and Combat.active(c, Combat.NOAH):
		CombatNoah.finish_step(c, ground_price)
	Combat.sync(c, by)
	if back == "noah":
		Combat.showing = false  # удар вслед: ход Ноя продолжается
	else:
		Combat.run_queue(c, s, false)  # показ уже начат этим ударом


## aside — замах был по соседу: кто под ним остался, получит его и так.
static func _evade(c: Dictionary, by: String, cell: Vector2i, opened: bool, aside: bool = false) -> void:
	var under: Array[Vector2i] = swing(c, by)
	if aside:
		under.clear()
	CombatForce.pay(c, cost(c, by))
	var from: Vector2i = CombatGrid.noah(c)
	var miss: Dictionary = {"k": "hit", "who": by, "target": Combat.NOAH, "fx": "miss", "from": from}
	if aside:
		miss["at_hit"] = true  # тем же замахом, что по соседу
	Combat.show(miss)
	CombatGrid.move_noah(c, cell)
	CombatSmoke.watch(c)
	var foes: Array[String] = CombatNoah.around(c)
	WorldState.noah_heading = CombatNoah.after_dodge(c, cell, Combat.pos(c, by), CombatNoah.before_noah(c, foes), foes)
	WorldState.noah_dir = WorldState.noah_heading
	WorldState.hidden = false
	c["ambush"] = false
	c["noah_earned"] = true  # очко за бой целиком, даже если потом сбежит (#694)
	Combat.tell("Ной уходит от удара", Combat.NOAH, "увернулся")
	CombatMemory.observe_bushes(c)
	learn(c, by)
	if not aside:
		CombatFatigue.work(c, by)
	for id: String in Combat.unit_ids(c):
		if id != by and Combat.active(c, id) and under.has(Combat.pos(c, id)):
			CombatBlows.graze(c, by, id)
	CombatLessons.note(c, by, "dodge")
	if opened:
		CombatOpen.expose(c, by, "missed")
		Combat.tell("%s промахнулся и открыт" % c["units"][by]["name"], by, "открыт")


## Ной увидел такой удар — в следующей жизни он знаком; удар ранил Ноя (hurt) — знаком сразу. В начальном
## бою, где Ноя прикрывают, уворота нет — и удары не запоминаются.
static func learn(c: Dictionary, uid: String, hurt: bool = false) -> void:
	if not CombatMemory.records(c) or str(c.get("noah_guard", "")) != "" or str(c["units"][uid]["ai"]) == "ranged" \
			or CombatSmoke.inside(c, Combat.NOAH):
		return
	var kind: String = CombatBlows.kind(c, uid)
	var life: int = 0 if hurt else Head.total_lives
	if int(_seen().get(kind, life + 1)) <= life:
		return
	if not Head.combat_memory.has(BLOWS):
		Head.combat_memory[BLOWS] = {SEEN: {}}
	Head.combat_memory[BLOWS][SEEN][kind] = life
	Head.dirty = true
