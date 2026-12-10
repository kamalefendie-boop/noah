extends Node
## Бой (раздел 15) — часть того же мира. Пошаговый и детерминированный.
## Ход Ноя: время стоит (World.step только применяет команды), Ной ходит до NOAH_MOVES клеток
## и делает одно действие. Конец хода: враги действуют, потом мир живёт round_steps шагов
## (распорядки, события), и снова ход Ноя.
##
## Команды боя: cmove:x,y · cthrow:<боец>,<body|arm|leg>,<auto|hit|precise|miss> · cstab:<боец> · cend

## Для интерфейса: что случилось в бою.
signal combat_log(text: String)
signal combat_ended(outcome: String)

const NOAH_MOVES: int = 4
const NOAH_WOUNDS_MAX: int = 2
const THROW_RANGE: int = 6
const ENEMY_MOVES: int = 3
## Ширина зоны мини-игры (доля полосы): широкая, узкая; поправки.
const ZONE_WIDE: float = 0.4
const ZONE_NARROW: float = 0.2
const ZONE_SKILL_STEP: float = 0.1
const ZONE_NIGHT: float = 0.1
const ZONE_FAR: float = 0.05
const ZONE_TREMOR: float = 0.05
## Точный бросок — центральная полоса такой доли от зоны.
const PRECISE_SHARE: float = 0.3

## Код боя -> {label, zone, round_steps, units, on_win, on_flee}
var combats: Dictionary = {}


func load_arc(errors: Array[String]) -> void:
	combats = {}
	var data: Dictionary = ArcData.combats()
	for id: Variant in data:
		var cd: Dictionary = data[id]
		var where: String = "combats/%s.json" % id
		var zone: String = str(cd.get("zone", ""))
		if not ArcData.zones().has(zone):
			errors.append("%s — нет зоны «%s»" % [where, zone])
		var units: Array = []
		for u: Variant in cd.get("units", []):
			var ud: Dictionary = u
			var cell: Array = ud.get("cell", [0, 0])
			if not World.is_walkable(Vector2i(int(cell[0]), int(cell[1]))):
				errors.append("%s — %s стоит на занятой клетке" % [where, ud.get("id", "")])
			if not ArcData.has_death_cause(str(ud.get("cause", ""))):
				errors.append("%s — %s: нет причины смерти «%s»" % [where, ud.get("id", ""), ud.get("cause", "")])
			if not ["none", "light", "plate"].has(str(ud.get("armor", "none"))):
				errors.append("%s — %s: armor бывает none, light, plate" % [where, ud.get("id", "")])
			units.append(ud)
		combats[str(id)] = {
			"label": str(cd.get("label", id)),
			"zone": zone,
			"round_steps": int(cd.get("round_steps", 16)),
			"units": units,
			"on_win": Rules.compile_effects(cd.get("on_win", []), where, errors),
			"on_flee": Rules.compile_effects(cd.get("on_flee", []), where, errors),
		}


func normalize(c: Variant) -> Dictionary:
	if not c is Dictionary or (c as Dictionary).is_empty():
		return {}
	var src: Dictionary = c
	var units: Dictionary = {}
	var src_units: Dictionary = src.get("units", {})
	for uid: Variant in src_units:
		var u: Dictionary = src_units[uid]
		units[str(uid)] = {
			"name": str(u.get("name", uid)), "x": int(u["x"]), "y": int(u["y"]), "dir": int(u.get("dir", 0)),
			"wounds": int(u.get("wounds", 0)), "wounds_max": int(u.get("wounds_max", 2)),
			"armor": str(u.get("armor", "none")), "ai": str(u.get("ai", "melee")),
			"reach": int(u.get("reach", 1)), "range": int(u.get("range", 0)), "cause": str(u.get("cause", "")),
			"aware": bool(u.get("aware", false)), "lost": int(u.get("lost", 0)), "down": int(u.get("down", 0)),
			"out": str(u.get("out", "")),
		}
	var knives: Array = []
	for k: Variant in src.get("knives", []):
		knives.append([int((k as Array)[0]), int((k as Array)[1])])
	var shown: Dictionary = {}
	var src_shown: Dictionary = src.get("shown", {})
	for k: Variant in src_shown:
		shown[str(k)] = str(src_shown[k])
	return {
		"id": str(src.get("id", "")), "turn": int(src.get("turn", 1)), "phase": str(src.get("phase", "noah")),
		"resume": int(src.get("resume", 0)), "moves": int(src.get("moves", NOAH_MOVES)),
		"acted": bool(src.get("acted", false)), "units": units, "knives": knives,
		"start_fp": str(src.get("start_fp", "")), "shown": shown,
	}


