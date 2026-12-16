extends GutTest
## Серая арка под каркас 14 декабря (#129). Проверяется наполнение арки игры (data/arcs.json;
## содержание серой арки автору не пересказывать): смерть — способ и исполнитель, учителя — люди,
## угрозы по состоянию мира, резня убивает только того, кого находит.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	RunState.simulating = false
	TestKit.reset()


func _step_at(text: String) -> int:
	return Clock.parse_time(text)


## Дойти до времени, ничего не делая. Возвращает false, если Ной умер или арка кончилась раньше.
func _advance_to(text: String) -> bool:
	var target: int = _step_at(text)
	var deaths: int = Head.deaths.size()
	while WorldState.step < target:
		World.step()
		if Head.deaths.size() != deaths or WorldState.arc_outcome != "":
			return false
	return true


func _put_noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _zone_cell(zone: String) -> Vector2i:
	var r: Array = ArcData.zones()[zone]["rect"]
	return Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2)


func test_every_cause_has_a_way() -> void:
	var causes: Dictionary = ArcData.load_json("deaths.json")["causes"]
	for id: Variant in causes:
		if str(id) == "breakdown":
			continue
		assert_true((causes[id] as Dictionary).has("way"), "у причины %s есть способ" % id)


func test_teachers_are_people_not_facts() -> void:
	var skills: Dictionary = ArcData.load_json("skills.json")["skills"]
	for id: Variant in skills:
		var s: Dictionary = skills[id]
		for r: Variant in s.get("requires", []):
			assert_false(str(r).begins_with("fact:"), "%s: учитель не факт" % id)
	assert_eq(str((skills["cooking"] as Dictionary).get("teacher", "")) != "", true)
	assert_eq(str((skills["herbs_wounds"] as Dictionary).get("teacher", "")) != "", true)


## В данных нет смертей по часам: событие со временем никого не убивает, кроме кризиса
## (набег находит Ноя только в лагере, остальное — угрозы по состоянию мира).
func test_no_deaths_by_the_clock() -> void:
	for e: Variant in ArcData.load_json("events.json")["events"]:
		var ev: Dictionary = e
		if not ev.has("at") or bool(ev.get("crisis", false)):
			continue
		var text: String = JSON.stringify([ev.get("then", []), ev.get("else", []), ev.get("else_if", [])])
		assert_false(text.contains("die:"), "событие %s по часам никого не убивает" % ev["id"])


func test_hidden_noah_outlives_the_raid() -> void:
	TestKit.start_at("rp5")
	WorldState.flags["raid_called"] = true
	_put_noah(_zone_cell("woodpile"))
	var deaths: int = Head.deaths.size()
	while WorldState.arc_outcome == "" and Head.deaths.size() == deaths:
		World.step()
		if WorldState.arc_outcome == "" and Head.deaths.size() == deaths:
			_put_noah(_zone_cell("woodpile"))
	assert_eq(Head.deaths.size(), deaths, "в укрытии набег Ноя не нашёл")
	assert_eq(WorldState.arc_outcome, "alone")


func test_the_raid_kills_noah_in_the_open() -> void:
	TestKit.start_at("rp5")
	WorldState.flags["raid_called"] = true
	var deaths: int = Head.deaths.size()
	while WorldState.arc_outcome == "" and Head.deaths.size() == deaths:
		_put_noah(_zone_cell("kitchen_tent"))
		World.step()
	assert_eq(Head.deaths.size(), deaths + 1)
	var d: Dictionary = Head.deaths[Head.deaths.size() - 1]
	assert_eq(str(d["cause"]), "massacre")
	assert_eq(Head.death_by_of(d), "kind:goblin")


func test_the_night_forest_kills_only_after_the_goblins_gather() -> void:
	TestKit.start_at("rp5")
	_put_noah(_zone_cell("kitchen_tent"))
	assert_true(_advance_to("d3 00:20"), "до леса Ной дожил")
	_put_noah(_zone_cell("forest_edge"))
	var deaths: int = Head.deaths.size()
	for i: int in 8 * 5:
		World.step()
	assert_eq(Head.deaths.size(), deaths, "до сбора гоблинов опушка не убивает")
	for i: int in 8 * 20:
		if Head.deaths.size() != deaths:
			break
		_put_noah(_zone_cell("forest_edge"))
		World.step()
	assert_eq(Head.deaths.size(), deaths + 1)
	assert_eq(str(Head.deaths[Head.deaths.size() - 1]["cause"]), "goblin_band")
