extends GutTest
## Сытость и сон Ноя (раздел 12): голоден — не бежит; сонному конус короче; кто валится
## с ног — засыпает, если долго стоит; сонливость — от стадии стресса, голод — на всех одинаков; ест на ужине, спит
## на подстилке; пассивный Ной в снимках ест и спит по распорядку.


func before_each() -> void:
	TestKit.reset()


func _stage_hours(id: String, key: String) -> int:
	for st: Variant in ArcData.stress_data()["stages"]:
		if str((st as Dictionary)["id"]) == id:
			return int((st as Dictionary)[key]) * Clock.STEPS_PER_HOUR
	return 0


func _stress_for(id: String) -> int:
	for st: Variant in ArcData.stress_data()["stages"]:
		if str((st as Dictionary)["id"]) == id:
			return int((st as Dictionary)["from"])
	return 0


func _ids() -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in Actions.available():
		out.append(str(a["id"]))
	return out


func test_hunger_comes_after_hours_and_a_hungry_noah_cannot_run() -> void:
	WorldState.noah_fed_at = WorldState.step
	assert_false(Body.hungry())
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	assert_true(Body.hungry())
	assert_true(World.check("hungry"))
	var to: Vector2i = WorldState.noah_cell() + Vector2i(3, 0)
	World.submit("move:%d,%d,run" % [to.x, to.y])
	World.step()
	assert_eq(WorldState.gait, "walk", "голодный не бежит")
	Rules.apply(Rules.compile_effects(["eat"], "тест", [] as Array[String]))
	assert_false(Body.hungry())


## Голод одинаков на всех стадиях (решено автором 11 декабря 2026, ревью избыточности B15),
## сонливость — нет: выше стадия — быстрее клюёт носом.
func test_hunger_is_the_same_on_every_stage() -> void:
	for id: String in ["normal", "tremor", "nightmares", "edge"]:
		Head.stress = _stress_for(id)
		WorldState.noah_fed_at = WorldState.step - Body.hunger_steps() + 1
		assert_false(Body.hungry(), "%s: ещё сыт" % id)
		WorldState.noah_fed_at -= 1
		assert_true(Body.hungry(), "%s: голоден ровно через body.hunger_hours" % id)
	assert_eq(Body.hunger_steps(), 14 * Clock.STEPS_PER_HOUR, "14 часов, как в норме")


func test_per_stage_hunger_is_a_data_error() -> void:
	var st: Dictionary = ArcData.load_json("stress.json")
	(st["stages"][2] as Dictionary)["hunger_hours"] = 16
	ArcData.overlay["stress.json"] = st
	var errors: Array[String] = []
	Development.load_arc(errors)
	assert_true(", ".join(errors).contains("hunger_hours"), str(errors))
	ArcData.overlay = {}
	World.load_arc()


func test_higher_stage_speeds_up_sleepiness() -> void:
	assert_lt(_stage_hours("edge", "sleepy_hours"), _stage_hours("normal", "sleepy_hours"))
	WorldState.noah_woke_at = WorldState.step - _stage_hours("edge", "sleepy_hours")
	assert_eq(Body.tiredness(), Body.AWAKE, "в норме ещё бодр")
	Head.stress = _stress_for("edge")
	assert_eq(Body.tiredness(), Body.SLEEPY, "на грани уже клюёт носом")


func test_sleepy_noah_sees_shorter() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)  # день: видно далеко
	var none: Array[Dictionary] = []
	Schedules.entries["yon"] = none
	WorldState.noah_x = 10
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	var far: int = Perception.VIEW_DAY - 1
	WorldState.npcs["yon"]["x"] = 10 + far
	WorldState.npcs["yon"]["y"] = 18
	WorldState.npcs["yon"]["out"] = ""
	WorldState.noah_woke_at = WorldState.step
	assert_true(Perception.can_see("noah", "yon"))
	WorldState.noah_woke_at = WorldState.step - _stage_hours("normal", "sleepy_hours")
	assert_false(Perception.can_see("noah", "yon"), "сонному конус короче")


func _to_bedding() -> void:
	WorldState.noah_x = 30
	WorldState.noah_y = 23
	WorldState.path.clear()


func test_lie_down_on_bedding_and_wake_rested() -> void:
	_to_bedding()
	WorldState.noah_woke_at = WorldState.step
	assert_true(_ids().has("sleep_bedding"), "лечь можно и заранее")
	var awake: int = _stage_hours("normal", "sleepy_hours") + Clock.STEPS_PER_HOUR
	WorldState.noah_woke_at = WorldState.step - awake
	WorldState.noah_fed_at = WorldState.step  # сытым: голодный спит хуже
	assert_true(_ids().has("sleep_bedding"))
	World.submit("action:sleep_bedding")
	TestKit.steps(Clock.STEPS_PER_MINUTE + 1)
	assert_eq(WorldState.noah_sleep, "bed")
	TestKit.steps(awake / _per_step() + Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.noah_sleep, "", "выспался и встал сам")
	assert_eq(Body.tiredness(), Body.AWAKE)


func test_a_move_order_gets_him_up_from_the_bedding() -> void:
	_to_bedding()
	Body.lie_down()
	World.submit("move:30,24")
	World.step()
	assert_eq(WorldState.noah_sleep, "")
	assert_false(WorldState.path.is_empty())