func normalize_memory(m: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not m is Dictionary:
		return out
	for cid: Variant in (m as Dictionary):
		var turns: Dictionary = {}
		var src: Dictionary = (m as Dictionary)[cid]
		for key: Variant in src:
			var intents: Dictionary = {}
			for uid: Variant in src[key]:
				intents[str(uid)] = str(src[key][uid])
			turns[str(key)] = intents
		out[str(cid)] = turns
	return out


func is_active() -> bool:
	return not WorldState.combat.is_empty()


func is_noah_turn() -> bool:
	return is_active() and WorldState.combat["phase"] == "noah"


func handles(verb: String) -> bool:
	return ["cmove", "cthrow", "cstab", "cend"].has(verb)


# --- начало и конец --------------------------------------------------------

func start(id: String) -> void:
	if is_active() or not combats.has(id):
		return
	var cd: Dictionary = combats[id]
	var units: Dictionary = {}
	for u: Variant in cd["units"]:
		var ud: Dictionary = u
		var cell: Array = ud["cell"]
		units[str(ud["id"])] = {"name": ud.get("name", ud["id"]), "x": cell[0], "y": cell[1], "dir": ud.get("dir", 0),
				"wounds_max": ud.get("wounds_max", 2), "armor": ud.get("armor", "none"), "ai": ud.get("ai", "melee"),
				"reach": ud.get("reach", 1), "range": ud.get("range", 0), "cause": ud["cause"]}
	WorldState.combat = normalize({"id": id, "turn": 1, "phase": "noah", "units": units})
	WorldState.path.clear()
	WorldState.follow = ""
	WorldState.hidden = false
	Actions.interrupt()
	for uid: Variant in WorldState.combat["units"]:
		var u: Dictionary = WorldState.combat["units"][uid]
		u["aware"] = _unit_sees_noah(u)
	_begin_noah_turn()
	combat_log.emit("Бой: %s" % cd["label"])


func _end(outcome: String) -> void:
	var cd: Dictionary = combats.get(str(WorldState.combat.get("id", "")), {})
	WorldState.combat = {}
	if outcome == "win" and not cd.is_empty():
		Rules.apply(cd["on_win"])
	elif outcome == "flee" and not cd.is_empty():
		Rules.apply(cd["on_flee"])
	combat_ended.emit(outcome)


# --- отпечаток и память намерений ----------------------------------------

## Только то, что относится к бою: бойцы, ножи на поле, ход, день/ночь, Ной.
func fingerprint() -> String:
	var c: Dictionary = WorldState.combat
	var data: Dictionary = {
		"turn": c["turn"], "units": c["units"], "knives": c["knives"],
		"day": Clock.is_daylight(WorldState.step),
		"noah": [WorldState.noah_x, WorldState.noah_y, WorldState.noah_dir, WorldState.noah_wounds, WorldState.items["knives"]],
	}
	return JSON.stringify(data, "", true).sha256_text()


func _memory_key() -> String:
	return "%d:%s" % [int(WorldState.combat["turn"]), str(WorldState.combat["start_fp"])]


func _begin_noah_turn() -> void:
	var c: Dictionary = WorldState.combat
	c["phase"] = "noah"
	c["moves"] = NOAH_MOVES
	c["acted"] = false
	c["start_fp"] = fingerprint()
	# Значки намерений: только если отпечаток хода совпал с записанным в прошлой жизни.
	var known: Dictionary = (Head.combat_memory.get(c["id"], {}) as Dictionary).get(_memory_key(), {})
	var shown: Dictionary = known.duplicate()
	# Ложные значки на высоком стрессе — решает поток головы, мир не меняется.
	if not shown.is_empty() and Development.stage_index() >= 2:
		var keys: Array = shown.keys()
		keys.sort()
		var uid: String = str(keys[Rng.head.randi_range(0, keys.size() - 1)])
		shown[uid] = "move" if shown[uid] != "move" else "attack"
	c["shown"] = shown


# --- команды Ноя ----------------------------------------------------------

func command(verb: String, arg: String, s: int) -> void:
	if not is_noah_turn():
		return
	match verb:
		"cmove":
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				_noah_move(Vector2i(p[0].to_int(), p[1].to_int()))
		"cthrow":
			var p: PackedStringArray = arg.split(",")
			if p.size() >= 1:
				_noah_throw(p[0], p[1] if p.size() > 1 else "body", p[2] if p.size() > 2 else "auto")
		"cstab":
			_noah_stab(arg)
		"cend":
			_end_noah_turn(s)


func _occupied() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for uid: Variant in WorldState.combat["units"]:
		var u: Dictionary = WorldState.combat["units"][uid]
		if str(u["out"]) == "":
			out.append(Vector2i(int(u["x"]), int(u["y"])))
	return out


func path_for_noah(target: Vector2i) -> Array[Vector2i]:
	var occ: Array[Vector2i] = _occupied()
	for c: Vector2i in occ:
		World.grid.set_point_solid(c, true)
	var p: Array[Vector2i] = []
	if World.is_walkable(target):
		p = World.grid.get_id_path(WorldState.noah_cell(), target)
	for c: Vector2i in occ:
		World.grid.set_point_solid(c, false)
	if not p.is_empty():
		p.remove_at(0)
	return p


func _noah_move(target: Vector2i) -> void:
	var c: Dictionary = WorldState.combat
	var p: Array[Vector2i] = path_for_noah(target)
	if p.is_empty() or p.size() > int(c["moves"]):
		return
	for cell: Vector2i in p:
		WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), cell)
		WorldState.noah_x = cell.x
		WorldState.noah_y = cell.y
		_pick_knife(cell)
	c["moves"] = int(c["moves"]) - p.size()
	var zone: String = str(combats[c["id"]]["zone"])
	if not Rules.in_zone(WorldState.noah_cell(), zone):
		combat_log.emit("Ной ушёл из боя")
		_end("flee")


