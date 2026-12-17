extends GutTest
## Пробуждение — только после ночного сна (решение автора 17.12; #276): заснул вечером или ночью,
## проснулся утром. Дневной сон точку возврата не двигает.


func before_each() -> void:
	TestKit.reset()


func _sleep(from: String, to: String) -> void:
	WorldState.step = Clock.try_parse_time(to)
	Body.lie_down()
	WorldState.noah_sleep_from = Clock.try_parse_time(from)
	Body.wake("rested")
	World.step()


func test_night_sleep_is_a_wake() -> void:
	_sleep("d2 00:30", "d2 06:30")
	assert_eq(Head.wakes.size(), 1)


func test_day_sleep_is_not() -> void:
	_sleep("d2 11:30", "d2 16:30")
	assert_eq(Head.wakes.size(), 0, "днём спал — точка не двигается")


func test_woke_in_the_night_is_not() -> void:
	_sleep("d2 18:00", "d2 23:30")
	assert_eq(Head.wakes.size(), 0, "лёг вечером, проснулся ночью — ещё не утро")


func test_parts_of_day_come_from_data() -> void:
	assert_true(Body.night_sleep(Clock.try_parse_time("d2 23:00"), Clock.try_parse_time("d3 07:00")))
	assert_false(Body.night_sleep(Clock.try_parse_time("d2 12:00"), Clock.try_parse_time("d2 17:30")))