func test_exhausted_noah_falls_asleep_standing_and_does_not_hear_orders() -> void:
	WorldState.noah_woke_at = WorldState.step - _stage_hours("normal", "collapse_hours")
	assert_eq(Body.tiredness(), Body.COLLAPSING)
	WorldState.noah_still_since = WorldState.step
	var idle: int = int(ArcData.stress_data()["body"]["collapse_idle_minutes"]) * Clock.STEPS_PER_MINUTE
	TestKit.steps(idle + 1)
	assert_eq(WorldState.noah_sleep, "collapse", "долго стоял, валясь с ног, — уснул")
	var cell: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [cell.x + 2, cell.y])
	World.step()
	assert_eq(WorldState.noah_sleep, "collapse", "свалившийся не слышит приказов")
	assert_true(WorldState.path.is_empty())
	Perception.make_noise(cell + Vector2i(1, 0), Perception.LOUD)
	assert_eq(WorldState.noah_sleep, "", "громкий шум рядом будит")


func test_collapse_sleep_lasts_until_he_is_no_longer_sleepy() -> void:
	WorldState.noah_woke_at = WorldState.step - _stage_hours("normal", "collapse_hours")
	WorldState.noah_sleep = "collapse"
	var need: int = (_stage_hours("normal", "collapse_hours") - _stage_hours("normal", "sleepy_hours")) / _per_step()
	TestKit.steps(need + 2)
	assert_eq(WorldState.noah_sleep, "", "проснулся, как только перестал клевать носом")
	assert_lt(Body.tiredness(), Body.COLLAPSING, "с ног уже не валится, но настоящий сон ещё нужен")


func test_supper_gives_a_bowl_and_eating_feeds() -> void:
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	Timeline.fire("supper_portion")
	assert_true(WorldState.has_item("supper_bowl"))
	World.submit("action:eat_supper")
	TestKit.steps(11 * Clock.STEPS_PER_MINUTE)
	assert_false(WorldState.has_item("supper_bowl"))
	assert_false(Body.hungry())


func test_passive_noah_eats_and_sleeps_by_routine() -> void:
	var rp2: Dictionary = ArcData.snapshot("rp2")
	assert_eq(str(rp2.get("noah_sleep", "")), "")
	assert_gte(int(rp2["noah_fed_at"]), Clock.time_to_step(2, 11, 0), "позавтракал хлебом после утреннего поручения")
	assert_gte(int(rp2["noah_woke_at"]), Clock.time_to_step(2, 2, 0), "выспался после котлов")


# --- два раза в сутки; сон хуже, если лёг заранее или голоден (10 декабря 2026) -------

func test_two_meals_a_day_are_enough_one_is_not() -> void:
	var hours: int = Body.hunger_steps() / Clock.STEPS_PER_HOUR
	assert_gte(hours, 13, "от завтрака до ужина не голоден")
	assert_lt(hours, 24, "одной еды в сутки мало")


func test_breakfast_after_the_morning_errand() -> void:
	Timeline.fire("breakfast_portion")
	assert_true(WorldState.has_item("bread"))
	WorldState.noah_fed_at = WorldState.step - Clock.STEPS_PER_HOUR
	World.submit("action:eat_bread")
	TestKit.steps(6 * Clock.STEPS_PER_MINUTE)
	assert_false(WorldState.has_item("bread"), "съесть можно и не голодным")
	assert_eq(WorldState.noah_fed_at, WorldState.step - (WorldState.step - WorldState.noah_fed_at))


func test_early_or_hungry_sleep_is_worse() -> void:
	var body: Dictionary = ArcData.stress_data()["body"]
	var full: int = int(body["sleep_quality"])
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step - _stage_hours("normal", "sleepy_hours") - Clock.STEPS_PER_HOUR
	Body.lie_down()
	assert_false(WorldState.noah_sleep_early)
	assert_eq(Body.sleep_quality(), full, "лёг, когда клонит в сон, сытым — полный сон")
	Body.wake()
	WorldState.noah_woke_at = WorldState.step - Clock.STEPS_PER_HOUR
	Body.lie_down()
	assert_true(WorldState.noah_sleep_early)
	assert_lt(Body.sleep_quality(), full, "лёг заранее — заснуть труднее")
	var early: int = Body.sleep_quality()
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	assert_lt(Body.sleep_quality(), early, "ещё и голоден — ещё хуже")
	assert_gte(Body.sleep_quality(), 1)


func test_early_sleep_still_rests_ahead() -> void:
	_to_bedding()
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step - 8 * Clock.STEPS_PER_HOUR
	World.submit("action:sleep_bedding")
	TestKit.steps(Clock.STEPS_PER_MINUTE + 1)
	assert_eq(WorldState.noah_sleep, "bed")
	var slept: int = 0
	while WorldState.noah_sleep != "" and slept < 8 * Clock.STEPS_PER_HOUR:
		World.step()
		slept += 1
	assert_eq(WorldState.noah_sleep, "", "выспался и встал")
	assert_gte(WorldState.noah_woke_at, WorldState.step - 2, "усталость снята: в сон потянет позже")
	assert_gt(slept, 8 * Clock.STEPS_PER_HOUR / _per_step(), "заранее спится хуже, чем когда клонит в сон")


## Сколько часов усталости снимает шаг полного сна (sleep_quality в четвертях).
func _per_step() -> int:
	return int(ArcData.stress_data()["body"]["sleep_quality"]) / 4


func test_sleep_is_twice_as_fast_as_being_awake() -> void:
	assert_eq(_per_step(), 2, "8 часов сна снимают 16 часов на ногах")


func test_body_survives_save() -> void:
	WorldState.noah_fed_at = 123
	WorldState.noah_woke_at = 456
	WorldState.noah_sleep = "bed"
	var fp: String = WorldState.fingerprint()
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	assert_eq(WorldState.fingerprint(), fp)
