extends GutTest
## Поручения, действия на месте, вещи, тайник, предметы окружения, реактивные события, глаголы.


func before_each() -> void:
	TestKit.reset()


func _first_errand_with_item() -> Dictionary:
	for e: Dictionary in Errands.errands:
		if str(e["item"]) != "":
			return e
	return {}


func test_errand_gives_item_and_gets_done() -> void:
	var e: Dictionary = _first_errand_with_item()
	WorldState.step = int(e["from"])
	WorldState.items["hands"] = ""
	World.step()
	assert_eq(WorldState.errand["id"], e["id"])
	assert_eq(WorldState.items["hands"], e["item"], "вещь поручения в руках")
	var spot: Vector2i = Schedules.spots[e["target"]][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	TestKit.steps(int(e["stay"]) + 1)
	assert_eq(WorldState.errand["status"], "done")


func test_abandoned_errand_has_consequences() -> void:
	var e: Dictionary = _first_errand_with_item()
	WorldState.step = int(e["from"])
	World.step()
	# Уйти туда, где пропуска нет: за край лагеря.
	WorldState.noah_x = 38
	WorldState.noah_y = 20
	watch_signals(Timeline)
	TestKit.steps(Errands.abandon_steps + 1)
	assert_eq(WorldState.errand["status"], "abandoned")
	assert_signal_emitted(Timeline, "fired")


func test_outcast_gets_no_errands_and_is_not_searched() -> void:
	var e: Dictionary = _first_errand_with_item()
	WorldState.step = int(e["from"])
	WorldState.items["hands"] = ""
	World.step()
	assert_eq(WorldState.errand["id"], e["id"])
	var fired: Array[String] = []
	var on_fired: Callable = func(id: String, _label: String) -> void: fired.append(id)
	Timeline.fired.connect(on_fired)
	WorldState.flags["outcast"] = true
	World.step()
	assert_true(WorldState.errand.is_empty(), "изгою поручений не дают")
	assert_eq(WorldState.items["hands"], "", "вещь поручения забрали")
	WorldState.noah_x = 38
	WorldState.noah_y = 20
	TestKit.steps(Errands.abandon_steps + 1)
	Timeline.fired.disconnect(on_fired)
	assert_true(WorldState.errand.is_empty(), "и следующих не дают")
	assert_false(fired.has("errand_abandoned"), "от изгоя ничего не ждут — не ищут")
	assert_false(Errands.can_auto())
	assert_true(Errands.pass_zones().is_empty(), "без поручения нет пропуска")


func _stand_near_object(id: String) -> void:
	var c: Vector2i = Actions.object_cells[id]
	for d: Vector2i in WorldState.DIRS:
		if World.is_walkable(c + d):
			WorldState.noah_x = c.x + d.x
			WorldState.noah_y = c.y + d.y
			return


func _ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in Actions.available():
		out.append(str(b["id"]))
	return out


func test_closed_verb_hides_action() -> void:
	_stand_near_object("wine_barrel")
	Head.verbs.erase("steal")
	assert_false(_ids().has("take_wine"), "без глагола кражи кнопки нет")
	Head.verbs.append("steal")
	assert_true(_ids().has("take_wine"))


func test_action_takes_time_and_applies_effects() -> void:
	Head.verbs.append("steal")
	_stand_near_object("wine_barrel")
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "fled"  # без свидетелей
	World.submit("action:take_wine")
	World.step()
	WorldState.items["hands"] = ""  # поручение дало поднос — освободим руки под кувшин
	assert_eq(WorldState.busy_action, "take_wine")
	assert_false(WorldState.has_item("wine_jug"), "пока идёт — последствий нет")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_true(WorldState.has_item("wine_jug"))
	assert_eq(WorldState.busy_action, "")


func test_interrupted_action_gives_nothing() -> void:
	Head.verbs.append("steal")
	_stand_near_object("wine_barrel")
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "fled"
	World.submit("action:take_wine")
	World.step()
	World.submit("move:21,21")
	TestKit.steps(Clock.STEPS_PER_MINUTE * 2)
	assert_false(WorldState.has_item("wine_jug"))


func test_at_most_three_buttons_lead_first() -> void:
	for v: String in Rules.VERBS:
		Head.verbs.append(v)
	WorldState.items["pockets"] = ["stone"]
	_stand_near_object("wine_barrel")
	var buttons: Array[Dictionary] = Actions.available()
	assert_lte(buttons.size(), Actions.MAX_BUTTONS)


func test_items_slots_and_overflow() -> void:
	WorldState.items = {"hands": "", "pockets": [], "knives": 4}
	WorldState.give_item("wine_jug")
	WorldState.give_item("lantern")
	assert_eq(WorldState.items["hands"], "wine_jug")
	assert_eq(WorldState.ground.size(), 1, "вторая крупная вещь — под ноги")
	for it: String in ["coins", "file", "stone", "note"]:
		WorldState.give_item(it)
	assert_eq((WorldState.items["pockets"] as Array).size(), WorldState.MAX_POCKETS)
	assert_eq(WorldState.ground.size(), 2)
	WorldState.take_item("wine_jug")
	assert_false(WorldState.has_item("wine_jug"))


func test_stash_lives_until_end_of_life() -> void:
	var z: String = ""
	for zone: Variant in Perception.zone_access_data:
		if bool(Perception.zone_access_data[zone]["stash"]):
			z = str(zone)
	var spot: Vector2i = Schedules.spots[z][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	WorldState.items["pockets"] = ["coins"]
	World.submit("action:b:stash:coins")
	World.step()
	assert_false(WorldState.has_item("coins"))
	assert_eq(WorldState.stashes[z], ["coins"])
	World.submit("action:b:unstash:coins")
	World.step()
	assert_true(WorldState.has_item("coins"))


func test_stone_distracts() -> void:
	Head.verbs.append("distract")
	WorldState.items["pockets"] = ["stone"]
	var code: String = ArcData.npc_codes()[0]
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 20
	WorldState.noah_y = 30
	WorldState.noah_dir = 0
	var n: Dictionary = WorldState.npcs[code]
	n["x"] = 26
	n["y"] = 33
	World.submit("action:b:stone")
	World.step()
	assert_false(WorldState.has_item("stone"))
	assert_eq(WorldState.ground.size(), 1, "камень лежит, где упал")
	assert_false((n["goto"] as Array).is_empty(), "человек идёт проверить шум")


func test_objects_and_reactive_event_once() -> void:
	WorldState.vessel_doses["wine_barrel"] = {"sleep_herbs": 60}  # в мере Сивого «в самый раз»
	World.apply(World.compile_effects(["object:wine_barrel=drugged", "state:sivy.drunk+1"], "тест"))
	World.step()
	assert_eq(WorldState.npc_state("sivy", "awake"), 0, "реактивное событие сработало: выпил из бочки и свалился")
	WorldState.npcs["sivy"]["knocked_until"] = 0
	WorldState.set_npc_state("sivy", "awake", 1)
	World.apply(World.compile_effects(["state:sivy.drunk=1"], "тест"))
	World.step()
	assert_eq(WorldState.npc_state("sivy", "awake"), 1, "второй раз в этой жизни — нет")


func test_all_verbs_open_from_the_first_life() -> void:
	# Решено автором 10 декабря 2026: никаких открытий по жизням — всё доступно сразу.
	for v: String in Rules.VERBS:
		assert_true(Head.has_verb(v), "глагол %s открыт в первой жизни" % v)
