extends GutTest
## Данные только тестовой арки. Подмена действует до следующей загрузки боя.

const FILE: String = "combats/lesson.json"
const GUARD: String = "lesson_ally"
const FOE: String = "lesson_raider"

var _lesson: Dictionary


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	_lesson = ArcData.load_json(FILE).duplicate(true)
	WorldState.noah_x = 20
	WorldState.noah_y = 23
	WorldState.noah_heading = 4
	WorldState.noah_dir = 4


func after_each() -> void:
	Combat.showing = false
	Combat.no_quiet = false
	Combat.show_events.clear()
	Combat.show_from.clear()
	ArcData.overlay = {}
	ArcData.clear_cache()
	TestKit.reset()


func _load_lesson() -> Array[String]:
	ArcData.overlay[FILE] = _lesson
	ArcData.clear_cache()
	var errors: Array[String] = []
	Combat.load_arc(errors)
	return errors


func _start(guard: String = GUARD) -> Dictionary:
	if guard != "":
		_lesson["noah_guard"] = guard
	assert_eq(_load_lesson(), [] as Array[String])
	Combat.start("lesson")
	return WorldState.combat


func _expect_death(c: Dictionary) -> void:
	CombatStrikes.strike(c, FOE, Combat.NOAH)
	assert_true(LoopManager.has_pending_death())
	assert_eq(WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX)
	assert_true(Combat.active(c, FOE))


func test_guard_intercepts_lethal_hit_and_shows_the_counter() -> void:
	var c: Dictionary = _start()
	c["units"][FOE]["poison_hours"] = 1
	c["units"][FOE]["wounds_max"] = 3
	Combat._show_begin(c)
	CombatStrikes.strike(c, FOE, Combat.NOAH)
	Combat.showing = false
	assert_false(LoopManager.has_pending_death())
	assert_eq(WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX - 1)
	assert_eq(WorldState.noah_poison, 0)
	assert_eq(c["units"][FOE]["out"], "dead")
	assert_eq(c["units"][FOE]["hurt_by"], GUARD)
	var counter: bool = false
	var message: bool = false
	for event: Dictionary in Combat.show_events:
		if event["who"] == GUARD:
			if event["k"] == "hit" and event["target"] == FOE:
				counter = true
			if event["k"] == "say" and event["word"] != "" and event["text"] != "":
				message = true
	assert_true(counter, "страж бьёт нападавшего в том же показе")
	assert_true(message, "строка ленты и слово над стражем")


func test_nonlethal_hit_then_lethal_hit_from_the_side() -> void:
	var c: Dictionary = _start()
	WorldState.noah_heading = 6
	CombatStrikes.strike(c, FOE, Combat.NOAH)
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES)
	assert_true(Combat.active(c, FOE))
	CombatStrikes.strike(c, FOE, Combat.NOAH)
	assert_eq(WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX - 1)
	assert_false(Combat.active(c, FOE))
	assert_false(LoopManager.has_pending_death())


func test_camp_person_can_guard_and_survives_save_roundtrip() -> void:
	_lesson["ours"] = ["yon"]
	var c: Dictionary = _start("yon")
	var fp: String = Combat.fingerprint()
	var saved: Dictionary = WorldState.snapshot()
	c.erase("noah_guard")
	assert_ne(Combat.fingerprint(), fp)
	WorldState.restore(JSON.parse_string(JSON.stringify(saved)))
	assert_eq(Combat.fingerprint(), fp)
	CombatStrikes.strike(WorldState.combat, FOE, Combat.NOAH)
	assert_eq(WorldState.combat["units"][FOE]["hurt_by"], "yon")
	assert_false(LoopManager.has_pending_death())


func test_interception_in_turn_queue_finishes_battle_without_restart() -> void:
	# Оставляем только исход боя, без отдельной раны из последствий урока.
	_lesson["on_win"] = []
	_lesson["units"][0]["dir"] = 4
	_lesson["units"][1]["cell"] = [25, 23]
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	var lives: int = Head.total_lives
	var c: Dictionary = _start()
	Combat.place_unit(c, FOE, CombatGrid.noah(c) + Vector2i.RIGHT)
	assert_true(Combat.is_noah_turn())
	assert_eq(c["units"][FOE]["plan"]["target"], Combat.NOAH)
	WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX - Combat.WOUND_HALVES  # в конце хода Ной обернётся (#678): удар в грудь смертелен раненому
	World.submit("cend")
	World.step()
	assert_true(CombatDodge.is_asking(), "и под защитой удар ждёт ответа (#651)")
	World.submit("cdodge:no")
	World.step()
	assert_eq(Head.total_lives, lives)
	assert_eq(WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX - 1)
	assert_eq(c["units"][FOE]["out"], "dead")
	assert_false(Combat.is_active())


func test_out_guard_does_not_intercept() -> void:
	var c: Dictionary = _start()
	c["units"][GUARD]["out"] = "dead"
	_expect_death(c)


func test_down_guard_does_not_intercept() -> void:
	var c: Dictionary = _start()
	c["units"][GUARD]["down"] = 1
	_expect_death(c)


func test_absent_camp_person_does_not_intercept() -> void:
	_lesson["ours"] = ["yon"]
	WorldState.npcs["yon"]["out"] = "gone"
	_expect_death(_start("yon"))


func test_ordinary_fight_keeps_old_state_and_death() -> void:
	var c: Dictionary = _start("")
	assert_false(c.has("noah_guard"))
	assert_false(Combat.normalize(c).has("noah_guard"))
	_expect_death(c)


func test_guard_must_be_an_ally_listed_in_this_fight() -> void:
	for invalid: Variant in [FOE, "yon", Combat.NOAH, "unknown", "", 42]:
		_lesson["noah_guard"] = invalid
		var errors: Array[String] = _load_lesson()
		assert_string_contains(" ".join(errors), "noah_guard", str(invalid))
