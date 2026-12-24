extends GutTest
## Мирный путь к очкам (решение автора 24.12.2026, #562): обошёл свою смерть — угроза, которая уже убивала,
## снова рядом, а Ной спрятался, ушёл или отговорился; разошлись без крови — остановил того, кто уже
## готов был бить. Мир при этом не меняется.

const DANGER: String = "t_danger"
const PLACE: String = "forest_edge"


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Timeline.events.erase(DANGER)
	Catches.interactive = false
	CloseCalls.load_arc([] as Array[String])


## Ной уже умирал: способ и исполнитель.
func _died(way: String, by: String) -> void:
	LoopManager.die("debug", DeathMark.NO_CELL, by)
	World.step()
	TestKit.wait_unfrozen()
	Head.deaths[Head.deaths.size() - 1]["way"] = way
	Head.skill_points = 0


func _danger(when: Array, then: Array, at: int = -1) -> void:
	var errors: Array[String] = []
	Timeline.events[DANGER] = {"id": DANGER, "label": "", "at": at,
			"when": Rules.compile_world_conditions(when if at < 0 else [], DANGER, errors),
			"if": Rules.compile_world_conditions(when if at >= 0 else [], DANGER, errors),
			"then": Rules.compile_effects(then, DANGER, errors), "else_if": [], "else": [] as Array[Dictionary], "lines": [], "once": true}
	CloseCalls.load_arc(errors)
	assert_eq(errors, [] as Array[String])


func _minutes(n: int = 1) -> void:
	for i: int in range(n):
		WorldState.step += Clock.STEPS_PER_MINUTE
		CloseCalls.on_minute(WorldState.step)


func _stand(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path.clear()


func _rect(zone: String) -> Rect2i:
	return Rules.ctx()["zone_rects"][zone]


## Клетка в m метрах к северу от зоны: в расчёте расстояния стен нет.
func _above(zone: String, m: int) -> Vector2i:
	return _rect(zone).position - Vector2i(0, m)


func _person(code: String, cell: Vector2i) -> void:
	WorldState.npcs[code]["x"] = cell.x
	WorldState.npcs[code]["y"] = cell.y
	(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 1


# --- место ---------------------------------------------------------------------------------------


func test_hiding_until_the_danger_is_gone() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE, "!near:yon,noah"], ["die:goblin_blade,kind:goblin"])
	_stand(_rect(PLACE).position)
	_person("yon", _rect(PLACE).position + Vector2i(1, 0))
	_minutes(3)
	assert_eq(int(Head.close_calls["blade|kind:goblin"]["at"]), -1, "опасности ещё нет")
	WorldState.flags["massacre"] = true
	var thoughts: Array[String] = []
	Head.noah_thought.connect(func(kind: String, text: String) -> void: thoughts.append(kind + ": " + text))
	_minutes(3)
	assert_eq(Head.skill_points, 0, "опасность рядом — ещё не обошёл")
	assert_gt(int(Head.close_calls["blade|kind:goblin"]["at"]), 0)
	WorldState.flags["massacre"] = false
	_minutes(CloseCalls.CLEAR_MINUTES)
	assert_eq(Head.skill_points, 1, "опасность ушла, Ной цел")
	assert_eq(Head.survived, ["blade|kind:goblin"] as Array[String])
	assert_has(thoughts, "point: " + str(ArcData.stress_data()["dodge_thought"]))
	WorldState.flags["massacre"] = true
	_minutes(3)
	WorldState.flags["massacre"] = false
	_minutes(5)
	assert_eq(Head.skill_points, 1, "каждая угроза — один раз за арку")


func test_turning_back_in_time() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
	WorldState.flags["massacre"] = true
	_stand(_above(PLACE, CloseCalls.NEAR))
	_minutes()
	_stand(_above(PLACE, CloseCalls.FAR))
	_minutes(5)
	assert_eq(Head.skill_points, 0, "ещё не ушёл")
	_stand(_above(PLACE, CloseCalls.FAR + 1))
	_minutes(CloseCalls.CLEAR_MINUTES)
	assert_eq(Head.skill_points, 1, "подошёл, понял и ушёл")


