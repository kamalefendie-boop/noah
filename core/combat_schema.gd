class_name CombatSchema
extends RefCounted
## Форма состояния боя в мире и памяти боя в голове: приведение типов после JSON. Нижний слой
## (раздел 4 «Слои»): знает только себя — его зовут WorldState и Head, а не наоборот.

## Сетка новых боёв: 4 — четыре клетки на три метра (0,75 м, #488). 2 — прежние 0,5 м, читается
## из сохранений; 1 — метровая.
const GRID: int = 4
const NOAH_MOVES: int = 4
const UNIT_MOVES: int = 3
## Сторона своих в бою и её прежнее имя (#138): старое читается как новое.
const OURS: String = "ours"
const LEGACY_OURS: String = "camp"


static func _str_list(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for x: Variant in v:
			out.append(str(x))
	return out


static func combat(c: Variant) -> Dictionary:
	if not c is Dictionary or (c as Dictionary).is_empty():
		return {}
	var src: Dictionary = c
	var units: Dictionary = {}
	var src_units: Dictionary = src.get("units", {})
	for uid: Variant in src_units:
		units[str(uid)] = unit(src_units[uid])
	fill_order(units)
	var knives: Array = []
	for k: Variant in src.get("knives", []):
		knives.append([int((k as Array)[0]), int((k as Array)[1])])
	var morale: Dictionary = {}
	var src_morale: Dictionary = src.get("morale", {})
	for k: Variant in src_morale:
		morale[side(str(k))] = int(src_morale[k])
	var smoke: Array = []
	for k: Variant in src.get("smoke", []):
		smoke.append([int((k as Array)[0]), int((k as Array)[1]), int((k as Array)[2])])
	var oil: Array = []
	for k: Variant in src.get("oil", []):
		oil.append([int((k as Array)[0]), int((k as Array)[1])])
	var held: Dictionary = {}
	var src_held: Dictionary = src.get("held", {})
	if not src_held.is_empty():
		held = {"by": str(src_held["by"])}
	var goals: Dictionary = {}
	var src_goals: Dictionary = src.get("goals", {})
	for k: Variant in src_goals:
		goals[str(k)] = str(src_goals[k])
	var grab: Dictionary = {}
	var src_grab: Dictionary = src.get("grab", {})
	if not src_grab.is_empty():
		grab = {"by": str(src_grab["by"])}
	var pending: Array = []
	for p: Variant in src.get("pending", []):
		pending.append(str(p))
	var result: Dictionary = {
		"id": str(src.get("id", "")), "turn": int(src.get("turn", 1)), "phase": str(src.get("phase", "noah")),
		"resume": int(src.get("resume", 0)), "moves": int(src.get("moves", NOAH_MOVES)),
		"acted": bool(src.get("acted", false)), "units": units, "knives": knives,
		"start_fp": str(src.get("start_fp", "")), "morale": morale,
		"noah": bool(src.get("noah", true)), "zone": str(src.get("zone", "")),
		"until_wound": bool(src.get("until_wound", false)), "ended": bool(src.get("ended", false)),
		"noah_reacted": bool(src.get("noah_reacted", false)),
		"smoke": smoke, "oil": oil, "ambush": bool(src.get("ambush", false)), "held": held, "grab": grab,
		"after": str(src.get("after", "")), "startled": bool(src.get("startled", false)),
		"jumped": bool(src.get("jumped", false)),
		"engaged_turns": int(src.get("engaged_turns", 0)), "routed": _str_list(src.get("routed", [])),
		"avengers": _str_list(src.get("avengers", [])),
		"attacker": side(str(src.get("attacker", "enemy"))), "queue": _str_list(src.get("queue", [])),
		"qi": int(src.get("qi", 0)), "chase": int(src.get("chase", 0)),
		"second_knife": bool(src.get("second_knife", false)), "goals": goals,
		"pending": pending, "noah_down": int(src.get("noah_down", 0)),
		"announced": bool(src.get("announced", false)),
	}
	# Не меняем снимки и отпечатки боёв без стража.
	if int(src.get("subdivision", 1)) in [2, GRID]:
		result["subdivision"] = int(src["subdivision"])
		result["subcell"] = clampi(int(src.get("subcell", 0)), 0, 3)
	# Эти поля есть, только когда есть что помнить.
	if src.has("oil_tip"):
		var tip: Array = src["oil_tip"]
		result["oil_tip"] = [int(tip[0]),int(tip[1])]
		if src.has("oil_field"):
			result["oil_field"] = (src.oil_field as Array).map(func(p: Array) -> Array: return [int(p[0]),int(p[1])])
		if src.has("oil_fire"):
			var fire: Dictionary = src.oil_fire
			result["oil_fire"] = {"until":int(fire.until),"x":int(fire.x),"y":int(fire.y),
					"tiles":(fire.tiles as Array).map(func(p: Array) -> Array: return [int(p[0]),int(p[1])])}
		if src.has("oil_slips"):
			result["oil_slips"] = {}
			for uid: String in src.oil_slips:
				result.oil_slips[uid] = int(src.oil_slips[uid])
	if not (src.get("embers", []) as Array).is_empty():
		result["embers"] = (src["embers"] as Array).map(func(k: Array) -> Array: return [int(k[0]), int(k[1]), int(k[2])])
	if src.has("blow"):
		result["blow"] = {"by": str(src["blow"]["by"]), "back": str(src["blow"]["back"])}
		if bool(src["blow"].get("parting", false)):
			result["blow"]["parting"] = true
		if src["blow"].has("target"):
			result["blow"]["target"] = str(src["blow"]["target"])
		if src["blow"].has("ground_price"):
			result["blow"]["ground_price"] = int(src["blow"]["ground_price"])
	if src.has("noah_force"):
		result["noah_force"] = int(src["noah_force"])
	if src.has("second"):
		result["second"] = int(src["second"])
	if str(src.get("captive", "")) != "":  # кто связан на поле (CombatCaptive, #719)
		result["captive"] = str(src["captive"])
	if src.has("shoved"):
		result["shoved"] = int(src["shoved"])
	if bool(src.get("act_lost", false)):
		result["act_lost"] = true
	if int(src.get("chase_lost", 0)) > 0:
		result["chase_lost"] = int(src["chase_lost"])
	if bool(src.get("noah_earned", false)):
		result["noah_earned"] = true
	if str(src.get("noah_open", "")) != "":
		result["noah_open"] = str(src["noah_open"])
	if str(src.get("noah_guard", "")) != "":
		result["noah_guard"] = str(src["noah_guard"])
	return result


static func unit(v: Variant) -> Dictionary:
	var u: Dictionary = v
	var traits: Array = []
	for t: Variant in u.get("traits", []):
		traits.append(str(t))
	var seen: Dictionary = {}
	var src_seen: Dictionary = u.get("seen", {})
	for k: Variant in src_seen:
		seen[str(k)] = [int((src_seen[k] as Array)[0]), int((src_seen[k] as Array)[1])]
	var plan: Dictionary = {}
	var src_plan: Dictionary = u.get("plan", {})
	if not src_plan.is_empty():
		plan = {"way": str(src_plan.get("way", "wait")), "target": str(src_plan.get("target", "")),
				"cell": [int((src_plan.get("cell", [0, 0]) as Array)[0]), int((src_plan.get("cell", [0, 0]) as Array)[1])]}
		if bool(src_plan.get("aimed", false)):  # стрелок прицелился ещё в начале хода (#707)
			plan["aimed"] = true
	var result: Dictionary = {
		"name": str(u.get("name", "")), "side": side(str(u.get("side", "enemy"))), "npc": str(u.get("npc", "")),
		"kind": str(u.get("kind", "")), "x": int(u["x"]), "y": int(u["y"]), "dir": int(u.get("dir", 0)),
		"wounds": int(u.get("wounds", 0)), "wounds_max": int(u.get("wounds_max", 2)),
		"armor": str(u.get("armor", "none")), "ai": str(u.get("ai", "melee")),
		"reach": int(u.get("reach", 1)), "range": int(u.get("range", 0)), "moves": int(u.get("moves", UNIT_MOVES)),
		"cause": str(u.get("cause", "")), "power": int(u.get("power", 1)), "traits": traits,
		"weapon": str(u.get("weapon", "light")), "style": str(u.get("style", "")),
		"armor_front": bool(u.get("armor_front", false)), "reacted": bool(u.get("reacted", false)),
		"poison_hours": int(u.get("poison_hours", 0)),
		"woman": bool(u.get("woman", false)), "carry": str(u.get("carry", "")),
		"hidden": bool(u.get("hidden", false)),
		"out": str(u.get("out", "")), "down": int(u.get("down", 0)), "lost": int(u.get("lost", 0)),
		"loot": int(u.get("loot", 0)), "grudge": str(u.get("grudge", "")), "hurt_by": str(u.get("hurt_by", "")),
		"seen": seen, "plan": plan, "gear": str(u.get("gear", "")), "broken": bool(u.get("broken", false)),
		"stamina": str(u.get("stamina", "normal")), "tired": int(u.get("tired", 0)),
		"worked": bool(u.get("worked", false)), "order": int(u.get("order", -1)),
	}
	if int(u.get("damage", 1)) > 1:  # во сколько раз больше ран наносит (#732)
		result["damage"] = int(u["damage"])
	if str(u.get("open", "")) != "":  # открыт до своего хода (CombatOpen); ключ — только пока открыт
		result["open"] = str(u["open"])
	if not (u.get("blows", []) as Array).is_empty():  # свои удары сильного (CombatBlows)
		result["blows"] = (u["blows"] as Array).map(func(b: Variant) -> String: return str(b))
	if int(u.get("away", 0)) > 0:  # сколько своих ходов подряд не достал Ноя (#707)
		result["away"] = int(u["away"])
	if u.get("watching_bush", false):
		result["watching_bush"] = true
	if u.get("blinded", false):  # потерял Ноя в дыму (CombatSmoke)
		result["blinded"] = true
	# Сколько убил в этом бою (строка-цепочка «рубил всех на пути», #121): ключ появляется с первым убитым.
	if int(u.get("killed", 0)) > 0:
		result["killed"] = int(u["killed"])
	if u.has("embedded_knives"):
		var knives: Array = []
		for mark: Dictionary in u["embedded_knives"]:
			knives.append({"part": str(mark["part"]), "side": int(mark["side"])})
		result["embedded_knives"] = knives
	return result


## Порядок вступления в бой (аудит К1, #111): равные по дистанции ходят в этом порядке, а не в порядке
## ключей словаря — после загрузки ключи идут по алфавиту. Бойцу без номера (старое сохранение)
## номер дают по порядку словаря, после уже выданных.
static func fill_order(units: Dictionary) -> void:
	var next: int = 0
	for uid: Variant in units:
		next = maxi(next, int((units[uid] as Dictionary)["order"]) + 1)
	for uid: Variant in units:
		var u: Dictionary = units[uid]
		if int(u["order"]) < 0:
			u["order"] = next
			next += 1


## Память боя (раздел 15, «Память боя — по бойцам»): бой -> боец -> план -> сколько раз Ной видел,
## как боец его выполнял. Старый формат (по отпечаткам ходов) при загрузке отбрасывается.
static func memory(m: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not m is Dictionary:
		return out
	for cid: Variant in (m as Dictionary):
		var units: Dictionary = {}
		var src: Dictionary = (m as Dictionary)[cid] if (m as Dictionary)[cid] is Dictionary else {}
		for uid: Variant in src:
			if not src[uid] is Dictionary:
				continue
			var plans: Dictionary = {}
			for plan: Variant in src[uid]:
				var n: Variant = src[uid][plan]
				if n is float or n is int:
					plans[str(plan)] = int(n)
			if not plans.is_empty():
				units[str(uid)] = plans
		out[str(cid)] = units
	return out


## Виденные реакции по видам оружия (раздел 15, «увидел — знаю»): вид -> сколько раз.
static func reactions(m: Variant) -> Dictionary:
	var out: Dictionary = {}
	if m is Dictionary:
		for k: Variant in (m as Dictionary):
			out[str(k)] = int((m as Dictionary)[k])
	return out


## Сторона из сохранения: прежнее имя своих (до #138) читается как новое.
static func side(s: String) -> String:
	return OURS if s == LEGACY_OURS else s
