extends GutTest
## Тест 19 (решено 10 декабря 2026 по ревью наград R3): сон перед кризисом.
## 1. В начале арки (точка ноль) Ной не валится с ног ни на одной стадии; остальные возвраты — в
##    пробуждение этой жизни (#117), там он только что выспался.
## 2. С распорядком пассивного Ноя и одним коротким сном (stress.json → body.short_nap_hours)
##    он доживает до развязки — конца пассивного прогона (смерть пассивного Ноя или конец арки; «кризиса
##    арки» в системах нет, #135) — на ногах, от начала арки и от каждого пробуждения этого прогона
##    (туда возвращает смерть, #137), на каждой стадии.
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
	RunState.building = false
	TestKit.reset()


func _stages() -> Array:
	return ArcData.stress_data().get("stages", [])


func _collapse(stage: Dictionary) -> int:
	return int(stage.get("collapse_hours", 22)) * Clock.STEPS_PER_HOUR


func test_right_after_return_noah_is_on_his_feet() -> void:
	TestKit.reset(12345, true)
	var problems: Array[String] = []
	for st: Variant in _stages():
		var stage: Dictionary = st
		TestKit.start_at(ArcData.first_point_id())
		Head.stress = int(stage["from"])
		Head.top_stage = -1
		if Body.tiredness() == Body.COLLAPSING:
			problems.append("начало арки, стадия %s: валится с ног" % stage["id"])
	TestKit.fill_check(self, problems, "тест 19: после возврата на ногах")


## Распорядок пассивного Ноя от начала арки до развязки (смерть, конец арки или четыре дня): по шагам —
## [шаг, усталость, спит].
func _passive_until_end() -> Array:
	var trace: Array = []
	RunState.building = true
	SnapshotBuilder.begin_passive(Variants.defaults())
	var script: Dictionary = SnapshotBuilder.passive_by_step()
	var life: int = Head.life
	var limit: int = WorldState.step + 4 * Clock.STEPS_PER_DAY
	while WorldState.step < limit and Head.life == life and WorldState.arc_outcome == "":
		trace.append([WorldState.step, WorldState.step - WorldState.noah_woke_at, WorldState.noah_sleep != ""])
		for cmd: Variant in script.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()
	trace.append([WorldState.step, WorldState.step - WorldState.noah_woke_at, WorldState.noah_sleep != ""])
	RunState.building = false
	return trace


func test_with_one_short_nap_noah_meets_the_crisis_on_his_feet() -> void:
	TestKit.reset(12345, true)
	var problems: Array[String] = []
	var trace: Array = _passive_until_end()
	var end: int = int((trace[-1] as Array)[0])
	var body: Dictionary = ArcData.stress_data().get("body", {})
	var nap: int = int(body.get("short_nap_hours", 2)) * Clock.STEPS_PER_HOUR
	var q: int = maxi(1, int(body.get("sleep_quality", 8)) - int(body.get("early_penalty", 0)))
	# Короткий сон: nap шагов не копится усталость и ещё снимается q/4 за шаг.
	var relief: int = nap + nap * q / 4
	# Откуда: точка ноль и каждое пробуждение прогона после неё (индекс в trace = шаг от начала прогона).
	var zero: int = int(ArcData.return_points()[0]["step"]) - int((trace[0] as Array)[0])
	var starts: Array[int] = []
	if zero >= 0 and int(ArcData.return_points()[0]["step"]) < end:
		starts.append(zero)  # прогон кончился не позже точки ноль — проверять нечего
	for i: int in range(zero + 1, trace.size()):
		if bool((trace[i - 1] as Array)[2]) and not bool((trace[i] as Array)[2]) and int((trace[i] as Array)[0]) < end:
			starts.append(i)
	for from: int in starts:
		var label: String = "начало арки" if from == zero else "пробуждение %s" % Clock.format_step(int((trace[from] as Array)[0]))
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
			var where: String = "%s, стадия %s" % [label, stage["id"]]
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