## Беда пришла, а Ной ушёл заранее: был там за час до неё. Кто был там давно — не ушёл, а просто не был.
func test_leaving_before_it_comes() -> void:
	for hours: int in [1, 7]:
		TestKit.reset()
		_died("blade", "kind:goblin")
		_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
		_stand(_rect(PLACE).position)
		_minutes()
		_stand(_above(PLACE, CloseCalls.FAR + 20))
		_minutes(hours * 60)
		assert_eq(Head.skill_points, 0, "ничего ещё не случилось")
		WorldState.flags["massacre"] = true
		_minutes(3)
		WorldState.flags["massacre"] = false
		_minutes(CloseCalls.CLEAR_MINUTES)
		assert_eq(Head.skill_points, 1 if hours == 1 else 0, "ушёл за %d ч" % hours)
		assert_eq(Head.close_calls, {}, "отметок не осталось, %d ч" % hours)


## Донос приходит сам. Прошёл час той смерти, доносчик молчит, Ной с ним говорил — отговорился.
func test_the_informer_kept_quiet() -> void:
	for case: String in ["talked", "silent", "reported"]:
		TestKit.reset()
		_died("noose", "horst")
		Head.deaths[0]["chain"] = [["reported", "yon"], ["caught", "horst"]]
		Head.deaths[0]["step"] = WorldState.step + 5 * Clock.STEPS_PER_MINUTE
		if case != "silent":
			Rescues.note_acted("yon")
		if case == "reported":
			FacesState.of().reports["yon"] = "done"
		var margin: int = Rescues.margin_steps() / Clock.STEPS_PER_MINUTE
		_minutes(4 + margin)
		assert_eq(Head.skill_points, 0, "час той смерти ещё не прошёл")
		_minutes(2)
		assert_eq(Head.skill_points, 1 if case == "talked" else 0, case)


## Главное против накрутки: просто не ходить туда, где умер, очка не даёт.
func test_staying_away_gives_nothing() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
	_stand(_above(PLACE, CloseCalls.NEAR + 1))
	WorldState.flags["massacre"] = true
	_minutes(10)
	WorldState.flags["massacre"] = false
	_minutes(5)
	assert_eq(Head.skill_points, 0)


func test_only_what_already_killed_counts() -> void:
	_died("blade", "sivy")
	_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
	WorldState.flags["massacre"] = true
	_stand(_above(PLACE, 1))
	_minutes(3)
	WorldState.flags["massacre"] = false
	_minutes(5)
	assert_eq(Head.skill_points, 0, "гоблин Ноя не убивал")


func test_a_wound_spoils_it() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
	WorldState.flags["massacre"] = true
	_stand(_above(PLACE, 1))
	_minutes(2)
	WorldState.noah_wounds += 1
	WorldState.flags["massacre"] = false
	_minutes(5)
	assert_eq(Head.skill_points, 0, "зацепило — не обошёл")


func test_sitting_it_out() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE, "!near:yon,noah"], ["die:goblin_blade,kind:goblin"])
	WorldState.flags["massacre"] = true
	_stand(_rect(PLACE).position)
	_person("yon", _rect(PLACE).position + Vector2i(1, 0))
	_minutes(CloseCalls.HOLD_MINUTES)
	assert_eq(Head.skill_points, 0)
	_minutes()
	assert_eq(Head.skill_points, 1, "пересидел, хоть опасность и не ушла")


## Событие со временем: место опасно незадолго до него; бой, который оно начинает, — тоже угроза.
func test_an_ambush_at_a_fixed_time() -> void:
	var kind: String = CloseCalls.strikes(Rules.compile_effects(["start_combat:goblin_ravine"], "", [] as Array[String]))["foes"][0]
	_died("blade", kind)
	WorldState.step -= WorldState.step % Clock.STEPS_PER_MINUTE
	var at: int = WorldState.step + (CloseCalls.LEAD_MINUTES + 2) * Clock.STEPS_PER_MINUTE
	_danger(["at:noah," + PLACE], ["start_combat:goblin_ravine"], at)
	_stand(_above(PLACE, 2))
	_minutes()
	assert_eq(int(Head.close_calls["blade|" + kind]["at"]), -1, "ещё рано")
	_minutes(CloseCalls.LEAD_MINUTES)
	assert_gt(int(Head.close_calls["blade|" + kind]["at"]), 0)
	_minutes(1 + CloseCalls.CLEAR_MINUTES)
	assert_eq(Head.skill_points, 1, "час прошёл, а Ноя там не было")


## Спит в другом месте, пока беда приходит и уходит: очко — когда проснётся.
func test_sleeping_through_it() -> void:
	_died("blade", "kind:goblin")
	_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
	_stand(_rect(PLACE).position)
	_minutes()
	_stand(_above(PLACE, CloseCalls.FAR + 20))
	WorldState.noah_sleep = "bed"
	assert_true(Body.asleep())
	WorldState.flags["massacre"] = true
	_minutes(10)
	WorldState.flags["massacre"] = false
	_minutes(10)
	assert_eq(Head.skill_points, 0)
	WorldState.noah_sleep = ""
	_minutes()
	assert_eq(Head.skill_points, 1)


