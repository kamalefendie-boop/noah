extends GutTest
## Пролог серой арки (#180, #561): утро понедельника учит, точка ноль — пробуждение днём, в первую
## же ночь — угроза для незнающего. Содержание арки в сообщениях не пересказывается.


func test_grey_data_loads() -> void:
	TestKit.reset(7, true)
	assert_eq(World.data_errors, [] as Array[String])


## План обучения (paths/prologue.json) с новой игры до точки ноль: бой, нож, перевязка, подслушать,
## отчёт, сон. Обучение укладывается в бюджет из prologue.json.
func test_prologue_plan_reaches_point_zero() -> void:
	TestKit.reset(12345, true)
	assert_eq(World.data_errors, [] as Array[String])
	if not World.data_errors.is_empty():
		return
	LoopManager.new_game(12345)
	var start: int = WorldState.step
	var knives: int = int(WorldState.items["knives"])
	var lessons_done: int = -1
	var path: Dictionary = ArcData.load_json("paths/prologue.json")
	var ctx: Dictionary = {}
	var errors: Array[String] = []
	var follow: Callable = func() -> void: Prologue.collect()  # как сцена: раз в шаг мира
	World.ticked.connect(follow)
	for step: Dictionary in path["plan"]:
		var at: String = "%s, %s" % [Clock.format_step(WorldState.step), step]
		if step.has("mark"):
			lessons_done = WorldState.step
			continue
		if not _play(step, ctx, at, errors) or Head.life != 1:
			World.ticked.disconnect(follow)
			fail_test("%s — шаг не удался: %s" % [at, errors])
			return
	World.ticked.disconnect(follow)
	assert_eq(int(WorldState.items["knives"]), knives, "нож после боя снова на перевязи")
	assert_eq(WorldState.noah_wounds, 0, "рана зажила")
	var budget: float = float(ArcData.load_json("prologue.json")["budget_minutes"]) * 60.0
	var seconds: float = float(lessons_done - start) / Clock.STEPS_PER_SECOND
	assert_between(seconds, 60.0, budget, "обучение на x1 укладывается в бюджет")
	assert_eq(WorldState.step, int(ArcData.return_points()[0]["step"]), "дошли до точки ноль")
	assert_false(Body.asleep(), "днём Ной проснулся")
	for focus: Dictionary in ArcData.load_json("prologue.json")["focus"]:
		assert_has(Head.prologue_seen, focus["id"], "урок сделан: " + str(focus["id"]))


func _play(step: Dictionary, ctx: Dictionary, at: String, errors: Array[String]) -> bool:
	if step.has("fight"):
		return _fight(step["fight"], errors)
	if step.has("pick"):
		if step["pick"] == "knife":
			for i: int in FallenState.of().bodies.size():
				var body: Dictionary = FallenState.of().bodies[i]
				if body.knives.is_empty():
					continue
				if Paths.plan_step({"near": [body.x, body.y]}, ctx, at, errors) != "ok":
					return false
				return _button("b:recover:%d" % i)
		for g: Variant in WorldState.ground:
			var e: Array = g
			if str(e[2]) == str(step["pick"]):
				if Paths.plan_step({"near": [int(e[0]), int(e[1])]}, ctx, at, errors) != "ok":
					return false
				return _button("b:pick:" + str(step["pick"]))
		errors.append("на земле нет " + str(step["pick"]))
		return false
	if step.has("button"):
		return _button(str(step["button"]))
	if step.has("check"):
		return World.check(str(step["check"]))
	if step.has("errand"):
		return WorldState.errand.get("id") == step["errand"] and WorldState.errand.get("status") == "done"
	return Paths.plan_step(step, ctx, at, errors) == "ok"


func _button(id: String) -> bool:
	# Мгновенные действия не посылают Actions.finished, которого ждёт Paths.plan_step.
	if not Actions.can_start(id):
		return false
	World.submit("action:" + id)
	World.step()
	return true


## Бой пролога: Ной идёт по урокам боя (#215; «lessons» в плане) или в первый ход делает команды
## плана; дальше заканчивает ход, пока бой не кончится.
func _fight(first: Array, errors: Array[String]) -> bool:
	var guard: int = 0
	while not Combat.is_active() and guard < 64:
		World.step()
		guard += 1
	if not Combat.is_active():
		errors.append("бой не начался")
		return false
	var sent: bool = false
	var turn: int = -1
	guard = 0
	while Combat.is_active() and Head.life == 1 and guard < 20000:
		if Combat.is_noah_turn():
			if first == ["lessons"]:
				var t: int = int(WorldState.combat.get("turn", 0))
				if not sent or t != turn:
					turn = t
					for cmd: String in CombatLessons.tutor_commands():
						World.submit(cmd)
				World.submit("cend")
			elif sent:
				World.submit("cend")
			else:
				for cmd: Variant in first:
					World.submit(str(cmd))
			sent = true
		World.step()
		guard += 1
	if Combat.is_active():
		errors.append("бой не завершился")
	return not Combat.is_active() and Head.life == 1


