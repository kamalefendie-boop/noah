extends GutTest
## Пробуждение — после сна от четырёх часов, начатого вечером или ночью, когда бы Ной ни проснулся
## (решение автора 22.12; #476). За ночь — одно. Дневной сон точку возврата не двигает.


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


func test_early_sleeper_who_wakes_at_night_counts() -> void:
	_sleep("d2 17:00", "d3 01:00")
	assert_eq(Head.wakes.size(), 1, "проспал с вечера до часа ночи — ночь засчитана")


func test_short_evening_nap_does_not_count() -> void:
	_sleep("d2 18:00", "d2 21:00")
	assert_eq(Head.wakes.size(), 0, "меньше четырёх часов")


func test_night_split_in_two_moves_the_point_once() -> void:
	_sleep("d2 22:00", "d3 02:10")
	_sleep("d3 02:10", "d3 06:30")
	assert_eq(Head.wakes.size(), 1, "вторая половина той же ночи не в счёт")
	assert_eq(int(Head.wakes[0]["step"]), Clock.try_parse_time("d3 02:10") + 1)
	_sleep("d3 17:00", "d4 01:00")
	assert_eq(Head.wakes.size(), 2, "следующая ночь — новое пробуждение")
	assert_eq(Head.current_point, str(Head.wakes[0]["id"]), "точка — предпоследнее")


func test_point_zero_does_not_take_the_first_night() -> void:
	var at: int = Clock.try_parse_time("d2 20:00")
	Head.wakes.append({"id": "w:%d" % at, "step": at, "world": WorldState.snapshot(), "head": {}})
	Head.zero_point = "w:%d" % at
	Head.current_point = Head.zero_point
	_sleep("d2 22:00", "d3 06:30")
	assert_eq(Head.wakes.size(), 2)


func test_parts_of_day_come_from_data() -> void:
	assert_true(Body.night_sleep(Clock.try_parse_time("d2 23:00")))
	assert_true(Body.night_sleep(Clock.try_parse_time("d2 17:00")))
	assert_false(Body.night_sleep(Clock.try_parse_time("d2 12:00")))