## Беда и кончает арку: доживший до конца целым её обошёл, а предел стресса — не победа.
func test_the_arc_ends_with_the_danger() -> void:
	for limit: bool in [false, true]:
		TestKit.reset()
		_died("blade", "kind:goblin")
		_danger(["flag:massacre", "at:noah," + PLACE], ["die:goblin_blade,kind:goblin"])
		_stand(_above(PLACE, 1))
		WorldState.flags["massacre"] = true
		_minutes()
		LoopManager.arc_end(Outcomes.worst_outcome(), limit)
		assert_eq(Head.skill_points, 0 if limit else 1)


# --- ловец ----------------------------------------------------------------------------------------


func _by_sivy_tent() -> Vector2i:
	var cell: Vector2i = _rect("sivy_tent").position
	_stand(cell)
	_person("sivy", cell + Vector2i(2, 0))
	WorldState.noah_dir = Rules.dir_towards(cell, cell + Vector2i(2, 0))
	WorldState.npcs["sivy"]["dir"] = 2
	return cell


func test_slipping_past_the_one_who_killed() -> void:
	_died("beating", "sivy")
	_by_sivy_tent()
	assert_eq(CloseCalls.threat("beating", "sivy", CloseCalls.NEAR, WorldState.step), CloseCalls.KNOWN)
	_minutes(2)
	_person("sivy", Vector2i(_rect("sivy_tent").position) + Vector2i(CloseCalls.FAR + 5, 0))
	_minutes(CloseCalls.CLEAR_MINUTES)
	assert_eq(Head.skill_points, 1)
	assert_true(Head.survived.has("beating|sivy"))
	Growth.survived("sivy", "combat")
	assert_eq(Head.skill_points, 1, "обошёл или пережил — очко за угрозу одно")


func test_an_ordinary_meeting_is_no_threat() -> void:
	_died("beating", "sivy")
	var fire: Vector2i = _rect("campfire").position
	_person("sivy", fire)
	_stand(Perception.nearest_allowed(fire + Vector2i(1, 0)))
	assert_lte(Grid.metres(WorldState.noah_cell(), fire), CloseCalls.NEAR)
	assert_eq(CloseCalls.threat("beating", "sivy", CloseCalls.NEAR, WorldState.step), 0, "где можно быть — он не страшен")


## Изгоя ведёт на петлю поимка кем угодно: прошёл мимо дозорного — обошёл ту самую петлю.
func test_any_catcher_leads_to_the_same_noose() -> void:
	_died("noose", "horst")
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "left" if code != "yon" else ""
	var cell: Vector2i = Vector2i.ZERO
	for zone: Variant in Perception.zone_access_data:
		_stand(_rect(str(zone)).position)
		if Perception.noah_access()["access"] != "allowed":
			cell = WorldState.noah_cell()
			break
	assert_ne(cell, Vector2i.ZERO, "есть место, где за это ловят")
	_person("yon", cell + Vector2i(1, 0))
	WorldState.noah_dir = Rules.dir_towards(cell, cell + Vector2i(1, 0))
	assert_eq(CloseCalls.threat("noose", "horst", CloseCalls.NEAR, WorldState.step), 0, "Йон только бьёт")
	WorldState.flags["outcast"] = true
	assert_eq(CloseCalls.threat("noose", "horst", CloseCalls.NEAR, WorldState.step), CloseCalls.KNOWN)
	_caught_by_yon(0)
	Catches.answer("promise", WorldState.step)
	assert_eq(Head.survived, ["noose|horst"] as Array[String], "и откупиться от петли — обойти её")
	assert_eq(Head.skill_points, 2)


func test_getting_caught_is_not_dodging() -> void:
	_died("beating", "sivy")
	_by_sivy_tent()
	_minutes()
	WorldState.observations.append([WorldState.step, "yon", "caught:zone:sivy_tent"])
	_person("sivy", Vector2i(_rect("sivy_tent").position) + Vector2i(CloseCalls.FAR + 5, 0))
	_minutes(5)
	assert_eq(Head.skill_points, 0)


func test_a_threat_noah_never_noticed() -> void:
	_died("beating", "sivy")
	_by_sivy_tent()
	WorldState.noah_dir = (WorldState.noah_dir + 4) % 8  # спиной к нему
	_minutes(2)
	assert_false(Head.close_calls.is_empty())
	assert_false(bool(Head.close_calls["beating|sivy"]["seen"]))
	_person("sivy", Vector2i(_rect("sivy_tent").position) + Vector2i(CloseCalls.FAR + 5, 0))
	_minutes(5)
	assert_eq(Head.skill_points, 0, "не знал, что он рядом, — не обошёл")


