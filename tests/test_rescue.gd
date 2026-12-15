extends GutTest
## Спасение по миру (каркас, раздел 17; #141): смерть, которую Ной видел в прошлой жизни, человек в этой
## жизни пережил с запасом, и Ной был связан с ним или с его убийцей (журнал Отклика).


func before_each() -> void:
	TestKit.reset()


func _someone() -> String:
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) == "":
			return who
	return ""


func test_noah_sees_death_and_body_head_remembers() -> void:
	var who: String = _someone()
	assert_ne(who, "")
	var n: Dictionary = WorldState.npcs[who]
	var cell: Vector2i = WorldState.noah_cell()
	n["x"] = cell.x
	n["y"] = cell.y
	n["out"] = "dead"
	var s: int = WorldState.step
	World.step()
	assert_eq(int(WorldState.dead_at[who]["step"]), s + 1, "шаг смерти — в мире")
	assert_true(Head.saw_death_of(who, s + 1), "Ной видел тело — голова помнит")
	TestKit.die()
	assert_true(WorldState.dead_at.is_empty(), "мир откатился")
	assert_true(Head.saw_death_of(who, s + 1), "голова — нет")
	assert_eq(str(WorldState.npcs[who]["out"]), "")


func test_unseen_death_is_not_remembered() -> void:
	var who: String = _someone()
	var n: Dictionary = WorldState.npcs[who]
	n["x"] = 0
	n["y"] = 0
	n["out"] = "dead"
	World.step()
	assert_true(WorldState.dead_at.has(who))
	assert_true(Head.deaths_seen.is_empty())


func test_rescue_needs_margin_and_connection_once_per_arc() -> void:
	var who: String = _someone()
	var at: int = WorldState.step + 2 * Clock.STEPS_PER_MINUTE
	Head.note_death_seen(who, at, "")
	Head.stress = 5
	var r: int = int(ArcData.stress_data()["relief"]["rescue"])
	TestKit.steps(at - WorldState.step + Rescues.margin_steps() + Clock.STEPS_PER_MINUTE)
	assert_eq(Head.stress, 5, "Ной с ним не был связан — не спасение")
	assert_true(Head.rescued.is_empty())
	Rescues.note_acted(who)
	assert_true(Rescues.acted_on(who), "журнал Отклика: Ной действовал на него")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(Head.rescued, ["%s:%d" % [who, at]] as Array[String])
	assert_eq(Head.stress, 5 - r)
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(Head.stress, 5 - r, "одно спасение — раз за арку")


func test_too_early_is_not_a_rescue_and_killer_counts() -> void:
	var codes: Array[String] = []
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) == "":
			codes.append(who)
	assert_gte(codes.size(), 2)
	var victim: String = codes[0]
	var killer: String = codes[1]
	var at: int = WorldState.step + Clock.STEPS_PER_MINUTE
	Head.note_death_seen(victim, at, killer)
	Head.stress = 5
	Rescues.note_acted(killer)
	TestKit.steps(at - WorldState.step + Clock.STEPS_PER_MINUTE)
	assert_true(Head.rescued.is_empty(), "запаса ещё нет")
	TestKit.steps(Rescues.margin_steps())
	assert_eq(Head.rescued.size(), 1, "связан с убийцей — тоже засчитано")


func test_seen_deaths_survive_save_and_reset_by_new_arc() -> void:
	var who: String = _someone()
	Head.note_death_seen(who, 100, "noah")
	Head.rescued.append("%s:100" % who)
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_true(Head.saw_death_of(who, 100))
	assert_eq(str(Head.deaths_seen[0]["by"]), "noah")
	assert_eq(Head.rescued.size(), 1)
	Head.archive_arc(0)
	assert_true(Head.deaths_seen.is_empty())
	assert_true(Head.rescued.is_empty())
