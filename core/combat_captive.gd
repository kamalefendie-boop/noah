class_name CombatCaptive
## Бой: пленница на поле (combats/*.json → captive, #719). Часть автозагрузки Combat; только статические функции.
## Данные: {who: [люди], if: условия, rope: {object, state}, by: [бойцы], after: ход}. Первый из who, кто в мире и
## внутри места боя, входит в бой связанным: не ходит, враги его не ищут. Ной режет верёвку действием с предметом
## rope — пленница убегает сама. Через after ходов, когда враги знают о стороне Ноя, первый живой из by бросает
## драку, идёт за ней и тащит прочь; убили или свалили его — она вырвалась. Чем кончилось, решает цель боя free.


static func compile(raw: Variant, units: Array, where: String, errors: Array[String]) -> Dictionary:
	if raw == null:
		return {}
	var d: Dictionary = raw
	var at: String = "%s captive" % where
	var people: Array[String] = []
	for n: Variant in d.get("who", []):
		people.append(str(n))
		if not ArcData.npcs().has(str(n)):
			errors.append("%s who — нет человека «%s»" % [at, n])
	if people.is_empty():
		errors.append("%s — нужен who" % at)
	var by: Array[String] = []
	for b: Variant in d.get("by", []):
		by.append(str(b))
		if not units.any(func(u: Variant) -> bool: return str((u as Dictionary).get("id", "")) == str(b)):
			errors.append("%s by — нет бойца «%s»" % [at, b])
	if by.is_empty():
		errors.append("%s — нужен by" % at)
	if int(d.get("after", 0)) <= 0:
		errors.append("%s — нужно after больше нуля" % at)
	var rope: Dictionary = d.get("rope", {})
	var known: bool = false
	for o: Variant in ArcData.objects():
		if str((o as Dictionary)["id"]) == str(rope.get("object", "")):
			known = ((o as Dictionary).get("states", []) as Array).has(str(rope.get("state", "")))
	if not known:
		errors.append("%s rope — нужен предмет (objects.json) и его состояние" % at)
	return {"who": people, "if": Rules.compile_conditions(d.get("if", []), at + " if", errors), "by": by,
			"after": int(d.get("after", 0)), "object": str(rope.get("object", "")), "state": str(rope.get("state", ""))}


static func _data(c: Dictionary) -> Dictionary:
	return (Combat.combats.get(str(c["id"]), {}) as Dictionary).get("captive", {})


## Начало боя: кто здесь связан, тот в бою с первого хода.
static func begin(c: Dictionary) -> void:
	var d: Dictionary = _data(c)
	if d.is_empty() or not Rules.check(d["if"]):
		return
	for code: String in d["who"]:
		if str(WorldState.npcs[code]["out"]) == "" and Rules.in_zone(WorldState.person_cell(code), str(c["zone"])):
			c["captive"] = code
			Combat.join(c, code)
			return


## Кто в этом бою пленница; пусто — никого нет.
static func who(c: Dictionary) -> String:
	return str(c.get("captive", ""))


static func is_captive(c: Dictionary, uid: String) -> bool:
	return uid != "" and who(c) == uid


## Верёвка ещё цела.
static func bound(c: Dictionary, uid: String) -> bool:
	if not is_captive(c, uid):
		return false
	var d: Dictionary = _data(c)
	return not d.is_empty() and str(WorldState.objects.get(d["object"], "")) != str(d["state"])


## Верёвки больше нет: разрезана или её уволокли вместе с ней.
static func untie(c: Dictionary) -> void:
	var d: Dictionary = _data(c)
	WorldState.objects[d["object"]] = d["state"]


## План пленницы: связана — лежит, развязана — бежит прочь от всех врагов, где бы те ни были.
static func plan(c: Dictionary, uid: String) -> Dictionary:
	if bound(c, uid):
		return {"way": "wait", "target": "", "cell": [0, 0]}
	var seen: Dictionary = c["units"][uid]["seen"]
	for o: String in Combat.unit_ids(c):
		if Combat.active(c, o) and Combat.opponents(c, uid, o):
			var at: Vector2i = Combat.pos(c, o)
			seen[o] = [at.x, at.y]
	return {"way": "flee", "target": "", "cell": [0, 0]}


## Пора за ней: первый из by, кто ещё дерётся, бросает драку. Кто уже пошёл, идёт до конца, даже если его
## сторона бежит: с добычей и уходит.
static func fetches(c: Dictionary, uid: String) -> bool:
	var d: Dictionary = _data(c)
	var her: String = who(c)
	if her == "" or d.is_empty() or int(c["engaged_turns"]) < int(d["after"]) or not Combat.active(c, her) or not bound(c, her):
		return false
	for b: String in d["by"]:
		if Combat.active(c, b) and (_going(c, b) or not CombatAI.breaks(c, b)):
			return b == uid
	return false


static func _going(c: Dictionary, uid: String) -> bool:
	return (c["units"][uid]["seen"] as Dictionary).has(who(c))


static func fetch_plan(c: Dictionary, uid: String) -> Dictionary:
	var her: String = who(c)
	var at: Vector2i = Combat.pos(c, her)
	var u: Dictionary = c["units"][uid]
	if not _going(c, uid):
		Combat.tell("%s бросает драку и идёт к пленнице" % u["name"], uid, "к пленнице")
	(u["seen"] as Dictionary)[her] = [at.x, at.y]
	return {"way": "abduct", "target": her, "cell": [0, 0]}


## Цель «освободить» сейчас: done — на воле, failed — утащили или убита, "" — ещё не ясно (или пленницы нет).
static func goal(c: Dictionary) -> String:
	var her: String = who(c)
	if her == "":
		return ""
	var out: String = str(c["units"][her]["out"])
	if ["dead", "abducted"].has(out):
		return "failed"
	return "" if out == "carried" or bound(c, her) else "done"
