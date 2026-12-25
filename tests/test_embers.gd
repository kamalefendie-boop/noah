extends GutTest
## Тлеющие вещи и дым вне боя (#637): гаснут сами, разжигаются обычным действием, откатываются с миром.

const POT: String = "t_pot"
const COLD: String = "t_pot_out"
const MINUTES: int = 5


func before_each() -> void:
	TestKit.reset()
	var items: Dictionary = {"items": ArcData.items().duplicate(true)}
	items["items"][POT] = {"name": "горшок", "slot": "pocket", "combat": "smoke", "embers": {"minutes": MINUTES, "out": COLD}}
	items["items"][COLD] = {"name": "погасший горшок", "slot": "pocket"}
	ArcData.overlay = {"items.json": items}
	ArcData.clear_cache()
	assert_eq(World.read_arc(), [] as Array[String])


func after_each() -> void:
	ArcData.overlay = {}
	ArcData.clear_cache()
	TestKit.reset()


func _minutes(n: int) -> void:
	for i: int in n:
		WorldState.step += Clock.STEPS_PER_MINUTE
		Embers.on_minute(WorldState.step)


func test_goes_out_in_the_pocket_and_is_useless_in_a_fight() -> void:
	WorldState.give_item(POT)
	assert_eq(CombatStrikes.item_effect(POT), "smoke")
	_minutes(MINUTES)
	assert_true(WorldState.has_item(POT), "ещё тлеет")
	assert_eq(Embers.minutes_left(POT), 1)
	_minutes(1)
	assert_false(WorldState.has_item(POT))
	assert_true(WorldState.has_item(COLD), "погас в том же кармане")
	assert_eq(CombatStrikes.item_effect(COLD), "", "в бою погасший ничего не делает")


func test_goes_out_on_the_ground_too() -> void:
	WorldState.give_item(POT)
	_minutes(2)
	WorldState.take_item(POT)
	WorldState.ground.append([3, 4, POT])
	_minutes(MINUTES)
	assert_eq(WorldState.ground.back(), [3, 4, COLD], "положил на землю — срок не начинается заново")


func test_rekindled_burns_the_full_time_again() -> void:
	WorldState.give_item(POT)
	_minutes(MINUTES + 1)
	World.apply("rekindle:" + POT)
	_minutes(MINUTES)
	assert_true(WorldState.has_item(POT))
	_minutes(1)
	assert_true(WorldState.has_item(COLD))


func test_thrown_pot_leaves_no_trace_in_the_state() -> void:
	WorldState.give_item(POT)
	_minutes(1)
	assert_true(WorldState.snapshot().has("embers"))
	WorldState.take_item(POT)
	_minutes(1)
	assert_false(WorldState.snapshot().has("embers"), "пустое в снимок не пишется")


func test_survives_a_save_and_rolls_back() -> void:
	var clean: Dictionary = WorldState.snapshot()
	WorldState.give_item(POT)
	World.apply("smoke:noah,6")
	_minutes(2)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	var print_before: String = WorldState.fingerprint()
	WorldState.restore(clean)
	assert_true(EmbersState.of().out_at.is_empty() and EmbersState.of().smoke.is_empty(), "откатилось")
	WorldState.restore(saved)
	assert_eq(WorldState.fingerprint(), print_before)


func test_smoke_clears_and_the_view_follows() -> void:
	var view := PotSmoke.new()
	add_child_autofree(view)
	World.apply("smoke:noah,3")
	view.sync()
	assert_eq(view.count(), 1)
	_minutes(2)
	assert_eq(EmbersState.of().smoke.size(), 1)
	_minutes(1)
	assert_eq(EmbersState.of().smoke.size(), 0)
	view._process(PotSmoke.FADE + 0.1)
	assert_eq(view.count(), 0, "разошлось")


func test_bad_data_is_named() -> void:
	var items: Dictionary = {"items": ArcData.items().duplicate(true)}
	items["items"][POT]["embers"] = {"minutes": 0, "out": COLD}
	ArcData.overlay = {"items.json": items}
	ArcData.clear_cache()
	assert_false(World.read_arc().is_empty(), "ноль минут")
	items["items"][POT]["embers"] = {"minutes": 5, "out": "no_such"}
	ArcData.overlay = {"items.json": items}
	ArcData.clear_cache()
	assert_false(World.read_arc().is_empty(), "нет такой вещи")
	var errors: Array[String] = []
	Embers._compile_smoke("smoke", "nobody_here,3", "тест", errors)
	Embers._compile_smoke("smoke", "noah", "тест", errors)
	Embers._compile_rekindle("rekindle", "coins", "тест", errors)
	assert_eq(errors.size(), 3)
