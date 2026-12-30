class_name CombatPush
## Бой: толчок (решение автора 25.12.2026, #638, #642). Действие Ноя, сил не тратит; что выйдет, решает
## клетка за спиной врага. Прогноз и сам толчок считают одной функцией — outcome().
## Толчок в преграду раз за ход действие оставляет: толкнул в стену — сразу бей (27.12.2026, #706).
## Кто крупный и обо что жжётся — data/combat.json → push.

const MOVED: String = "moved"
const WALL: String = "wall"
const UNIT: String = "unit"
const FIRE: String = "fire"
## Крупный и готов: спереди не сдвинуть.
const STUCK: String = "stuck"
const REASON: String = "pushed"

static var BIG_TRAITS: Array[String] = []
static var BIG_ARMOR: Array[String] = []
static var FIRES: Array[String] = []


## Враг рядом и на виду, действие есть. Оружие не нужно. Крупного, который готов, толкать незачем.
static func can_push(uid: String) -> bool:
	return refusal(uid) == ""


## Почему толкнуть нельзя. Пусто — можно.
static func refusal(uid: String) -> String:
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not (c["units"] as Dictionary).has(uid) or not Combat.active(c, uid):
		return "Сейчас нельзя"
	if not CombatStrikes.enemy_of_noah(uid):
		return "Союзник"
	if CombatHolds.holder_in(c) != "":
		return "Ноя держат"
	if not Combat.action_ready(c):
		return "Действие потрачено"
	if Rules.dist(CombatGrid.noah(c), Combat.pos(c, uid)) != 1:
		return "Подойди вплотную"
	return "Крупный: спереди не сдвинуть" if str(outcome(c, uid)["kind"]) == STUCK else ""


static func big(c: Dictionary, uid: String) -> bool:
	if BIG_ARMOR.has(str(c["units"][uid]["armor"])):
		return true
	return BIG_TRAITS.any(func(t: String) -> bool: return Combat.has_trait(c, uid, t))


## Чем кончится толчок с клетки from (по умолчанию — где Ной стоит):
## kind — что за спиной; to — где враг окажется; other — в кого влетел; open — откроется; burns — обожжётся;
## lost — налетел на преграду и свой следующий ход не бьёт, тот, в кого он влетел, — тоже (#679);
## free — действие Ноя останется.
static func outcome(c: Dictionary, uid: String, from: Vector2i = CombatOpen.NONE) -> Dictionary:
	var me: Vector2i = CombatGrid.noah(c) if from == CombatOpen.NONE else from
	var at: Vector2i = Combat.pos(c, uid)
	var way: Vector2i = (at - me).sign()
	var behind: Vector2i = at + way
	var out: Dictionary = {"kind": MOVED, "to": behind, "behind": behind, "other": "", "open": false, "burns": false, "lost": false, "free": false}
	if big(c, uid) and CombatOpen.why(c, uid, Combat.NOAH, me) == "":
		out["kind"] = STUCK
		out["to"] = at
		return out
	# Наискосок: угол между стенами или занятый бойцом останавливает так же, как клетка за спиной.
	var path: Array[Vector2i] = [behind]
	if way.x != 0 and way.y != 0:
		path = [Vector2i(at.x, behind.y), Vector2i(behind.x, at.y), behind]
	# Для Ноя угли проходимы. Житель на той же клетке всё равно занимает место.
	var taken: Array[Vector2i] = Combat.occupied(c, Combat.NOAH)
	for cell: Vector2i in path:
		out["other"] = _fighter_at(c, cell, uid)
		if out["other"] != "":
			out["kind"] = UNIT
			break
		if taken.has(cell) or (cell != behind and not CombatGrid.walkable(cell, c)):
			out["kind"] = WALL
			break
	# О неподвижную жаровню можно обжечься, оставшись на месте.
	if out["kind"] == MOVED and fire_at(c, behind):
		out["kind"] = FIRE
		out["burns"] = true
	elif out["kind"] == MOVED and not CombatGrid.walkable(behind, c):
		out["kind"] = WALL
	if out["kind"] != MOVED and not (out["kind"] == FIRE and CombatGrid.walkable(behind, c)):
		out["to"] = at
	out["lost"] = out["kind"] != MOVED
	out["open"] = out["lost"] or Combat.oil_at(c, behind) or Combat.slick(c,at)
	out["free"] = out["lost"] and not bool(c["acted"]) and int(c.get("shoved", -1)) != int(c["turn"])
	return out


static func _fighter_at(c: Dictionary, cell: Vector2i, except: String) -> String:
	for id: String in Combat.all(c):
		if id != except and Combat.active(c, id) and Combat.pos(c, id) == cell:
			return id
	return ""


