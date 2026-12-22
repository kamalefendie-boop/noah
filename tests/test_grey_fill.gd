extends GutTest
## Наполнение серой арки под системы (#483). Содержание автору не пересказывать: здесь — только то,
## что ветки живут от мира (кто что видел и сделал), а Драматург собирает дни.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func _advance_to(text: String) -> void:
	var target: int = Clock.parse_time(text)
	while WorldState.step < target and Head.deaths.is_empty() and WorldState.arc_outcome == "":
		World.step()


func _put_noah(zone: String) -> void:
	var cell: Vector2i = Schedules.spots[zone][0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func test_free_days_are_full_and_the_last_night_is_the_spine() -> void:
	_advance_to("d2 06:32")
	var by_day: Dictionary = {}
	for entry: Variant in DramaState.of().drama["plan"]:
		var day: int = int((entry as Array)[0]) / Clock.STEPS_PER_DAY + 1
		by_day[day] = int(by_day.get(day, 0)) + 1
	assert_gte(int(by_day.get(2, 0)), 14, "вторник полон")
	assert_gte(int(by_day.get(3, 0)), 8, "среда полна")
	assert_false(by_day.has(4), "ночь развязки Драматург не трогает")


func test_every_named_person_has_a_character() -> void:
	for code: String in ArcData.npc_codes():
		if str((ArcData.npcs()[code] as Dictionary).get("nameless", "")) != "":
			continue
		assert_false(Faces.traits_of(code).is_empty(), "%s: есть черты" % code)
		assert_false((ArcData.npcs()[code] as Dictionary).get("relations", {}).is_empty(), "%s: есть отношения к другим" % code)


func test_theft_is_known_to_who_saw_it() -> void:
	_advance_to("d3 13:00")
	# Идёт к ней — и смотрит на неё.
	WorldState.noah_x = 65
	WorldState.noah_y = 92
	_advance_to("d3 13:04")
	World.submit("move:65,94")
	_advance_to("d3 13:07")
	assert_true(bool(WorldState.flags.get("teeth_gone", false)))
	assert_true(Head.facts.has("veronika_took_teeth"), "Ной стоял рядом — видел")
	assert_true(Gossip.knows_of("noah", "veronika", "theft"))


func test_the_owner_blames_whoever_he_knows() -> void:
	_advance_to("d3 14:40")
	assert_true(bool(WorldState.flags.get("teeth_gone", false)))
	var saved: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	_advance_to("d3 14:46")
	assert_false(bool(WorldState.flags.get("teeth_solved", false)), "никто не видел — виновного нет")
	WorldState.restore(saved)
	Gossip._remember("yon", "veronika", "theft")
	_advance_to("d3 14:46")
	assert_true(bool(WorldState.flags.get("teeth_solved", false)), "до него дошёл слух — знает")
	assert_lt(Relations.value("yon", "veronika", "trust"), 0)
	WorldState.restore(saved)
	_put_noah("kitchen_tent")
	FacesState.of().knows_noah["yon"] = ["theft"]
	var wounds: int = WorldState.noah_wounds
	_advance_to("d3 14:46")
	assert_gt(WorldState.noah_wounds, wounds, "вор известен — думает на Ноя")


func test_new_talks_open_and_close() -> void:
	_advance_to("d2 12:00")
	for who: String in ["lia", "pia", "matilda", "veronika"]:
		assert_false(Dialogues.talks_with(who, false).is_empty(), "с %s можно поговорить" % who)