# --- без крови ------------------------------------------------------------------------------------


func _caught_by_yon(times_before: int) -> void:
	Catches.interactive = true
	WorldState.npcs["yon"]["catches"] = times_before
	WorldState.catch_offer = {"by": "yon", "what": "zone:sivy_tent"}


func test_a_promise_instead_of_a_beating() -> void:
	_caught_by_yon(1)
	Catches.answer("promise", WorldState.step)
	assert_eq(Head.skill_points, 1, "второй раз Йон бьёт до раны — а Ной отговорился")
	assert_eq(Head.fought, ["yon"] as Array[String])
	Growth.fought(["yon"] as Array[String])
	assert_eq(Head.skill_points, 1, "с этим человеком уже разобрался — бой очка не добавит")


func test_a_slap_is_not_a_threat() -> void:
	_caught_by_yon(0)
	Catches.answer("promise", WorldState.step)
	assert_eq(Head.skill_points, 0, "первый раз — только подзатыльник")


func test_taking_the_punishment_gives_nothing() -> void:
	_caught_by_yon(1)
	Catches.answer("refuse", WorldState.step)
	assert_eq(Head.skill_points, 0)


func test_paying_the_one_who_comes_to_beat() -> void:
	WorldState.items["pockets"] = ["wine_jug"]
	WorldState.set_npc_state("yon", "debt", 1)
	WorldState.npcs["yon"]["debt_until"] = WorldState.step + 100
	Catches.pay("yon")
	assert_eq(Head.skill_points, 0, "отдал в срок — никто не грозил")
	WorldState.items["pockets"] = ["wine_jug"]
	WorldState.set_npc_state("yon", "debt", 1)
	WorldState.npcs["yon"]["debt_until"] = -1
	Catches.pay("yon")
	assert_eq(Head.skill_points, 1, "уже шёл бить — откупился")


## Кто убивал Ноя и бьёт снова: остановил — и с человеком разобрался, и угрозу обошёл, как после боя.
func test_talking_down_the_killer() -> void:
	_died("beating", "yon")
	_caught_by_yon(1)
	Catches.answer("promise", WorldState.step)
	assert_eq(Head.skill_points, 2)
	assert_eq(Head.survived, ["beating|yon"] as Array[String])


func test_the_word_peace() -> void:
	var errors: Array[String] = []
	Rules.apply(Rules.compile_effects(["peace:shchuka"], "", errors))
	assert_eq(Head.skill_points, 1)
	assert_true(errors.is_empty())
	Rules.compile_effects(["peace:nobody"], "", errors)
	assert_eq(errors.size(), 1)


## next_punishment обещает ровно то, что потом делает punish: раны будут или нет.
func test_next_punishment_tells_the_truth() -> void:
	for code: String in ["yon", "sivy", "laska", "shchuka", "patrol_1"]:
		for caught: int in range(4):
			for outcast: bool in [false, true]:
				for pocket: Array in [[], ["wine_jug"], ["note"]]:
					TestKit.reset()
					WorldState.npcs[code]["catches"] = caught
					WorldState.flags["outcast"] = outcast
					WorldState.items["pockets"] = pocket
					var hurts: bool = CloseCalls.harms(Catches.next_punishment(code, 1))
					var before: int = WorldState.noah_wounds
					Catches.punish(code)
					assert_eq(hurts, WorldState.noah_wounds > before or DeathMark.pending(),
							"%s, поймал раз: %d, изгой: %s, в кармане %s" % [code, caught, outcast, pocket])
					DeathMark.clear()


# --- жизнь и сохранение ------------------------------------------------------------------------------


func test_a_new_life_starts_clean_and_a_save_remembers() -> void:
	_died("beating", "sivy")
	_by_sivy_tent()
	_minutes()
	var kept: Dictionary = Head.close_calls.duplicate(true)
	assert_false(kept.is_empty())
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.close_calls, kept)
	TestKit.die()
	assert_true(Head.close_calls.is_empty(), "что было рядом, осталось в той жизни")


func test_the_world_does_not_change() -> void:
	_died("beating", "sivy")
	_by_sivy_tent()
	var before: String = JSON.stringify(WorldState.snapshot())
	CloseCalls.on_minute(WorldState.step)
	assert_eq(JSON.stringify(WorldState.snapshot()), before)
