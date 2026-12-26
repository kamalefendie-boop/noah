extends GutTest
## Дымокур в «Сроке» (#637): приказ вечером, горшок бьётся по дороге, второй можно взять и донести до боя.

const POT: String = "smoke_pot"
const COLD: String = "smoke_pot_out"
const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}


func before_each() -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	Snapshots.clear()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)
	var first: String = ArcData.first_point_id()
	Head.new_game(12345, first)
	WorldState.restore(Snapshots.for_point(first))
	Recorder.start_life()
	Knowledge.update_leads()


func after_all() -> void:
	ArcData.arcs_override = []
	ArcData.clear_cache()
	TestKit.reset()


func _to(day: int, hour: int, minute: int = 0) -> void:
	var goal: int = Clock.time_to_step(day, hour, minute)
	while WorldState.step < goal and WorldState.arc_outcome == "":
		var was: int = WorldState.step
		World.advance(mini(80, goal - WorldState.step))
		if WorldState.step == was:
			fail_test("время встало")
			return


## Ной выспался и стоит на клетке: тест проверяет историю, а не усталость.
func _put(cell: Vector2i) -> void:
	World.apply("wake")
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _flag(code: String) -> bool:
	return World.check("flag:" + code)


## Действие кнопкой с места, где Ной стоит.
func _press(id: String) -> void:
	World.submit("action:" + id)
	World.advance(24)


func _go(cell: Vector2i, gait: String = "") -> void:
	World.submit("move:%d,%d%s" % [cell.x, cell.y, gait])
	for i: int in 400:
		World.advance(1)
		if WorldState.noah_cell() == cell or _flag("smudge_broke"):
			return


func _near(who: String) -> Vector2i:
	return Vector2i(int(WorldState.npcs[who]["x"]) - 1, int(WorldState.npcs[who]["y"]) + 1)


func _ordered() -> void:
	_to(1, 20, 14)
	_put(_near("yon"))
	World.advance(4)
	assert_true(_flag("smudge_asked"), "Йон велел")
	assert_true(Orders.open_texts().any(func(t: String) -> bool: return t.contains("дымокур")), "дело на экране")


func _broken() -> void:
	assert_true(_flag("smudge_broke"), "горшок разбился")
	assert_false(WorldState.has_item(POT))
	assert_eq(EmbersState.of().smoke.size(), 1, "дым на земле")
	assert_false(Orders.open_texts().any(func(t: String) -> bool: return t.contains("дымокур")), "дело не висит")


func test_walks_past_the_fire_and_the_pot_breaks() -> void:
	for gait: String in ["", ",run"]:
		before_each()
		_ordered()
		_put(Vector2i(67, 91))
		World.advance(2)
		_press("take_smudge")
		assert_true(WorldState.has_item(POT), "взял")
		assert_false(_flag("smudge_broke"), "не разбился прямо в руках")
		_go(Vector2i(78, 84), gait)
		_broken()
		assert_true(WorldState.path.is_empty(), "в дыму встал")
		assert_true(WorldState.fired_once.has("smudge_falls") or WorldState.fired_once.has("smudge_falls_shchuka"), "по дороге, при людях")
		World.advance(13 * Clock.STEPS_PER_MINUTE)
		assert_eq(EmbersState.of().smoke.size(), 0, "дым разошёлся")
		_put(Vector2i(67, 91))
		World.advance(2)
		_press("take_smudge")
		assert_true(WorldState.has_item(POT), "второй взял")
		_go(_near("sivy"))
		World.advance(16)
		assert_true(WorldState.has_item(POT), "второй не бьётся")


func test_another_way_round_it_still_breaks_at_the_tent() -> void:
	_ordered()
	_put(Vector2i(67, 91))
	World.advance(2)
	_press("take_smudge")
	WorldState.npcs["sivy"]["out"] = "left"  # Сивого по дороге нет
	_put(Vector2i(79, 86))
	World.advance(2)
	_broken()


func test_carried_elsewhere_it_stays_whole() -> void:
	_ordered()
	_put(Vector2i(67, 91))
	World.advance(2)
	_press("take_smudge")
	_go(Vector2i(64, 97))
	assert_false(_flag("smudge_broke"))
	assert_true(WorldState.has_item(POT), "ушёл в другую сторону — горшок при нём, ничего не застряло")
	_to(1, 22, 1)
	assert_false(Orders.open_texts().any(func(t: String) -> bool: return t.contains("дымокур")))


func test_slow_player_is_not_stuck() -> void:
	_ordered()
	_to(1, 22, 1)
	assert_false(Orders.open_texts().any(func(t: String) -> bool: return t.contains("дымокур")), "срок вышел — дела нет")
	_to(1, 23, 30)
	assert_eq(WorldState.arc_outcome, "")


func test_only_in_the_evening_and_only_one() -> void:
	_to(1, 16, 30)
	_put(Vector2i(67, 91))
	World.advance(2)
	_press("take_smudge")
	assert_false(WorldState.has_item(POT), "днём не стоят")
	_to(2, 21, 30)
	_put(Vector2i(67, 91))
	World.advance(2)
	_press("take_smudge")
	_press("take_smudge")
	assert_eq((WorldState.items["pockets"] as Array).count(POT), 1)


func test_burns_two_hours_and_lights_again_at_the_fire() -> void:
	_to(2, 21)
	_put(Vector2i(67, 91))
	World.advance(2)
	_press("take_smudge")
	assert_eq(CombatStrikes.item_effect(POT), "smoke")
	World.advance(121 * Clock.STEPS_PER_MINUTE)
	assert_true(WorldState.has_item(COLD), "погас")
	assert_eq(CombatStrikes.item_effect(COLD), "")
	_put(Vector2i(67, 90))
	World.advance(2)
	_press("light_smudge_campfire")
	assert_true(WorldState.has_item(POT) and not WorldState.has_item(COLD), "у костра снова тлеет")