func _put_noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _zone_cell(zone: String) -> Vector2i:
	var r: Array = ArcData.zones()[zone]["rect"]
	return Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2)


## Идти по миру до времени text, держа Ноя в клетке cell. false — Ной умер раньше.
func _hold_until(text: String, cell: Vector2i) -> bool:
	var target: int = Clock.parse_time(text)
	var deaths: int = Head.deaths.size()
	while WorldState.step < target:
		_put_noah(cell)
		World.step()
		if Head.deaths.size() != deaths:
			return false
	return true


## Между уроками нет пустоты: «Пока дел нет» — не дольше четверти часа подряд (#561).
func test_no_long_gaps_between_lessons() -> void:
	TestKit.reset(12345, true)
	LoopManager.new_game(12345)
	var hours: Array[Vector2i] = []
	for f: Dictionary in ArcData.load_json("prologue.json")["focus"]:
		for c: Variant in f["if"]:
			if str(c).begins_with("time:"):
				var t: PackedStringArray = str(c).trim_prefix("time:").split("-")
				hours.append(Vector2i(Clock.parse_time(t[0]), Clock.parse_time(t[1])))
	var end: int = hours[0].y
	for h: Vector2i in hours:
		assert_lte(h.x - end, 15 * Clock.STEPS_PER_MINUTE, "урок начинается сразу за прошлым")
		end = maxi(end, h.y)


## Приказ, за которым приходит первая смерть, виден на экране, а не только сказан вслух (#561).
func test_night_order_is_on_screen() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp0")
	assert_true(_hold_until("d1 21:04", _zone_cell("kitchen_tent")))
	assert_eq(Orders.open_texts().size(), 0, "до приказа — ничего")
	assert_true(_hold_until("d1 21:06", _zone_cell("kitchen_tent")))
	assert_eq(Orders.open_texts().size(), 1, "приказ слышно и из кухни")
	assert_true(_hold_until("d1 23:01", _zone_cell("kitchen_tent")))
	assert_eq(Orders.open_texts().size(), 0, "срок вышел")


## Первая ночь: незнающий Ной идёт, куда велели, и гибнет; убийца — гоблины. От точки ноль до смерти —
## не больше пяти минут игры на обычной скорости.
func test_unknowing_noah_dies_on_the_first_night() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp0")
	var zero: int = WorldState.step
	assert_true(_hold_until("d1 21:06", _zone_cell("campfire")), "до вечера Ной дожил")
	var deaths: int = Head.deaths.size()
	var guard: int = 0
	while Head.deaths.size() == deaths and guard < 8 * 30:
		_put_noah(_zone_cell("forest_edge"))
		World.step()
		guard += 1
	assert_eq(Head.deaths.size(), deaths + 1, "опушка в первую ночь убила незнающего")
	var d: Dictionary = Head.deaths[Head.deaths.size() - 1]
	assert_eq(str(d["cause"]), "edge_scouts")
	assert_eq(Head.death_by_of(d), "kind:goblin")
	assert_lt(float(int(d["step"]) - zero) / Clock.STEPS_PER_SECOND, 300.0)


## Знающий избегает угрозы: в лагере первая ночь проходит без смерти.
func test_staying_in_camp_survives_the_first_night() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp0")
	assert_true(_hold_until("d2 05:30", _zone_cell("kitchen_tent")), "ночь в лагере пережита")


## Рядом со Щукой на опушке ночью не трогают.
func test_shchuka_keeps_noah_safe_at_the_edge() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp2")
	assert_true(_hold_until("d3 00:30", _zone_cell("kitchen_tent")))
	var shchuka: Vector2i = WorldState.person_cell("shchuka")
	assert_true(Rules.in_zone(shchuka, "forest_edge"), "Щука в дозоре на опушке")
	assert_true(_hold_until("d3 00:50", shchuka + Vector2i(1, 1)), "рядом со Щукой опушка не убивает")


## На вторую ночь опушка так же опасна.
func test_edge_kills_on_the_second_night() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp2")
	assert_true(_hold_until("d2 21:06", _zone_cell("campfire")))
	assert_false(_hold_until("d2 21:36", _zone_cell("forest_edge")), "опушка убила")
