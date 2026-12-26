class_name Prologue
extends RefCounted
## Обучение до первой точки: какой урок идёт (current) и на что смотреть и нажимать прямо сейчас (point).
## Всё выводится из мира каждый раз заново: ушёл в сторону, бросил дело, загрузился — подсказка верна.
## Мир уроков не знает; в голове — только отметки о сделанном (Head.prologue_seen). Показ — PrologueView
## (камера) и TutorialFocus (сведение, слова задачи).

const FILE: String = "prologue.json"
const KNIFE: String = "b:pick:knife"
const HIDE: String = "b:hide"
## Красться просим не через весь лагерь, а в стольких клетках от цели.
const SNEAK_FROM: int = 10
const LEVELS: Dictionary[String, int] = {"safe": 0, "notice": 1, "catch": 2}
static var enabled: bool = false
static var first_step: int = -1
static var _focus: Array[Dictionary] = []


static func load_arc(errors: Array[String]) -> void:
	_focus.clear()
	enabled = false
	first_step = -1
	Errands.wait_limit = next_start
	Thoughts.lessons = active
	if not Actions.finished.is_connected(_on_action):
		Actions.finished.connect(_on_action)
	var raw: Variant = ArcData.load_json(FILE)
	if raw is Dictionary and raw.is_empty():
		return
	if not raw is Dictionary or not raw.get("focus") is Array:
		errors.append("prologue.json: нужен список focus")
		return
	enabled = true
	var points: Array[Dictionary] = ArcData.return_points()
	if not points.is_empty():
		first_step = int(points[0]["step"])
	if first_step <= Clock.try_parse_time(str(ArcData.start().get("time", ""))):
		errors.append("prologue.json: первая точка должна быть позже начала пролога")
	var ids: Array[String] = []
	for entry: Variant in raw["focus"]:
		if not entry is Dictionary:
			errors.append("prologue.json: фокус должен быть словарём")
			continue
		var row: Dictionary = entry
		var id: String = str(row.get("id", ""))
		var at: String = "prologue.json: focus " + id
		if id.strip_edges() == "" or ids.has(id):
			errors.append(at + " — пустой или повторный id")
			continue
		ids.append(id)
		var previous: int = errors.size()
		var conditions: Array[Dictionary] = Rules.compile_conditions(row.get("if", []), at, errors)
		var head_kinds: Array[String] = []
		Rules.head_kinds(conditions, head_kinds)
		if not head_kinds.is_empty():
			errors.append(at + " — условие головы: " + ", ".join(head_kinds))
		var target: Vector2i = _target(row, at, errors)
		var button: String = str(row.get("button", ""))
		var light: String = str(row.get("light", ""))
		if button != "" and not _known_button(button):
			errors.append(at + " — неизвестная кнопка " + button)
		if light != "" and not Actions.object_cells.has(light) and not ArcData.items().has(light):
			errors.append(at + " — неизвестная вещь " + light)
		var seconds: Variant = row.get("seconds", 5.0)
		if not (seconds is int or seconds is float) or float(seconds) <= 0.0 or not is_finite(float(seconds)):
			errors.append(at + " — seconds должно быть положительным числом")
		var done: Array[Dictionary] = Rules.compile_conditions(row.get("done", []), at, errors)
		var errand: String = str(row.get("errand", ""))
		if errand != "" and Errands.find(errand).is_empty():
			errors.append(at + " — неизвестное поручение " + errand)
		if done.is_empty() and errand == "" and button == "":
			errors.append(at + " — нечем закончить урок: нужно done, errand или button")
		var looks: Array[Dictionary] = _looks(row.get("looks", []), at, errors)
		if previous == errors.size():
			_focus.append({"id": id, "looks": looks, "if": conditions, "from": _start_of(conditions),
					"hours": conditions.filter(func(c: Dictionary) -> bool: return str(c["k"]) == "time"), "cell": target,
					"npc": str(row.get("npc", "")), "zone": str(row.get("zone", "")),
					"seconds": float(seconds), "button": button, "light": light, "done": done,
					"errand": errand, "say": str(row.get("say", "")), "sneak": bool(row.get("sneak", false)), "hint": str(row.get("hint", "Иди сюда")),
					"text": str(row.get("text", "")), "wait_text": str(row.get("wait_text", ""))})