## Подбор на ходу: нож на клетке подбирается без траты действия.
func _pick_knife(cell: Vector2i) -> void:
	var knives: Array = WorldState.combat["knives"]
	for i: int in range(knives.size() - 1, -1, -1):
		var k: Array = knives[i]
		if int(k[0]) == cell.x and int(k[1]) == cell.y:
			knives.remove_at(i)
			WorldState.items["knives"] = int(WorldState.items["knives"]) + 1


func _unit_sees_noah(u: Dictionary) -> bool:
	return Perception.can_see_cell(Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), WorldState.noah_cell())


## Ширина зоны мини-игры для броска в бойца: -1 — брони нет, мини-игры нет;
## 0 — по этой броне сейчас не пробить.
func throw_zone(uid: String) -> float:
	var u: Dictionary = WorldState.combat["units"][uid]
	var armor: String = str(u["armor"])
	if armor == "none":
		return -1.0
	var unaware: bool = not _unit_sees_noah(u)
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	var down: bool = int(u["down"]) > 0
	var base: float = 0.0
	if armor == "light":
		base = ZONE_WIDE if (unaware or in_cover or down) else ZONE_NARROW
	elif armor == "plate":
		if unaware or down or Head.skill_rank("throwing") >= 2:
			base = ZONE_NARROW
	if base <= 0.0:
		return 0.0
	base += ZONE_SKILL_STEP * Head.skill_rank("throwing")
	if not Clock.is_daylight(WorldState.step):
		base -= ZONE_NIGHT
	if Rules.dist(WorldState.noah_cell(), Vector2i(int(u["x"]), int(u["y"]))) > 4:
		base -= ZONE_FAR
	if Development.stage_index() >= 1:
		base -= ZONE_TREMOR
	return clampf(base, 0.05, 0.9)


