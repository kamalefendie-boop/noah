extends GutTest
## Разбудил бой — это не пробуждение (аудит 17.12; решение автора 17.12; #264): иначе точка возврата
## встала бы посреди боя, и каждая смерть возвращала бы в его начало.


func before_each() -> void:
	TestKit.reset()


func test_woken_by_combat_is_not_a_wake() -> void:
	Body.lie_down()
	TestKit.steps(LoopManager.wake_sleep_steps())
	Body.wake("combat")
	World.step()
	assert_eq(Head.wakes.size(), 0, "разбудил бой — точка не пишется")
	assert_eq(WorldState.noah_sleep, "", "но Ной проснулся")


func test_ordinary_wake_still_counts() -> void:
	WorldState.step = Clock.try_parse_time("d2 07:00")  # ночной сон (#276)
	Body.lie_down()
	WorldState.noah_sleep_from = WorldState.step - LoopManager.wake_sleep_steps()
	Body.wake("rested")
	World.step()
	assert_eq(Head.wakes.size(), 1)
