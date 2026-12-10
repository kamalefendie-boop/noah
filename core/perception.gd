extends Node
## Восприятие и подозрение (раздел 9). Одна функция can_see / can_hear для всех.
## Считается на шагах мира, без физики: конус по взгляду, луч по клеткам сетки.

## Для интерфейса: волны звука, подслушанные реплики, поимки.
signal noise_made(cell: Vector2i, radius: int)
## «Пуганый»: Ной вздрогнул от шума и уронил вещь (для интерфейса).
signal startled(item: String)
signal overheard(who: String, text: String)
signal caught(who: String, what: String)
## Нашли тело (для интерфейса и журнала событий).
signal body_found(finder: String, victim: String)

## Половина угла конуса — 60°: cos = 0,5.
const VIEW_COS: float = 0.5
const VIEW_DAY: int = 9
const VIEW_NIGHT: int = 4
## Спрятавшегося видно только вплотную.
const VIEW_HIDDEN: int = 1
## Подслушивание: целиком / обрывками; в режиме eavesdrop дальше.
const HEAR_FULL: int = 3
const HEAR_FRAGMENT: int = 7
const HEAR_BONUS_EAVESDROP: int = 3
## Шум шагов Ноя: бег и ходьба (кто крадётся — без шума).
const NOISE_RUN: int = 7
const NOISE_WALK: int = 3
## «Пуганый»: громкий шум (радиус не меньше LOUD) не дальше JUMPY_NEAR клеток от Ноя —
## Ной вздрагивает и роняет то, что держит в руках. Свой шум его не пугает.
const LOUD: int = 5
const JUMPY_NEAR: int = 3
const ALERT_MINUTES: int = 10
const INVESTIGATE_MINUTES: int = 5

## Последствия поимки по людям: код -> [[эффекты 1-й раз], [2-й и дальше]…] (разобранные).
var on_catch: Dictionary = {}
## Доступ зон: зона -> {access, rules [{if, access}], lit, lit_if}.
var zone_access_data: Dictionary = {}
## Шумы текущего шага: [[x, y, радиус, отвлекающий]].
var _noises: Array = []
## Убийство в лагере (murder.json): что бывает, когда нашли тело, и когда свидетель доложил.
var murder_on_found: Array[Dictionary] = []
var murder_report_if: Array[Dictionary] = []
var murder_on_report: Array[Dictionary] = []
var murder_report_to: String = ""
var murder_squad_steps: int = 0
var murder_alarm_steps: int = 0
## Кто сам наказывает за нападение или убийство, а не идёт докладывать (npcs.json → on_crime):
## код -> {assault: [эффекты], murder: [эффекты]} (разобранные).
var on_crime: Dictionary = {}