## Огонь в клетке: рассыпанные угли, жаровня, в которой ещё горит, или костёр.
static func fire_at(c: Dictionary, cell: Vector2i) -> bool:
	if Combat.embers_at(c, cell):
		return true
	var spot: Vector2i = CombatGrid.world(cell, c)
	for oid: Variant in Combat.field_actions_data:
		if Actions.object_cells.get(oid) == spot:
			for a: Dictionary in Combat.field_actions_data[oid]:
				if a["area"] == "embers" and ((a["from"] as Array).is_empty() or (a["from"] as Array).has(str(WorldState.objects.get(oid, "")))):
					return true
	for light: Dictionary in Senses.lights:
		if FIRES.has(str(light["id"])) and Rules.dist(light["cell"], spot) <= 1 and Rules.check(light["if"]) \
				and (light["cell"] == spot or not CombatGrid.walkable(cell, c)):
			return true
	return false


static func noah_push(uid: String) -> void:
	var why: String = refusal(uid)
	if why != "":
		Trace.write("blocked", ["cpush", why])
		return
	var c: Dictionary = WorldState.combat
	if not CombatNoah.face(c, Rules.dir_towards(CombatGrid.noah(c), Combat.pos(c, uid))):
		return
	if not Combat.active(c, uid):
		Combat.spend_action(c)
		return
	var out: Dictionary = outcome(c, uid)
	if bool(out["free"]):
		c["shoved"] = int(c["turn"])
	else:
		Combat.spend_action(c)
	var u: Dictionary = c["units"][uid]
	WorldState.hidden = false
	c["ambush"] = false
	u["hidden"] = false
	(u["seen"] as Dictionary)[Combat.NOAH] = [CombatGrid.noah(c).x, CombatGrid.noah(c).y]
	CombatMemory.note_turn(c)  # Ной нападает — ход не пустой
	if bool(out["open"]):
		CombatLessons.note(c, uid, "push")
	CombatHolds.release(c, uid)
	Combat._show_begin(c)
	Combat.show({"k": "hit", "who": Combat.NOAH, "target": uid, "fx": "push", "kind": out["kind"]})
	var to: Vector2i = out["to"]
	var from := Combat.pos(c,uid)
	if to != Combat.pos(c, uid):
		u["x"] = to.x
		u["y"] = to.y
		Combat.check_bush_watch(c, uid)
		Combat.show({"k": "step", "who": uid, "cell": to, "dir": int(u["dir"]), "at_hit": true})
	if bool(out["lost"]):
		for id: String in [uid, str(out["other"])]:
			if id != "":
				c["units"][id]["lost"] = maxi(1, int(c["units"][id]["lost"]))
	match str(out["kind"]):
		UNIT:
			var other: String = out["other"]
			CombatOpen.expose(c, uid, REASON)
			CombatOpen.expose(c, other, REASON)
			Combat.tell("%s налетает: %s" % [u["name"], Combat.unit_name(c, other)], uid, "открыт")
			Combat.tell("%s сбит с толку" % Combat.unit_name(c, other), other, "открыт")
		WALL:
			CombatOpen.expose(c, uid, REASON)
			Combat.tell("%s ударился спиной" % u["name"], uid, "открыт")
		FIRE:
			CombatOpen.expose(c, uid, REASON)
			CombatStrikes.burn(c, uid)
			# Для именного бойца Growth.on_kill уже проверил, видел ли Ной его гибель.
			if u.out == "dead" and u.npc == "" and is_same(c, WorldState.combat) \
					and not Body.asleep() and Combat.noah_sees(uid):
				Head.life_pages.episode("", "killed")
		_:
			Combat.tell("%s отступил" % u["name"], uid, "отступил")
	if to == out["behind"] and Combat.active(c, uid):
		if Combat.slick(c,from) or Combat.slick(c,to):
			Combat.lose_footing(c,uid,Rules.dir_towards(from,to))
		elif Combat.oil_at(c,to):
			Combat.slip(c, uid)
	Combat.sync(c, uid)
	Combat.showing = false


static func load_numbers(d: Dictionary, errors: Array[String]) -> void:
	var src: Variant = d.get("push")
	if not src is Dictionary:
		errors.append("combat.json — push: словарь big_traits, big_armor, fires")
		src = {}
	BIG_TRAITS.assign((src as Dictionary).get("big_traits", []))
	BIG_ARMOR.assign((src as Dictionary).get("big_armor", []))
	FIRES.assign((src as Dictionary).get("fires", []))
	for a: String in BIG_ARMOR:
		if not CombatOpen.ARMORS.has(a):
			errors.append("combat.json — push.big_armor: %s" % a)