func can_throw(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	if not is_noah_turn() or not (c["units"] as Dictionary).has(uid) or bool(c["acted"]) \
			or int(WorldState.items["knives"]) <= 0 or not Head.has_verb("knives"):
		return false
	var u: Dictionary = c["units"][uid]
	var cell: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	return str(u["out"]) == "" and Rules.dist(WorldState.noah_cell(), cell) <= THROW_RANGE \
			and Perception.line_clear(WorldState.noah_cell(), cell)


func can_stab(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	if not is_noah_turn() or not (c["units"] as Dictionary).has(uid) or bool(c["acted"]) or not Head.has_verb("fight"):
		return false
	var u: Dictionary = c["units"][uid]
	return str(u["out"]) == "" and Rules.dist(WorldState.noah_cell(), Vector2i(int(u["x"]), int(u["y"]))) == 1


## result — ввод игрока из мини-игры (hit / precise / miss), он пишется вместе с командой.
func _noah_throw(uid: String, part: String, result: String) -> void:
	if not can_throw(uid):
		return
	var c: Dictionary = WorldState.combat
	var u: Dictionary = c["units"][uid]
	var cell: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	var zone: float = throw_zone(uid)
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), cell)
	WorldState.items["knives"] = int(WorldState.items["knives"]) - 1
	(c["knives"] as Array).append([cell.x, cell.y])
	c["acted"] = true
	var hit: bool = zone < 0.0 or (zone > 0.0 and (result == "hit" or result == "precise"))
	var precise: bool = zone > 0.0 and result == "precise"
	if not (in_cover and Head.skill_rank("throwing") >= 1):
		u["aware"] = true  # бросок из укрытия с навыком не выдаёт Ноя
	if not hit:
		combat_log.emit("Нож отскочил: %s" % u["name"])
		return
	if part == "arm" or part == "leg":
		if str(u["armor"]) == "plate":
			combat_log.emit("Латы: пригвоздить нельзя")
			return
		u["lost"] = 1
		combat_log.emit("%s пригвождён и теряет действие" % u["name"])
		return
	_wound(uid, 1)
	if precise and str(u["armor"]) == "light":
		u["lost"] = 1


func _noah_stab(uid: String) -> void:
	if not can_stab(uid):
		return
	var c: Dictionary = WorldState.combat
	var u: Dictionary = c["units"][uid]
	c["acted"] = true
	var unaware: bool = not _unit_sees_noah(u)
	var down: bool = int(u["down"]) > 0
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), Vector2i(int(u["x"]), int(u["y"])))
	var armor: String = str(u["armor"])
	var ok: bool = armor == "none" or down or (armor == "light" and unaware) \
			or (armor == "plate" and unaware and Head.skill_rank("knife_close") >= 2)
	u["aware"] = true
	if not ok:
		combat_log.emit("Нож не берёт: %s" % u["name"])
		return
	var extra: int = 1 if (unaware and Head.skill_rank("knife_close") >= 2) or (down and Head.skill_rank("knife_close") >= 1) else 0
	_wound(uid, 1 + extra)


func _wound(uid: String, n: int) -> void:
	var u: Dictionary = WorldState.combat["units"][uid]
	u["wounds"] = int(u["wounds"]) + n
	if int(u["wounds"]) >= int(u["wounds_max"]):
		u["out"] = "dead"
		combat_log.emit("%s убит" % u["name"])
	else:
		combat_log.emit("%s ранен" % u["name"])


# --- ход врагов -----------------------------------------------------------

func _end_noah_turn(s: int) -> void:
	var c: Dictionary = WorldState.combat
	if _all_out():
		_end("win")
		return
	var intents: Dictionary = {}
	var ids: Array = (c["units"] as Dictionary).keys()
	ids.sort()
	for uid: Variant in ids:
		intents[str(uid)] = _enemy_act(str(uid))
		if LoopManager.has_pending_death():
			break
	if not Head.combat_memory.has(c["id"]):
		Head.combat_memory[c["id"]] = {}
	(Head.combat_memory[c["id"]] as Dictionary)[_memory_key()] = intents
	Head.dirty = true
	if LoopManager.has_pending_death():
		return
	c["phase"] = "world"
	c["resume"] = s + int(combats[c["id"]]["round_steps"])


func _all_out() -> bool:
	for uid: Variant in WorldState.combat["units"]:
		if str(WorldState.combat["units"][uid]["out"]) == "":
			return false
	return true


