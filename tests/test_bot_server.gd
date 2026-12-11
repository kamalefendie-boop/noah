extends GutTest
## Бот-тестер, сторона игры (`tools/bot_server_body.gd`): шаги плана, мгновенные приёмы, состояние.

var body: Node


func before_each() -> void:
	TestKit.reset()
	body = (load("res://tools/bot_server_body.gd") as GDScript).new()


func after_each() -> void:
	body.free()


func test_steps_run_in_order_and_built_ins_are_instant() -> void:
	var t0: int = WorldState.step
	WorldState.give_item("stone")
	var res: Array = body.call("_act", [{"near": "zone:campfire"}, {"do": "b:stone"}, {"wait": 10}])
	assert_eq(res.size(), 3)
	for r: Variant in res:
		assert_true(bool((r as Dictionary)["ok"]), str(r))
	assert_false(WorldState.has_item("stone"), "бросить камень — сразу, без ожидания конца действия")
	assert_true(WorldState.step >= t0 + 10 * Clock.STEPS_PER_MINUTE)


func test_bad_step_stops_and_debug_is_forbidden() -> void:
	var res: Array = body.call("_act", [{"cmd": "debug_die:debug"}, {"wait": 10}])
	assert_eq(res.size(), 1)
	assert_false(bool(res[0]["ok"]))
	assert_eq(Head.deaths.size(), 0)


func test_state_shows_what_the_player_would_see() -> void:
	var s: Dictionary = body.call("_state")
	for k: String in ["time", "noah", "items", "buttons", "people_seen", "journal", "leads", "outcome", "game_over"]:
		assert_true(s.has(k), k)
	assert_true((body.call("_candidate") as Dictionary).is_empty(), "кандидат — только после итога арки")
