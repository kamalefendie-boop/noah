extends GutTest
## Бочка с водой (#490): воду набирают у брода, а хранят в лагере.
const ERRAND := "water_d2"
var e: Dictionary


func before_each() -> void:
	TestKit.reset()
	e = Errands.find(ERRAND)
	WorldState.errand = {}
	WorldState.items["hands"] = ""
	WorldState.objects["water_barrel"] = "full"
	WorldState.step = int(e["from"])
	Errands._begin(e)


func after_each() -> void:
	TestKit.reset()


func _stand(cell: Vector2i, minutes: int) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	for i: int in minutes * Clock.STEPS_PER_MINUTE:
		WorldState.step += 1
		Errands.on_step(WorldState.step)


func _ford() -> Vector2i:
	return Schedules.spots["ford"][0]


func test_done_only_when_poured_into_the_barrel() -> void:
	assert_eq(str(WorldState.items["hands"]), "bucket")
	assert_eq(str(WorldState.objects["water_barrel"]), "empty", "за ночь вычерпали")
	assert_false(Errands.bringing())
	_stand(Actions.object_cells["water_barrel"], 5)
	assert_eq(str(WorldState.errand["status"]), "active", "с пустым ведром у бочки делать нечего")
	_stand(_ford(), 3)
	assert_eq(str(WorldState.items["hands"]), "bucket_full")
	assert_true(Errands.bringing())
	_stand(_ford(), 5)
	assert_eq(str(WorldState.errand["status"]), "active", "набрал, но не донёс")
	_stand(Actions.object_cells["water_barrel"], 1)
	assert_eq(str(WorldState.errand["status"]), "done")
	assert_eq(str(WorldState.objects["water_barrel"]), "full")
	assert_eq(str(WorldState.items["hands"]), "bucket")


func test_losing_the_water_sends_noah_back() -> void:
	_stand(_ford(), 3)
	WorldState.items["hands"] = "bucket"
	_stand(Actions.object_cells["water_barrel"], 2)
	assert_eq(str(WorldState.errand["status"]), "active")
	_stand(_ford(), 3)
	assert_true(Errands.bringing())


func test_busy_hands_cannot_draw_water() -> void:
	WorldState.items["hands"] = "tray"
	_stand(_ford(), 5)
	assert_eq(str(WorldState.items["hands"]), "tray")
	assert_false(Errands.bringing())


func test_auto_errand_walks_to_the_barrel() -> void:
	Head.errands_done.append("water")
	_stand(_ford(), 3)
	Errands.start_auto()
	WorldState.path.clear()
	Errands.on_step(WorldState.step + 1)
	assert_eq(Vector2i(WorldState.path.back()), Actions.object_cells["water_barrel"])


func test_full_bucket_leaves_the_hands_with_the_errand() -> void:
	_stand(_ford(), 3)
	Errands._finish_current()
	assert_eq(str(WorldState.items["hands"]), "")


func test_scooped_water_puts_out_a_fire_only_from_a_full_barrel() -> void:
	var near: Vector2i = Actions.object_cells["water_barrel"]
	WorldState.noah_x = near.x
	WorldState.noah_y = near.y
	assert_false(Actions.can_start("scoop_water"), "на донышке — не зачерпнуть")
	WorldState.objects["water_barrel"] = "full"
	assert_true(Actions.can_start("scoop_water"))
	Actions._finish("scoop_water")
	assert_eq(str(WorldState.items["hands"]), "bucket_full")