func load_arc(errors: Array[String]) -> void:
	on_catch = {}
	zone_access_data = {}
	var md: Dictionary = ArcData.murder_data()
	murder_on_found = Rules.compile_effects(md.get("on_found", []), "murder.json: on_found", errors)
	murder_report_if = Rules.compile_conditions(md.get("report_if", []), "murder.json: report_if", errors)
	murder_on_report = Rules.compile_effects(md.get("on_report", []), "murder.json: on_report", errors)
	murder_report_to = str(md.get("report_to", ""))
	if murder_report_to != "" and not ArcData.npcs().has(murder_report_to):
		errors.append("murder.json: report_to — нет человека «%s»" % murder_report_to)
	murder_squad_steps = maxi(1, int(md.get("squad_report_minutes", 20))) * Clock.STEPS_PER_MINUTE
	murder_alarm_steps = maxi(1, int(md.get("alarm_minutes", 30))) * Clock.STEPS_PER_MINUTE
	on_crime = {}
	for code: String in ArcData.npc_codes():
		var oc: Dictionary = (ArcData.npcs()[code] as Dictionary).get("on_crime", {})
		var compiled: Dictionary = {}
		for kind: Variant in oc:
			if str(kind) != "assault" and str(kind) != "murder":
				errors.append("npcs.json: %s on_crime — бывает assault или murder" % code)
				continue
			compiled[str(kind)] = Rules.compile_effects(oc[kind], "npcs.json: %s on_crime.%s" % [code, kind], errors)
		on_crime[code] = compiled
	var npcs: Dictionary = ArcData.npcs()
	for code: String in ArcData.npc_codes():
		var lists: Array = []
		for l: Variant in (npcs[code] as Dictionary).get("on_catch", []):
			lists.append(Rules.compile_effects(l, "npcs.json: %s on_catch" % code, errors))
		on_catch[code] = lists
	var zones: Dictionary = ArcData.zones()
	for z: Variant in zones:
		var zd: Dictionary = zones[z]
		var where: String = "zones.json: %s" % z
		var access: String = str(zd.get("access", "allowed"))
		if not ["allowed", "suspicious", "forbidden"].has(access):
			errors.append("%s — access бывает allowed, suspicious или forbidden" % where)
		var rules: Array = []
		for r: Variant in zd.get("access_rules", []):
			var rd: Dictionary = r
			if not ["allowed", "suspicious", "forbidden"].has(str(rd.get("access", ""))):
				errors.append("%s access_rules — access бывает allowed, suspicious или forbidden" % where)
			rules.append({"if": Rules.compile_conditions(rd.get("if", []), where, errors), "access": str(rd.get("access", access))})
		zone_access_data[str(z)] = {
			"access": access,
			"rules": rules,
			"lit": bool(zd.get("lit", false)),
			"lit_if": Rules.compile_conditions(zd.get("lit_if", []), where + " lit_if", errors) if zd.has("lit_if") else [],
			"has_lit_if": zd.has("lit_if"),
			"cover": bool(zd.get("cover", false)),
			"stash": bool(zd.get("stash", false)),
		}


# --- зрение и слух --------------------------------------------------------

## Человек на месте: в строю (не выбыл и не убит) и не спит. Для лжи и разговоров рядом.
func present(who: String) -> bool:
	return _active(who)


func _active(who: String) -> bool:
	if who == "noah":
		return true
	var n: Dictionary = WorldState.npcs[who]
	return str(n["out"]) == "" and int((n["states"] as Dictionary)["awake"]) == 1


## Видит ли a того, кто стоит в клетке b (или человека b).
func can_see(a: String, b: String) -> bool:
	if not _active(a):
		return false
	# Выбывшего (ушёл, бежал, похищен, схвачен) в мире нет; убитый лежит телом и виден.
	if b != "noah" and not ["", "dead"].has(str(WorldState.npcs[b]["out"])):
		return false
	var pa: Vector2i = WorldState.person_cell(a)
	var pb: Vector2i = WorldState.person_cell(b)
	if b == "noah" and WorldState.hidden and Rules.dist(pa, pb) > VIEW_HIDDEN:
		return false
	# Сонному Ною конус короче, спящий не видит ничего (раздел 12).
	if a == "noah" and pa != pb and Rules.dist(pa, pb) > noah_view_range(pb):
		return false
	return can_see_cell(pa, WorldState.person_dir(a), pb)


## Дальность взгляда Ноя до клетки с учётом сна (Body.view_minus).
func noah_view_range(cell: Vector2i) -> int:
	return maxi(0, view_range(cell) - Body.view_minus())


func can_see_cell(from: Vector2i, dir: int, cell: Vector2i) -> bool:
	if from == cell:
		return true
	var d: int = Rules.dist(from, cell)
	if d > view_range(cell):
		return false
	# Половина угла 60°: dot ≥ ½·|f|·|v| ⇔ 4·dot² ≥ |f|²·|v|² — в целых числах, без дробей.
	var f: Vector2i = WorldState.DIRS[dir]
	var v: Vector2i = cell - from
	var dot: int = f.x * v.x + f.y * v.y
	if dot <= 0 or 4 * dot * dot < (f.x * f.x + f.y * f.y) * (v.x * v.x + v.y * v.y):
		return false
	return line_clear(from, cell)


## Дальность взгляда до клетки: днём — далеко, ночью — близко, кроме освещённых зон.
func view_range(cell: Vector2i) -> int:
	if Clock.is_daylight(WorldState.step) or is_lit(cell):
		return VIEW_DAY
	return VIEW_NIGHT


