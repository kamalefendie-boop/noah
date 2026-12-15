extends GutTest
## Часы: перевод шага во время и обратно, скорость, advance().


func before_each() -> void:
	TestKit.reset()


func test_step_zero_is_day_one_midnight() -> void:
	assert_eq(Clock.format_step(0), "д1 00:00")


func test_eight_steps_per_minute_and_day_length() -> void:
	assert_eq(Clock.STEPS_PER_DAY, 11520)
	assert_eq(Clock.format_step(8), "д1 00:01")
	assert_eq(Clock.format_step(11520), "д2 00:00")
	assert_almost_eq(Clock.STEPS_PER_SECOND, 10.6667, 0.001)


func test_time_to_step_and_back() -> void:
	assert_eq(Clock.time_to_step(1, 19, 0), 9120)
	assert_eq(Clock.parse_time("д2 12:00"), 17280)
	assert_eq(Clock.format_step(20640), "д2 19:00")
	for s: int in [0, 7, 8, 9119, 11519, 11520, 20647, 40000]:
		assert_eq(Clock.parse_time(Clock.format_step(s)), s - s % Clock.STEPS_PER_MINUTE, "шаг %d" % s)


func test_advance_does_exactly_n_steps() -> void:
	var start: int = WorldState.step
	assert_eq(World.advance(100), 100)
	assert_eq(WorldState.step, start + 100)


func test_clock_does_not_run_by_itself_in_tests() -> void:
	var start: int = WorldState.step
	await wait_process_frames(5)
	assert_eq(WorldState.step, start)