func _enemy_act(uid: String) -> String:
	var u: Dictionary = WorldState.combat["units"][uid]
	if str(u["out"]) != "":
		return "none"
	if int(u["lost"]) > 0:
		u["lost"] = 0
		return "lost"
	if not bool(u["aware"]):
		if not _unit_sees_noah(u):
			return "wait"
		u["aware"] = true
	var me: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	var noah: Vector2i = WorldState.noah_cell()
	u["dir"] = Rules.dir_towards(me, noah)
	if str(u["ai"]) == "ranged":
		if Rules.dist(me, noah) <= int(u["range"]) and Perception.line_clear(me, noah):
			if Perception.zone_flag(noah, "cover") != "":
				combat_log.emit("%s стреляет мимо — Ной в укрытии" % u["name"])
			else:
				_hit_noah(u)
			return "shoot"
		_enemy_step_towards(uid, u, noah)
		return "move"
	if _in_reach(u, noah):
		_hit_noah(u)
		return "attack"
	_enemy_step_towards(uid, u, noah)
	if _in_reach(u, noah):
		_hit_noah(u)
		return "attack"
	return "move"


func _in_reach(u: Dictionary, noah: Vector2i) -> bool:
	var me: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	var d: int = Rules.dist(me, noah)
	return d <= int(u["reach"]) and (d <= 1 or Perception.line_clear(me, noah))


func _enemy_step_towards(uid: String, u: Dictionary, target: Vector2i) -> void:
	var me: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	var occ: Array[Vector2i] = _occupied()
	occ.erase(me)
	occ.append(target)
	for c: Vector2i in occ:
		World.grid.set_point_solid(c, true)
	# Все кратчайшие подходы к цели; между равными выбирает поток боя.
	var ties: Array = []
	for d: Vector2i in WorldState.DIRS:
		var goal: Vector2i = target + d
		if not World.is_walkable(goal):
			continue
		var p: Array[Vector2i] = World.grid.get_id_path(me, goal)
		if p.is_empty():
			continue
		if ties.is_empty() or p.size() < (ties[0] as Array).size():
			ties = [p]
		elif p.size() == (ties[0] as Array).size():
			ties.append(p)
	for c: Vector2i in occ:
		World.grid.set_point_solid(c, false)
	if ties.is_empty():
		return
	var best: Array = ties[Rng.combat_roll(str(WorldState.combat["start_fp"]), uid, 0, ties.size())]
	if best.size() <= 1:
		return
	var steps: int = mini(ENEMY_MOVES, best.size() - 1)
	var dest: Vector2i = best[steps]
	u["x"] = dest.x
	u["y"] = dest.y
	u["dir"] = Rules.dir_towards(dest, target)


func _hit_noah(u: Dictionary) -> void:
	WorldState.noah_wounds += 1
	combat_log.emit("%s ранит Ноя" % u["name"])
	if WorldState.noah_wounds >= NOAH_WOUNDS_MAX:
		LoopManager.die(str(u["cause"]))


# --- мир между ходами -----------------------------------------------------

func on_step(s: int) -> void:
	if not is_active() or WorldState.combat["phase"] != "world":
		return
	if s + 1 >= int(WorldState.combat["resume"]):
		WorldState.combat["turn"] = int(WorldState.combat["turn"]) + 1
		_begin_noah_turn()


# --- драка без Ноя --------------------------------------------------------

## Бой без Ноя между двумя людьми, без пауз: сильнее тот, у кого strength больше
## (при равенстве — первый по коду). Проигравший ранен, оба злы.
func brawl(a: String, b: String) -> void:
	var npcs: Dictionary = ArcData.npcs()
	var sa: int = int((npcs[a] as Dictionary).get("strength", 1))
	var sb: int = int((npcs[b] as Dictionary).get("strength", 1))
	var loser: String = b if (sa > sb or (sa == sb and a < b)) else a
	WorldState.npcs[loser]["wounds"] = int(WorldState.npcs[loser]["wounds"]) + 1
	WorldState.set_npc_state(a, "mood", "angry")
	WorldState.set_npc_state(b, "mood", "angry")
	combat_log.emit("Драка: %s и %s, проиграл %s" % [ArcData.npc_name(a), ArcData.npc_name(b), ArcData.npc_name(loser)])