func is_lit(cell: Vector2i) -> bool:
	for z: Variant in zone_access_data:
		var zd: Dictionary = zone_access_data[z]
		if not Rules.in_zone(cell, str(z)):
			continue
		if bool(zd["has_lit_if"]):
			if Rules.check(zd["lit_if"]):
				return true
		elif bool(zd["lit"]):
			return true
	return false


## Луч по клеткам (Брезенхем): между концами нет занятых клеток.
func line_clear(a: Vector2i, b: Vector2i) -> bool:
	var x: int = a.x
	var y: int = a.y
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	while true:
		if x == b.x and y == b.y:
			return true
		if not (x == a.x and y == a.y) and World.grid.is_point_solid(Vector2i(x, y)):
			return false
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return true


func can_hear(listener: String, cell: Vector2i, radius: int) -> bool:
	return _active(listener) and Rules.dist(WorldState.person_cell(listener), cell) <= radius


# --- шум ------------------------------------------------------------------

## Шумы текущего шага — часть шага, не мира: при откате и сбросе их не должно остаться.
func clear_step() -> void:
	_noises.clear()


## Шум в этом шаге. distract — отвлекающий (люди идут проверить).
func make_noise(cell: Vector2i, radius: int, distract: bool = false, by_noah: bool = false) -> void:
	if radius <= 0:
		return
	_noises.append([cell.x, cell.y, radius, distract])
	noise_made.emit(cell, radius)
	if not by_noah and radius >= LOUD and Body.asleep() and Rules.dist(cell, WorldState.noah_cell()) <= radius:
		Body.wake()
	if not by_noah and Rules.dist(cell, WorldState.noah_cell()) <= radius:
		Errands.stop_auto("noise")  # событие рядом — автопоручение встаёт
	if not by_noah and radius >= LOUD and Rules.dist(cell, WorldState.noah_cell()) <= JUMPY_NEAR \
			and Development.has_scar("jumpy") and str(WorldState.items["hands"]) != "":
		var it: String = str(WorldState.items["hands"])
		WorldState.items["hands"] = ""
		WorldState.ground.append([WorldState.noah_x, WorldState.noah_y, it])
		startled.emit(it)


# --- доступ зон -----------------------------------------------------------

func zone_access(zone: String) -> String:
	var zd: Dictionary = zone_access_data.get(zone, {})
	if zd.is_empty():
		return "allowed"
	for r: Variant in zd["rules"]:
		var rd: Dictionary = r
		if Rules.check(rd["if"]):
			return str(rd["access"])
	return str(zd["access"])


## Самый строгий доступ в клетке Ноя с учётом пропуска поручения: {zone, access}.
func noah_access() -> Dictionary:
	var cell: Vector2i = WorldState.noah_cell()
	var granted: Array = Errands.pass_zones()
	var worst: Dictionary = {"zone": "", "access": "allowed"}
	var rank: Dictionary = {"allowed": 0, "suspicious": 1, "forbidden": 2}
	for z: Variant in zone_access_data:
		if not Rules.in_zone(cell, str(z)) or granted.has(z):
			continue
		var acc: String = zone_access(str(z))
		if int(rank[acc]) > int(rank[worst["access"]]):
			worst = {"zone": str(z), "access": acc}
	return worst


func zone_flag(cell: Vector2i, key: String) -> String:
	for z: Variant in zone_access_data:
		if bool(zone_access_data[z][key]) and Rules.in_zone(cell, str(z)):
			return str(z)
	return ""


# --- шаг мира -------------------------------------------------------------

func on_step(s: int) -> void:
	# Шаги Ноя шумят раз в клетку; кто крадётся — без шума.
	if not WorldState.path.is_empty() and not WorldState.sneak and s == WorldState.move_started_step:
		# Навык «скрытность»: каждая ступень — шаги тише на клетку.
		var loud: int = NOISE_RUN if WorldState.gait == "run" else NOISE_WALK
		make_noise(WorldState.noah_cell(), maxi(0, loud - Head.skill_rank("stealth")), false, true)
	_react_to_noises(s)
	_noises.clear()
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if int(n["alert_until"]) > 0 and s >= int(n["alert_until"]):
			n["alert_until"] = 0
			(n["states"] as Dictionary)["alert"] = 0
		if WorldState.combat.is_empty():
			_watch_noah(code, s)
	if s % Clock.STEPS_PER_MINUTE == 0:
		_murders(s)


