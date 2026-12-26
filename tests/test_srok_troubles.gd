extends GutTest
## Беды в «Сроке» (#686): включены данными арки, люди и места для всех есть, тихого Ноя находят, спрятавшегося — нет.
## Сами сценарии проверяет test_troubles на заглушках, сюжет без бед — test_srok и test_srok_chase.

const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}
const FIRE: Vector2i = Vector2i(66, 90)
const LOGS: Vector2i = Vector2i(61, 92)


func before_each() -> void:
	_load({})


func after_all() -> void:
	ArcData.overlay = {}
	ArcData.arcs_override = []
	ArcData.clear_cache()
	TestKit.reset()


## Начало вторника; only — оставить одну беду.
func _load(change: Dictionary, only: String = "") -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	var arc: Dictionary = ArcData.load_json("troubles.json").duplicate(true)
	if only != "":
		var off: Array = (ArcData.load_json(Troubles.DATA)["troubles"] as Dictionary).keys()
		off.erase(only)
		arc["off"] = off
	arc.merge(change, true)
	ArcData.overlay = {"troubles.json": arc}
	ArcData.clear_cache()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)
	Head.new_game(12345, ArcData.first_point_id())
	WorldState.restore(Snapshots.for_point("rp1"))
	Recorder.start_life()


func _to(hour: int, minute: int) -> void:
	var goal: int = Clock.time_to_step(2, hour, minute)
	while WorldState.step < goal and Head.deaths.is_empty():
		var was: int = WorldState.step
		World.advance(mini(80, goal - WorldState.step))
		if WorldState.step == was:
			fail_test("время встало")
			return


func _stand(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step


func test_all_seven_are_on_and_read_clean() -> void:
	assert_eq(World.read_arc(), [] as Array[String])
	assert_true(Troubles.enabled())
	assert_eq(Troubles._list.size(), 7)


func test_there_are_people_for_each_every_morning() -> void:
	World.read_arc()
	for point: String in ["rp1", "rp3", "rp4"]:
		WorldState.restore(Snapshots.for_point(point))
		for id: String in Troubles._list:
			assert_false(Troubles._cast(id, false).is_empty(), "%s: %s" % [point, id])


## Снимки собирают на одном зерне: беда в них — один порядок у всех игр и пробуждение посреди приказа.
func test_return_points_carry_no_trouble() -> void:
	for p: Dictionary in ArcData.return_points():
		assert_false(Snapshots.for_point(str(p["id"])).has(TroublesState.KEY), str(p["id"]))


func test_another_playthrough_brings_another_order() -> void:
	World.read_arc()
	var first: Dictionary = {}
	for playthrough: int in range(1, 9):
		WorldState.restore(Snapshots.for_point("rp1"))
		Head.playthrough_seed = playthrough
		Troubles.on_minute(WorldState.step)
		first[TroublesState.of().next_id] = true
	assert_gt(first.size(), 2)


func test_the_post_and_the_ambush_can_be_reached() -> void:
	World.read_arc()
	for place: String in ["post", "ambush"]:
		assert_false(Grid.astar.get_id_path(FIRE, Troubles._place(place)).is_empty(), place)


## Вечер вторника: пьяный ищет Ноя. У костра находит сразу, за дровами — ищет до конца и уходит ни с чем.
func test_quiet_noah_is_found_and_hidden_is_not() -> void:
	for hide: bool in [false, true]:
		_load({}, "anger")
		_to(21, 5)
		_stand(LOGS if hide else FIRE)
		WorldState.hidden = hide
		WorldState.noah_wounds = 0
		_to(21, 12)
		assert_eq(TroublesState.of().id, "anger", "беда пришла")
		_to(21, 45)
		assert_eq(TroublesState.of().id, "anger" if hide else "", "спрятался" if hide else "нашли")
		_to(22, 25)
		assert_eq(TroublesState.of().id, "", "беда кончилась")
	assert_eq(WorldState.noah_wounds, 0)


## Засада у развилки бьёт, когда Ной дошёл.
func test_the_ambush_waits_at_the_fork() -> void:
	_stand(Troubles._place("ambush"))
	World.apply("start_combat:trail_ambush")
	World.step()
	assert_true(Combat.is_active() or not WorldState.quiet_combat.is_empty())
