extends GutTest
## Возврат в снимок этой жизни, в предпоследнее пробуждение (каркас 14.12, раздел 3; #117).


func before_each() -> void:
	TestKit.reset()


## Пробуждение в этом шаге: снимок берётся в конце шага.
func _wake_after(minutes: int) -> void:
	TestKit.steps(minutes * Clock.STEPS_PER_MINUTE)
	LoopManager.note_wake()
	World.step()


func test_first_wake_keeps_point_zero() -> void:
	var zero: String = Head.current_point
	assert_eq(zero, ArcData.first_point_id())
	_wake_after(30)
	assert_eq(Head.wakes.size(), 1)
	assert_eq(Head.current_point, zero, "предпоследнее — точка ноль")


func test_point_is_the_wake_before_last_and_only_moves_forward() -> void:
	_wake_after(30)
	var w1: String = str(Head.wakes[0]["id"])
	_wake_after(30)
	assert_eq(Head.current_point, w1, "закрепилось первое пробуждение, когда Ной проснулся второй раз")
	TestKit.die()
	assert_eq(Head.current_point, w1)
	assert_eq(WorldState.step, int(Head.wakes[0]["step"]), "мир — снимок того пробуждения")
	assert_eq(Head.wakes.size(), 1, "пробуждения погибшей линии выброшены")
	TestKit.wait_unfrozen()
	_wake_after(30)
	assert_eq(Head.current_point, w1, "после возврата одно пробуждение точку не двигает")
	TestKit.die()
	assert_eq(Head.current_point, w1, "умер, не поспав после возврата, — в ту же точку")
	TestKit.wait_unfrozen()
	_wake_after(30)
	var w2: String = str(Head.wakes[1]["id"])
	_wake_after(30)
	assert_eq(Head.current_point, w2, "вперёд — к следующему")


func test_short_nap_is_not_a_wake_but_real_sleep_is() -> void:
	Body.lie_down()
	TestKit.steps(30 * Clock.STEPS_PER_MINUTE)
	Body.wake()
	World.step()
	assert_eq(Head.wakes.size(), 0, "дрёма точку не двигает")
	WorldState.step = Clock.try_parse_time("d2 07:00")  # ночной сон (#276)
	Body.lie_down()
	WorldState.noah_sleep_from = WorldState.step - LoopManager.wake_sleep_steps()
	Body.wake()
	World.step()
	assert_eq(Head.wakes.size(), 1, "поспал ночью по-настоящему — пробуждение")


func test_wake_snapshot_survives_save_and_gives_the_same_return() -> void:
	_wake_after(30)
	_wake_after(30)
	var point: String = Head.current_point
	var at: int = int(Head.wakes[0]["step"])
	assert_true(LoopManager.save())
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	TestKit.die()
	assert_eq(Head.current_point, point)
	assert_eq(WorldState.step, at)


func test_life_record_keeps_its_own_start_point() -> void:
	var zero: String = Head.current_point
	World.submit("move:30,30,run")
	_wake_after(30)
	_wake_after(30)
	TestKit.die()
	assert_true(Head.recordings.has(zero), "запись жизни — у точки, с которой она началась")
	assert_eq(str(Head.deaths[-1]["from"]), zero)


func test_old_wakes_are_dropped_but_not_the_point() -> void:
	_wake_after(30)
	_wake_after(30)
	var first: String = str(Head.wakes[0]["id"])
	WorldState.step += (ArcData.return_setting("keep_wake_days") + 1) * Clock.STEPS_PER_DAY
	_wake_after(1)
	assert_true(Head.wake_record(first).is_empty(), "старше недели — выброшено")
	assert_false(Head.wake_record(Head.current_point).is_empty(), "точку не выбрасывают, даже старую")
	assert_eq(Head.wakes.size(), 2)