func _react_to_noises(s: int) -> void:
	for noise: Variant in _noises:
		var e: Array = noise
		var cell: Vector2i = Vector2i(int(e[0]), int(e[1]))
		for code: String in ArcData.npc_codes():
			if not can_hear(code, cell, int(e[2])):
				continue
			var n: Dictionary = WorldState.npcs[code]
			if WorldState.person_cell(code) == cell:
				continue
			n["dir"] = Rules.dir_towards(WorldState.person_cell(code), cell)
			(n["states"] as Dictionary)["alert"] = 1
			n["alert_until"] = s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE
			if bool(e[3]):
				n["goto"] = [cell.x, cell.y, s + INVESTIGATE_MINUTES * Clock.STEPS_PER_MINUTE]


func _watch_noah(code: String, s: int) -> void:
	# Пока Ноя ведут после поимки, его не ловят снова (раньше — полчаса слепоты после поимки).
	# Поймавший сам минуту не ловит повторно: та же поимка не считается дважды.
	if not WorldState.escort.is_empty() or s < int(WorldState.npcs[code]["cooldown"]) or not can_see(code, "noah"):
		return
	if WorldState.busy_action != "" and Actions.is_suspicious_to(WorldState.busy_action, code):
		catch(code, "action:" + WorldState.busy_action, s)
		return
	var acc: Dictionary = noah_access()
	if acc["access"] == "forbidden":
		catch(code, "zone:" + str(acc["zone"]), s)
	elif acc["access"] == "suspicious" and WorldState.path.is_empty():
		# Пройти мимо — не подозрительно; подозрительно стоять и копаться.
		observe(code, "zone:" + str(acc["zone"]), s)


## Заметил Ноя в подозрительном месте: запись и подозрение +1 (раз на место за жизнь).
func observe(code: String, what: String, s: int) -> void:
	for o: Variant in WorldState.observations:
		var e: Array = o
		if e[1] == code and e[2] == what:
			return
	WorldState.observations.append([s, code, what])
	var states: Dictionary = WorldState.npcs[code]["states"]
	states["suspicion"] = mini(3, int(states["suspicion"]) + 1)
	Errands.stop_auto("noticed")


