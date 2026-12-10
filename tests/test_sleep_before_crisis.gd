extends GutTest
## Тест 19 (решено 10 декабря 2026 по ревью наград R3): сон перед кризисом.
## 1. Сразу после возврата Ной не валится с ног — ни в одной точке, ни на одной стадии.
## 2. С распорядком пассивного Ноя и одним коротким сном (stress.json → body.short_nap_hours)
##    он доживает до кризиса (событие с crisis: true) на ногах — из каждой точки, на каждой стадии.
## Не проходит — подгонять числа в stress.json. Пока данные серой арки не устоялись, провал — «ждёт»
## (TestKit.fill_check, ревью избыточности B11).
##
## Распорядок пассивного Ноя прогоняется один раз, на стадии «норма»: на старших стадиях голод
## приходит позже и в сон клонит раньше, поэтому сон там не хуже (пока Ной не валится с ног —
## это и проверяется). Короткий сон — после последнего сна в окне (до него он пропал бы: сон
## до утра всё равно кончается, когда Ной выспался), считается «рано лёг» (body.early_penalty).


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	SnapshotBuilder.building = false
	TestKit.reset()


func _stages() -> Array:
	return ArcData.stress_data().get("stages", [])


func _collapse(stage: Dictionary) -> int:
	return int(stage.get("collapse_hours", 22)) * Clock.STEPS_PER_HOUR


func test_right_after_return_noah_is_on_his_feet() -> void:
	TestKit.reset(12345, true)
	var problems: Array[String] = []
	for p: Dictionary in ArcData.return_points():
		for st: Variant in _stages():
			var stage: Dictionary = st
			TestKit.start_at(str(p["id"]))
			Head.stress = int(stage["from"])
			Head.top_stage = -1
			if Body.tiredness() == Body.COLLAPSING:
				problems.append("точка %s, стадия %s: сразу после возврата валится с ног" % [p["id"], stage["id"]])
	TestKit.fill_check(self, problems, "тест 19: после возврата на ногах")


## Распорядок пассивного Ноя от начала арки до кризиса: по шагам — [усталость, спит].
func _passive_until_crisis() -> Array:
	var trace: Array = []
	SnapshotBuilder.building = true
	SnapshotBuilder.begin_passive(Variants.defaults())
	var script: Dictionary = SnapshotBuilder.passive_by_step()
	var life: int = Head.life
	while WorldState.step < Timeline.crisis_step and Head.life == life and WorldState.arc_outcome == "":
		trace.append([WorldState.step, WorldState.step - WorldState.noah_woke_at, WorldState.noah_sleep != ""])
		for cmd: Variant in script.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()
	trace.append([WorldState.step, WorldState.step - WorldState.noah_woke_at, WorldState.noah_sleep != ""])
	SnapshotBuilder.building = false
	return trace


func test_with_one_short_nap_noah_meets_the_crisis_on_his_feet() -> void:
	TestKit.reset(12345, true)
	var problems: Array[String] = []
	if Timeline.crisis_step <= 0:
		problems.append("в арке нужен кризис: событие с crisis: true и временем")
		TestKit.fill_check(self, problems, "тест 19: с коротким сном до кризиса")
		return
	var trace: Array = _passive_until_crisis()
	if int((trace[-1] as Array)[0]) != Timeline.crisis_step:
		problems.append("пассивный Ной не дожил до кризиса")
	var body: Dictionary = ArcData.stress_data().get("body", {})
	var nap: int = int(body.get("short_nap_hours", 2)) * Clock.STEPS_PER_HOUR
	var q: int = maxi(1, int(body.get("sleep_quality", 8)) - int(body.get("early_penalty", 0)))
	# Короткий сон: nap шагов не копится усталость и ещё снимается q/4 за шаг.
	var relief: int = nap + nap * q / 4
	var first: int = int((trace[0] as Array)[0])
	for p: Dictionary in ArcData.return_points():
		var from: int = int(p["step"]) - first
		if from < 0 or int(p["step"]) >= Timeline.crisis_step:
			continue
		# Когда лечь: после последнего сна в окне, но не раньше возврата.
		var nap_at: int = from
		for i: int in range(from + 1, trace.size()):
			if bool((trace[i - 1] as Array)[2]) and not bool((trace[i] as Array)[2]):
				nap_at = i
		for st: Variant in _stages():
			var stage: Dictionary = st
			var worst_before: int = 0
			var worst_after: int = 0
			for i: int in range(from, trace.size()):
				var t: Array = trace[i]
				if bool(t[2]):
					continue
				if i < nap_at:
					worst_before = maxi(worst_before, int(t[1]))
				elif i >= nap_at + nap:
					worst_after = maxi(worst_after, int(t[1]) - relief)
			var where: String = "точка %s, стадия %s" % [p["id"], stage["id"]]
			if worst_before >= _collapse(stage):
				problems.append(where + ": валится с ног ещё до короткого сна")
			if worst_after >= _collapse(stage):
				problems.append(where + ": и с коротким сном к кризису валится с ног (%.1f ч из %d)" % [
						float(worst_after) / Clock.STEPS_PER_HOUR, int(stage.get("collapse_hours", 22))])
	TestKit.fill_check(self, problems, "тест 19: с коротким сном до кризиса")


func test_warning_when_he_drops_before_night() -> void:
	TestKit.start_at(ArcData.first_point_id())
	WorldState.noah_sleep = ""
	var night: int = Body.night_start(WorldState.step)
	assert_true(Clock.day_part(night) == "night", "ближайшая ночь — начало части дня «ночь»")
	# Проснулся так давно, что свалится за час до ночи.
	WorldState.noah_woke_at = night - Clock.STEPS_PER_HOUR - Body._hours("collapse_hours", 22)
	assert_true(Body.warn_before_night())
	assert_ne(Body.night_thought(), "")
	WorldState.noah_woke_at = night - Body._hours("collapse_hours", 22) + Clock.STEPS_PER_HOUR
	assert_false(Body.warn_before_night(), "дотянет до ночи — мысли нет")
	WorldState.noah_sleep = "bed"
	WorldState.noah_woke_at = 0
	assert_false(Body.warn_before_night(), "спит — не думает")