## Что показать, пока Ной сидит на месте (#630): [{if, who, level, words}] — цвет взгляда этих людей на земле
## и слово к нему. level: catch — поймают, notice — заметят, safe — видят, но всё равно.
static func _looks(raw: Variant, at: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not raw is Array:
		errors.append(at + " — looks должен быть списком")
		return out
	for entry: Variant in raw:
		var row: Dictionary = entry if entry is Dictionary else {}
		var who: Array[String] = []
		for id: Variant in row.get("who", []) if row.get("who") is Array else []:
			who.append(str(id))
		if who.is_empty() or who.any(func(id: String) -> bool: return not ArcData.npcs().has(id)):
			errors.append(at + " — looks: who — список людей арки")
		elif not LEVELS.has(str(row.get("level", ""))) or str(row.get("words", "")) == "":
			errors.append(at + " — looks: нужны level (%s) и words" % ", ".join(LEVELS.keys()))
		else:
			out.append({"if": Rules.compile_conditions(row.get("if", []), at, errors), "who": who,
					"level": int(LEVELS[row["level"]]), "words": str(row["words"])})
	return out


static func _target(row: Dictionary, at: String, errors: Array[String]) -> Vector2i:
	var count: int = 0
	for key: String in ["cell", "npc", "object", "zone"]:
		if row.has(key):
			count += 1
	if count != 1:
		errors.append(at + " — нужна ровно одна цель")
		return Vector2i.ZERO
	if row.has("npc") and ArcData.npcs().has(str(row["npc"])):
		return Vector2i.ZERO  # клетку человека берём в момент показа
	if row.has("object") and Actions.object_cells.has(str(row["object"])):
		return Actions.object_cells[str(row["object"])]
	if row.has("zone") and Rules.ctx()["zone_rects"].has(str(row["zone"])):
		return _zone_spot(str(row["zone"]))
	var cell: Variant = row.get("cell")
	if cell is Array and cell.size() == 2:
		for coordinate: Variant in cell:
			if not (coordinate is int or coordinate is float) or int(coordinate) != float(coordinate):
				errors.append(at + " — нужны целочисленные координаты")
				return Vector2i.ZERO
		var pos: Vector2i = Vector2i(int(cell[0]), int(cell[1]))
		if Grid.astar.region.has_point(pos):
			return pos
	errors.append(at + " — неизвестная цель или клетка за границей карты")
	return Vector2i.ZERO


## Куда вести в месте: первая его стоянка, до которой можно дойти, иначе середина.
static func _zone_spot(zone: String) -> Vector2i:
	for spot: Vector2i in Schedules.spots.get(zone, []):
		if Grid.is_walkable(spot):
			return spot
	return (Rules.ctx()["zone_rects"][zone] as Rect2i).get_center()


## С какого шага урок может начаться (по условию времени); без него — с самого начала.
static func _start_of(conditions: Array[Dictionary]) -> int:
	for c: Dictionary in conditions:
		if str(c["k"]) == "time" and not bool(c.get("neg", false)):
			return int(c["from"])
	return 0


static func _known_button(id: String) -> bool:
	if Actions.actions.has(id):
		return true
	if not id.begins_with("b:"):
		return false
	match id.get_slice(":", 1):
		"auto", "cache", "hide", "unhide", "unfollow", "stone":
			return id.count(":") == 1
		"pick", "stash", "unstash":
			return id.count(":") == 2 and ArcData.items().has(id.get_slice(":", 2))
		"follow", "stab", "wounds", "pay", "bribe", "attack":
			return id.count(":") == 2 and ArcData.npcs().has(id.get_slice(":", 2))
	return false


static func active() -> bool:
	return enabled and Head.current_point == "" and Head.life == 1 and WorldState.step < first_step \
			and not RunState.building and not RunState.simulating and WorldState.arc_outcome == ""


static func _shows() -> bool:
	return active() and not World.silent() and not Replay.active


## Урок, который идёт сейчас: первый по порядку данных, чьё время настало и что ещё не сделано.
static func current() -> Dictionary:
	if not _shows():
		return {}
	for f: Dictionary in _focus:
		if not Head.prologue_seen.has(f["id"]) and Rules.check(f["if"]) and not _done(f):
			return f
	return {}


static func _done(f: Dictionary) -> bool:
	if f["button"] == KNIFE:
		return thrown_knife().is_empty()
	if f["errand"] != "":
		return WorldState.errand.get("id", "") == f["errand"] and WorldState.errand.get("status", "") == "done"
	return not (f["done"] as Array).is_empty() and Rules.check(f["done"])


## Раз в шаг мира: отметить сделанные уроки. Дело могло и не остаться в мире (подобрал и снова бросил),
## поэтому сделанное один раз больше не предлагаем. Из условий здесь — только час: остальное дело часто
## само и меняет (вещь отдана, кружка полна).
static func collect(_unused: Array[String] = []) -> void:
	if not _shows():
		return
	for f: Dictionary in _focus:
		if not Head.prologue_seen.has(f["id"]) and Rules.check(f["if"] if f["button"] == KNIFE else f["hours"]) and _done(f):
			_mark(f)


static func _mark(f: Dictionary) -> void:
	Head.prologue_seen.append(str(f["id"]))
	Head.dirty = true


## Урок без своего признака «сделано» кончается, когда сделано его действие.
static func _on_action(id: String, _label: String) -> void:
	if not _shows():
		return
	for f: Dictionary in _focus:
		if f["button"] == id and (f["done"] as Array).is_empty() and f["errand"] == "" \
				and not Head.prologue_seen.has(f["id"]) and Rules.check(f["hours"]):
			_mark(f)


static func is_done(id: String) -> bool:
	return Head.prologue_seen.has(id)


## Когда начнётся следующее дело обучения; -1 — больше нет. «Подождать» дальше него не проматывает.
static func next_start(s: int = WorldState.step) -> int:
	var best: int = -1
	if not active():
		return best
	for f: Dictionary in _focus:
		var from: int = int(f["from"])
		if from > s and not Head.prologue_seen.has(f["id"]) and (best < 0 or from < best):
			best = from
	return best


## Ближайший брошенный нож: {cell, button}. При попадании он остаётся у павшего, после отскока — на земле.
static func thrown_knife() -> Dictionary:
	var best: Dictionary = {}
	var here: Vector2i = WorldState.noah_cell()
	var found: Array[Dictionary] = []
	for i: int in FallenState.of().bodies.size():
		var body: Dictionary = FallenState.of().bodies[i]
		if not body.knives.is_empty():
			found.append({"cell": Vector2i(int(body.x), int(body.y)), "button": "b:recover:%d" % i})
	for g: Variant in WorldState.ground:
		var e: Array = g
		if str(e[2]) == "knife":
			found.append({"cell": Vector2i(int(e[0]), int(e[1])), "button": KNIFE})
	for k: Dictionary in found:
		if best.is_empty() or Rules.dist(here, k["cell"]) < Rules.dist(here, best["cell"]):
			best = k
	return best


## Слова задачи для плашки.
static func words(f: Dictionary) -> String:
	if f.is_empty():
		return "Пока дел нет" if next_start() > 0 else ""
	if f["wait_text"] != "" and _settled(f):
		return f["wait_text"]
	return f["text"]


## Ной уже на месте и делает своё дело, осталось дать времени пройти.
static func _settled(f: Dictionary) -> bool:
	if f["button"] == HIDE:
		return WorldState.hidden
	return f["errand"] != "" and WorldState.errand.get("id", "") == f["errand"] \
			and Rules.in_zone(WorldState.noah_cell(), str(Errands.current()["target"]))


## Одна точка внимания: что нажать прямо сейчас. {} — ничего (идёт дело, чужой ход, ожидание).
## kind: cell — место на земле, field — клетка боя, person — человек, button — кнопка действия (своя или
## в меню человека npc), say — ответ в разговоре, hud — кнопка интерфейса (sneak, wait, end_turn),
## look — цвет взгляда на земле: нажимать нечего, только посмотреть; turn — сперва повернуться к смотрящему.
static func point(f: Dictionary = current()) -> Dictionary:
	if not _shows():
		return {}
	if not WorldState.combat.is_empty():
		return _fight_point()
	if WorldState.busy_action != "" or WorldState.wait_until >= 0 or WorldState.auto_errand \
			or Body.asleep() or WorldState.noah_frozen() or Catches.offer_open():
		return {}
	if Dialogues.is_open():
		var say: String = str(f.get("say", ""))
		return {"kind": "say", "id": say, "words": "Ответь"} if say != "" or Dialogues.options().size() == 1 else {}
	if f.is_empty():
		return _hud("wait", "Подожди") if next_start() > 0 and Errands.can_wait() else {}
	if _settled(f):
		var look: Dictionary = _look(f)
		if not look.is_empty():
			return look
		return _hud("wait", "Подожди") if Errands.can_wait() else {}
	var here: Vector2i = WorldState.noah_cell()
	var npc: String = f["npc"]
	var cell: Vector2i = WorldState.person_cell(npc) if npc != "" else f["cell"]
	var button: String = f["button"]
	if button == KNIFE:
		var knife: Dictionary = thrown_knife()
		if knife.is_empty():
			return {}
		cell = knife["cell"]
		button = knife["button"]
	var away: int = Rules.dist(here, cell)
	if f["sneak"] and not WorldState.sneak and away <= SNEAK_FROM:
		return _hud("sneak", "Крадись")
	if WorldState.sneak and not f["sneak"] and away > SNEAK_FROM:
		return _hud("sneak", "Выпрямись")
	if button != "" and (button != HIDE or away <= 1) and _offered(button):
		return {"kind": "button", "id": button, "npc": npc, "cell": cell, "words": "Нажми"}
	if npc != "" and (f["say"] != "" or Grid.metres(here, cell) <= Actions.NEAR):
		return {"kind": "person", "id": npc, "npc": npc, "cell": cell, "words": "Щёлкни по человеку"}
	if f["hint"] == "":
		return {}  # идти никуда не надо: событие придёт само
	return {"kind": "cell", "id": "", "npc": npc, "cell": cell, "words": f["hint"]}


## Взгляд, который сейчас стоит разглядеть: середина ближайшего к Ною пятна нужного цвета. Смотрящего не
## видно — сперва повернуться к нему: чужой взгляд нарисован, только пока Ной видит человека. {} — нечего.
static func _look(f: Dictionary) -> Dictionary:
	for l: Dictionary in f["looks"]:
		if not Rules.check(l["if"]):
			continue
		if not WorldState.sneak:
			return _hud("sneak", "Крадись")  # цвета видны, только пока Ной крадётся
		var watcher: Vector2i = _watcher(l["who"])
		if watcher == DeathMark.NO_CELL:
			return {}
		if not Perception.noah_sees_cell(watcher):
			return {"kind": "turn", "id": "", "cell": watcher, "words": "Наведи сюда мышь"}
		var cell: Vector2i = _patch(l["who"], int(l["level"]))
		if cell != DeathMark.NO_CELL:
			return {"kind": "look", "id": str(l["level"]), "cell": cell, "words": l["words"]}
	return {}


## Ближайший к Ною из тех, чей взгляд разглядывают.
static func _watcher(who: Array[String]) -> Vector2i:
	var here: Vector2i = WorldState.noah_cell()
	var best: Vector2i = DeathMark.NO_CELL
	for id: String in who:
		if Perception.present(id):
			var cell: Vector2i = WorldState.person_cell(id)
			if best == DeathMark.NO_CELL or Rules.dist(here, cell) < Rules.dist(here, best):
				best = cell
	return best


static func _patch(who: Array[String], level: int) -> Vector2i:
	var seen: Dictionary[Vector2i, int] = {}
	for id: String in who:
		if Perception.present(id) and Perception.noah_sees_cell(WorldState.person_cell(id)):
			var danger: Dictionary = Perception.danger_map(id)
			for cell: Vector2i in danger:
				seen[cell] = maxi(seen.get(cell, -1), int(danger[cell]))
	var here: Vector2i = WorldState.noah_cell()
	var best: Vector2i = DeathMark.NO_CELL
	var most: int = -1000
	for cell: Vector2i in seen:
		if seen[cell] != level or cell == here:
			continue
		var same: int = -Rules.dist(here, cell)
		for d: Vector2i in WorldState.DIRS:
			same += 10 if seen.get(cell + d, -1) == level else 0
		if same > most or same == most and cell < best:
			most = same
			best = cell
	return best


static func _hud(id: String, say: String) -> Dictionary:
	return {"kind": "hud", "id": id, "words": say}


static func _offered(button: String) -> bool:
	for a: Dictionary in Actions.available_all():
		if a["id"] == button:
			return true
	return false


## Бой пролога: уроки боя (CombatLessons) — сперва место, потом цель, а когда ход потрачен — его конец.
## Чужой удар ждёт ответа — клетка, куда уйти.
static func _fight_point() -> Dictionary:
	var lesson: Dictionary = CombatLessons.current()
	if CombatDodge.is_asking():
		var to: Vector2i = CombatLessons.dodge_cell()
		if lesson.is_empty() or to == DeathMark.NO_CELL:
			return {}
		return {"kind": "field", "id": "", "cell": to, "words": "Щёлкни сюда — увернёшься"}
	if not Combat.is_noah_turn():
		return {}
	if CombatLessons.finished():
		return {}  # уроки кончились — дальше Ной дерётся сам
	if bool(WorldState.combat["acted"]) and not CombatLessons.can_act(lesson):
		return _hud("end_turn", "Конец хода")
	if lesson.is_empty():
		return {} if CombatLessons.waiting().is_empty() else _hud("end_turn", "Конец хода")
	var spot: Vector2i = CombatLessons.spot()
	if spot == DeathMark.NO_CELL:
		return _hud("end_turn", "Конец хода")
	var me: Vector2i = CombatGrid.noah()
	if spot == me:
		var target: String = str(lesson["target"])
		if lesson["how"] == "use":
			var fa: Dictionary = CombatLessons.thing(lesson)
			return {"kind": "cell", "id": "", "cell": fa["cell"], "words": fa["label"]}
		var at: Vector2i = Combat.pos(WorldState.combat, target)
		if not Combat.noah_sees(target):
			return {"kind": "field", "id": target, "cell": at, "words": "Наведи мышь и нажми F — повернуться"}
		if lesson["how"] == "push":
			return {"kind": "button", "id": "cpush:" + target, "npc": "", "cell": at, "words": "Толкни"}
		return {"kind": "field", "id": target, "cell": at, "words": "Ударь" if lesson["how"] == "stab" else "Брось нож"}
	var go: Vector2i = CombatLessons.step_to(spot)
	if go == me:
		return _hud("end_turn", "Конец хода")
	return {"kind": "field", "id": "", "cell": go, "words": "Встань сюда"}