## Поймал Ноя: действие прервано, у каждого свой ответ (npcs.json, on_catch). Потом Ноя выводят
## из места: ведут к тому, кто даёт поручение (решено автором 10 декабря 2026), а если тот сам
## поймал, спит или выбыл, — на ближайшее место, где Ною можно быть. Пока ведут, Ной не
## слушается приказов, и его не ловят снова; дошёл — снова сам по себе.
func catch(code: String, what: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["catches"] = int(n["catches"]) + 1
	n["cooldown"] = s + Clock.STEPS_PER_MINUTE
	n["dir"] = Rules.dir_towards(WorldState.person_cell(code), WorldState.noah_cell())
	WorldState.observations.append([s, code, "caught:" + what])
	var states: Dictionary = n["states"]
	states["suspicion"] = mini(3, int(states["suspicion"]) + 1)
	WorldState.set_counter("camp_suspicion", WorldState.counter("camp_suspicion") + 1)
	Actions.interrupt()
	Body.wake()
	Errands.stop_auto("caught")
	WorldState.hidden = false
	caught.emit(code, what)
	var lists: Array = on_catch.get(code, [])
	if not lists.is_empty():
		Rules.apply(lists[mini(int(n["catches"]), lists.size()) - 1])
	if not LoopManager.has_pending_death() and WorldState.combat.is_empty():
		_escort(code, s)


## Вывести Ноя после поимки: путь к тому, кто даёт поручение, или прочь из места.
func _escort(by: String, s: int) -> void:
	var to: Vector2i = Vector2i(-1, -1)
	var giver: String = str(Errands.current().get("giver", ""))
	if giver != "" and giver != by and _active(giver) and access_at(WorldState.person_cell(giver)) == "allowed":
		to = WorldState.person_cell(giver)
	else:
		to = nearest_allowed(WorldState.noah_cell())
	if to == Vector2i(-1, -1) or to == WorldState.noah_cell():
		return
	WorldState.path.clear()
	World.route_noah(to, s)
	if WorldState.path.is_empty():
		return
	# Остановиться рядом с тем, к кому ведут, а не на нём.
	if to != WorldState.noah_cell() and WorldState.path.size() > 1 and giver != "" and to == WorldState.person_cell(giver):
		WorldState.path.remove_at(WorldState.path.size() - 1)
	WorldState.escort = {"by": by}
	WorldState.follow = ""
	_walk_to(by, WorldState.path[WorldState.path.size() - 1], s)


## Доступ места для Ноя в клетке (с пропуском поручения): самый строгий из зон.
func access_at(cell: Vector2i) -> String:
	var granted: Array = Errands.pass_zones()
	var rank: Dictionary = {"allowed": 0, "suspicious": 1, "forbidden": 2}
	var worst: String = "allowed"
	for z: Variant in zone_access_data:
		if not Rules.in_zone(cell, str(z)) or granted.has(z):
			continue
		var acc: String = zone_access(str(z))
		if int(rank[acc]) > int(rank[worst]):
			worst = acc
	return worst


## Ближайшая проходимая клетка, где Ною можно быть (поиск в ширину, не дальше 40 клеток).
func nearest_allowed(from: Vector2i) -> Vector2i:
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c != from and access_at(c) == "allowed":
			return c
		if Rules.dist(c, from) >= 40:
			continue
		for d: Vector2i in WorldState.DIRS:
			var nxt: Vector2i = c + d
			if not seen.has(nxt) and World.is_walkable(nxt):
				seen[nxt] = true
				queue.append(nxt)
	return Vector2i(-1, -1)


# --- убийство в лагере (раздел 9) -------------------------------------------

## Ной убил (killed) или ранил человека лагеря. victim — код из npcs.json, а безымянный
## наёмник из боя — «~имя». Свидетели — кто видел Ноя в этот миг (seen_by — кто видел в бою;
## SQUAD — безымянные из отряда), остальных проверяет зрение мира; выживший, который знает,
## кто его ударил (victim_knows), — тоже свидетель. Тело остаётся на клетке, прятать нельзя.
## Был свидетель — тело найдено сразу. Дальше свидетель (решено автором 10 декабря 2026) либо
## сам наказывает Ноя (npcs.json → on_crime: подходит и бьёт), либо идёт ногами к тому, кому
## докладывают (murder.json → report_to), и доклад — когда дошёл (on_report). Пока идёт бой,
## никто не идёт. Убили свидетеля по дороге — идёт следующий; никого не осталось — доклада нет.
## Безымянные из отряда докладывают через squad_report_minutes: их не выследить.
const SQUAD: String = "squad"


func crime(victim: String, cell: Vector2i, killed: bool, seen_by: Array = [], victim_knows: bool = true) -> void:
	var s: int = WorldState.step
	var witnesses: Array = []
	if seen_by.has(SQUAD):
		witnesses.append(SQUAD)
	if not killed and victim_knows and victim.begins_with("~") and not witnesses.has(SQUAD):
		witnesses.append(SQUAD)
	for code: String in ArcData.npc_codes():
		if code == victim:
			if not killed and victim_knows:
				witnesses.append(code)
			continue
		if seen_by.has(code) or (not _in_combat(code) and can_see(code, "noah")):
			witnesses.append(code)
	var rec: Dictionary = {"who": victim, "x": cell.x, "y": cell.y, "step": s, "killed": killed,
			"witnesses": witnesses, "found": false, "report_at": 0}
	WorldState.murders.append(rec)
	if witnesses.is_empty():
		return
	rec["report_at"] = s + murder_squad_steps  # >0 — свидетели ещё не ответили
	if killed:
		_alarm(rec, str(witnesses[0]), s)


func _in_combat(code: String) -> bool:
	return WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code)


