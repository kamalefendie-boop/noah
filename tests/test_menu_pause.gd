extends GutTest
## Пока открыто меню человека, время стоит (решение автора 17.12.2026, #227).


func before_each() -> void:
	TestKit.reset()
	Clock.running = true


func after_each() -> void:
	Clock.menu_open = false
	Clock.running = false


func test_open_menu_stops_the_world() -> void:
	var at: int = WorldState.step
	Clock.menu_open = true
	World._process(1.0)
	assert_eq(WorldState.step, at, "меню открыто — мир стоит")
	Clock.menu_open = false
	World._process(1.0)
	assert_gt(WorldState.step, at, "закрыл — время идёт")


func test_reset_clears_the_menu_hold() -> void:
	Clock.menu_open = true
	Clock.reset()
	assert_false(Clock.stopped())
