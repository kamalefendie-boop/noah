extends GutTest
## Отыгрыш автора 23.12.2026, часть 2 (#506): окрик перед поимкой, «застали над телом», причина словами.


func before_each() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp1")  # утро вторника
	WorldState.step = Clock.time_to_step(2, 17, 30)
	WorldState.errand = {}
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		# Спят на своих местах: «ушли» кончило бы арку.
		(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 0
		Schedules.entries[code] = none.duplicate()


func after_each() -> void:
	WorldState.catch_offer = {}


func _put(code: String, cell: Vector2i, target: Vector2i) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = Rules.dir_towards(cell, target)
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1


func _noah(cell: Vector2i) -> void:
	WorldState.path.clear()
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _marks(prefix: String) -> int:
	return WorldState.observations.filter(func(o: Array) -> bool: return str(o[2]).begins_with(prefix)).size()


func test_first_time_is_a_shout_and_time_to_leave() -> void:
	var inside: Vector2i = Vector2i(57, 83)
	_noah(inside)
	_put("horst", Vector2i(59, 83), inside)
	var heard: Array[String] = []
	var ear: Callable = func(who: String, text: String) -> void: heard.append("%s: %s" % [who, text])
	Perception.overheard.connect(ear)
	TestKit.steps(3 * Clock.STEPS_PER_MINUTE)
	Perception.overheard.disconnect(ear)
	assert_eq(_marks("warned:zone:captain_tent"), 1)
	assert_eq(_marks("caught:"), 0)
	assert_eq(heard.size(), 1, "окрик слышен: %s" % [heard])
	_noah(Vector2i(61, 85))
	TestKit.steps(12 * Clock.STEPS_PER_MINUTE)
	assert_eq(_marks("caught:"), 0, "ушёл — не поймали")
	_noah(inside)
	WorldState.npcs["horst"]["dir"] = Rules.dir_towards(Vector2i(59, 83), inside)
	var deaths: int = Head.deaths.size()
	TestKit.steps(3 * Clock.STEPS_PER_MINUTE)
	assert_true(_marks("caught:zone:captain_tent") == 1 or Head.deaths.size() > deaths, "вернулся — поймали")


func test_staying_after_the_shout_is_a_catch() -> void:
	var inside: Vector2i = Vector2i(57, 83)
	_noah(inside)
	_put("laska", Vector2i(59, 83), inside)
	Catches.interactive = false
	TestKit.steps(12 * Clock.STEPS_PER_MINUTE)
	assert_eq(_marks("warned:zone:captain_tent"), 1)
	assert_eq(_marks("caught:zone:captain_tent"), 1)


func test_found_over_the_body_is_the_killer() -> void:
	var body: Vector2i = Vector2i(66, 86)
	_noah(Vector2i(66, 87))
	_put("veronika", body, Vector2i(66, 80))
	(WorldState.npcs["veronika"]["states"] as Dictionary)["awake"] = 0
	Rules.apply(Rules.compile_effects(["kill:veronika"], "тест", [] as Array[String]))
	assert_eq((WorldState.murders[0] as Dictionary)["witnesses"], [], "самого удара никто не видел")
	_put("lia", Vector2i(68, 84), body)
	_put("horst", Vector2i(60, 84), Vector2i(50, 84))
	_put("yon", Vector2i(70, 82), Vector2i(80, 82))
	var heard: Array[String] = []
	var ear: Callable = func(who: String, _text: String) -> void: heard.append(who)
	Perception.overheard.connect(ear)
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	Perception.overheard.disconnect(ear)
	var rec: Dictionary = WorldState.murders[0]
	assert_true(rec["found"])
	assert_eq(rec["witnesses"], ["lia"], "застала Ноя над телом")
	assert_true(heard.has("lia"), "крик слышен")
	assert_false((WorldState.npcs["yon"]["goto"] as Array).is_empty(), "на крик сбегаются")
	var deaths: int = Head.deaths.size()
	for i: int in 30:
		TestKit.steps(Clock.STEPS_PER_MINUTE)
		if Head.deaths.size() > deaths:
			break
	assert_eq(Head.deaths.size(), deaths + 1, "доложила главному — расплата")
	assert_string_contains(DeathChain.how(Head.deaths[-1]), "Лия")


func test_away_from_the_body_nobody_blames_noah() -> void:
	var body: Vector2i = Vector2i(66, 86)
	_noah(Vector2i(66, 87))
	_put("veronika", body, Vector2i(66, 80))
	(WorldState.npcs["veronika"]["states"] as Dictionary)["awake"] = 0
	Rules.apply(Rules.compile_effects(["kill:veronika"], "тест", [] as Array[String]))
	_noah(Vector2i(74, 92))
	_put("lia", Vector2i(68, 84), body)
	TestKit.steps(2 * Clock.STEPS_PER_MINUTE)
	assert_true((WorldState.murders[0] as Dictionary)["found"])
	assert_eq((WorldState.murders[0] as Dictionary)["witnesses"], [])


func test_reason_in_words() -> void:
	assert_eq(DeathChain.reason("zone:captain_tent"), "в шатре капитана")
	assert_string_contains(DeathChain.reason("action:take_wine"), "за делом: ")
	assert_eq(DeathChain.reason(""), "")
	assert_eq(DeathChain.how({"chain": [["caught", "sivy", "zone:captain_tent"]]}), "Сивый поймал в шатре капитана. ")
	assert_eq(DeathChain.how({"chain": [["caught", "sivy"]]}), "Сивый поймал. ", "старая запись без места читается")
	assert_eq(DeathChain.how({}), "")
