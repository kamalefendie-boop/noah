extends GutTest
## Автопоручение (раздел 10): поручение, которое Ной уже делал в прошлых жизнях (отметка
## в Head), можно выполнить на автомате; время тратится полностью, любое событие рядом
## или команда игрока его останавливают.


func before_each() -> void:
	TestKit.reset()
	World.step()  # началось вечернее поручение


func _ids() -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in Actions.available():
		out.append(str(a["id"]))
	return out


func _kind() -> String:
	return str(Errands.current()["kind"])


func test_auto_only_for_an_errand_done_before() -> void:
	assert_false(Errands.can_auto(), "этого поручения Ной ещё не делал")
	assert_false(_ids().has("b:auto"))
	Head.errands_done.append(_kind())
	assert_true(_ids().has("b:auto"), "кнопка — среди первых трёх")


func test_finishing_an_errand_marks_it_in_the_head() -> void:
	var cur: Dictionary = Errands.current()
	var spot: Vector2i = Schedules.spots[cur["target"]][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	TestKit.steps(int(cur["stay"]) + 2)
	assert_eq(str(WorldState.errand["status"]), "done")
	assert_true(Head.errands_done.has(str(cur["kind"])))


func test_auto_walks_and_does_the_errand_spending_the_time() -> void:
	Head.errands_done.append(_kind())
	var cur: Dictionary = Errands.current()
	World.submit("action:b:auto")
	World.step()
	assert_true(WorldState.auto_errand)
	var start: int = WorldState.step
	var guard: int = 0
	while WorldState.auto_errand and guard < 4000:
		World.step()
		guard += 1
	assert_eq(str(WorldState.errand["status"]), "done", "сделал сам")
	assert_true(Rules.in_zone(WorldState.noah_cell(), str(cur["target"])))
	assert_gte(WorldState.step - start, int(cur["stay"]), "игровое время тратится полностью")


func test_any_order_stops_it() -> void:
	Head.errands_done.append(_kind())
	World.submit("action:b:auto")
	World.step()
	World.step()
	var c: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [c.x, c.y + 1])
	World.step()
	assert_false(WorldState.auto_errand)


func test_looking_around_does_not_stop_it() -> void:
	Head.errands_done.append(_kind())
	World.submit("action:b:auto")
	World.step()
	World.submit("look:3")
	World.step()
	assert_true(WorldState.auto_errand)


func test_a_noise_nearby_stops_it() -> void:
	Head.errands_done.append(_kind())
	World.submit("action:b:auto")
	World.step()
	Perception.make_noise(WorldState.noah_cell() + Vector2i(2, 0), 4)
	assert_false(WorldState.auto_errand, "событие рядом — остановка")


func test_passive_run_does_not_mark_errands() -> void:
	var r: Dictionary = SnapshotBuilder.build_preserving({})
	assert_eq((r["errors"] as Array).size(), 0)
	assert_eq(Head.errands_done, [] as Array[String])