## Раз в минуту: кто-то увидел тело — тревога; срок вышел и свидетель жив — доклад.
func _murders(s: int) -> void:
	for m: Variant in WorldState.murders:
		var rec: Dictionary = m
		if bool(rec["killed"]) and not bool(rec["found"]):
			var body: Vector2i = Vector2i(int(rec["x"]), int(rec["y"]))
			for code: String in ArcData.npc_codes():
				if _active(code) and not _in_combat(code) \
						and can_see_cell(WorldState.person_cell(code), WorldState.person_dir(code), body):
					_alarm(rec, code, s)
					break
		if int(rec["report_at"]) > 0 and WorldState.combat.is_empty():
			_witness_acts(rec, s)


## Свидетель отвечает: сам наказывает (идёт к Ною) или идёт докладывать. Раз в минуту.
func _witness_acts(rec: Dictionary, s: int) -> void:
	var kind: String = "murder" if bool(rec["killed"]) else "assault"
	var actor: String = ""
	var squad: bool = false
	for w: Variant in rec["witnesses"]:
		if str(w) == SQUAD:
			squad = true
		elif actor == "" and _active(str(w)):
			actor = str(w)
	if actor == "":
		var anyone_left: bool = squad
		for w: Variant in rec["witnesses"]:
			if str(w) != SQUAD and str(WorldState.npcs[str(w)]["out"]) == "":
				anyone_left = true  # спит, но жив — проснётся и пойдёт
		if not anyone_left:
			rec["report_at"] = -1  # свидетели не дожили — докладывать некому
		elif squad and s >= int(rec["report_at"]) and _report_ready():
			rec["report_at"] = -1
			Rules.apply(murder_on_report)
		return
	var own: Dictionary = on_crime.get(actor, {})
	var here: Vector2i = WorldState.person_cell(actor)
	if own.has(kind):
		# Наказывает сам: подходит к Ною и бьёт.
		if Rules.dist(here, WorldState.noah_cell()) <= 1:
			rec["report_at"] = -1
			Rules.apply(own[kind])
		else:
			_walk_to(actor, WorldState.noah_cell(), s)
		return
	if murder_report_to == "" or not _active(murder_report_to):
		return  # докладывать некому сейчас — ждёт
	var to: Vector2i = WorldState.person_cell(murder_report_to)
	if actor == murder_report_to or Rules.dist(here, to) <= 1:
		if _report_ready():
			rec["report_at"] = -1
			Rules.apply(murder_on_report)
	else:
		_walk_to(actor, to, s)


func _report_ready() -> bool:
	return Rules.check(murder_report_if)


## Человек идёт к клетке (поверх распорядка, путь — раз в минуту).
func _walk_to(code: String, cell: Vector2i, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var old: Array = n["goto"]
	if old.is_empty() or int(old[0]) != cell.x or int(old[1]) != cell.y:
		n["entry"] = -3  # цель сдвинулась — проложить путь заново
	n["goto"] = [cell.x, cell.y, s + 2 * Clock.STEPS_PER_MINUTE]


## Тело нашли: все, кто на ногах, настороже, начинается розыск (murder.json → on_found).
func _alarm(rec: Dictionary, finder: String, s: int) -> void:
	rec["found"] = true
	for code: String in ArcData.npc_codes():
		if _active(code):
			var n: Dictionary = WorldState.npcs[code]
			(n["states"] as Dictionary)["alert"] = 1
			n["alert_until"] = maxi(int(n["alert_until"]), s + murder_alarm_steps)
	Rules.apply(murder_on_found)
	Errands.stop_auto("alarm")
	body_found.emit(finder, str(rec["who"]))


## Реплики события: кто из говорящих слышен Ною и насколько.
func overhear(lines: Array) -> void:
	if Body.asleep():
		return  # спящий ничего не слышит: «поспать — значит пропустить ночь»
	var bonus: int = HEAR_BONUS_EAVESDROP if WorldState.eavesdrop else 0
	for l: Variant in lines:
		var line: Dictionary = l
		var who: String = str(line["who"])
		if who != "noah" and str(WorldState.npcs[who]["out"]) != "":
			continue
		var d: int = Rules.dist(WorldState.person_cell(who), WorldState.noah_cell())
		if d > HEAR_FRAGMENT + bonus:
			continue
		var heard: String = Knowledge.hear_line(line, d, HEAR_FULL + bonus)
		Errands.stop_auto("heard")
		overheard.emit(who, heard)
