extends GutTest
## Отношения, шаг 1 (#125): доверие и страх к Ною и между людьми, поступок сдвигает шкалы того, кто
## видел, по его чертам; что человек знает о Ное; условия и последствия trust:, fear:, seen:.


func before_each() -> void:
	TestKit.reset()


func _cond(text: String) -> bool:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String])
	return Rules.check(c)


func _away(who: String) -> void:
	WorldState.npcs[who]["x"] = 0
	WorldState.npcs[who]["y"] = 0


func test_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


func test_seen_act_shifts_by_observer_traits() -> void:
	for who: String in ArcData.npc_codes():
		_away(who)
	Relations.act("idle", "", ["yon", "sivy"])
	assert_eq(Relations.value("sivy", "noah", "trust"), -1, "видел безделье — не доверяет")
	assert_eq(Relations.value("yon", "noah", "trust"), -2, "Йона злит лень — вдвое")
	assert_true(Relations.knows("yon", "idle"))
	assert_false(Relations.knows("agnes", "idle"), "не видела — не знает")
	assert_true(_cond("trust:yon<=-2"))
	assert_true(_cond("seen:yon.idle"))


func test_victim_and_fear() -> void:
	Relations.act("threat", "sivy", ["sivy"])
	assert_eq(Relations.value("sivy", "noah", "fear"), 1)
	assert_true(_cond("fear:sivy>=1"))
	Relations.act("closeness", "agnes", ["agnes"])
	assert_eq(Relations.value("agnes", "noah", "trust"), 1)
	assert_eq(Relations.words("agnes"), "Ко мне по-доброму.")


func test_limits_and_effects_between_people() -> void:
	Rules.apply(Rules.compile_effects(["trust:sivy.yon-5", "fear:yon+9"], "тест", [] as Array[String]))
	assert_eq(Relations.value("sivy", "yon", "trust"), -3, "предел снизу")
	assert_eq(Relations.value("yon", "noah", "fear"), 3, "предел сверху")
	assert_true(_cond("trust:sivy.yon==-3"))


func test_relations_live_in_world_and_roll_back() -> void:
	Relations.act("threat", "sivy", ["sivy"])
	var fp: String = WorldState.fingerprint()
	assert_true(LoopManager.save())
	WorldState.rel = {}
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Relations.value("sivy", "noah", "fear"), 1)
	TestKit.die()
	assert_eq(Relations.value("sivy", "noah", "fear"), 0, "смерть откатывает отношения")
	assert_false(Relations.knows("sivy", "threat"))


func test_bad_refs_are_errors() -> void:
	var errors: Array[String] = []
	Rules.compile_conditions(["trust:nobody>=1", "seen:sivy.dance", "fear:sivy>=x"], "тест", errors)
	assert_eq(errors.size(), 3)


func test_people_page_shows_attitude() -> void:
	Faces.see("sivy", "drinks")
	Relations.act("threat", "sivy", ["sivy"])
	var card: Dictionary = Faces.cards().filter(func(c: Dictionary) -> bool: return c["subject"] == "sivy")[0]
	assert_eq(str(card["attitude"]), "Опасается меня.")


# --- Молва (шаг 2) ----------------------------------------------------------

## Все далеко от Ноя и друг от друга.
func _nobody_sees() -> void:
	var i: int = 0
	for who: String in ArcData.npc_codes():
		WorldState.npcs[who]["x"] = i * 4
		WorldState.npcs[who]["y"] = 0
		i += 1


func _together(a: String, b: String) -> void:
	var cell: Vector2i = WorldState.person_cell(a)
	WorldState.npcs[b]["x"] = cell.x
	WorldState.npcs[b]["y"] = cell.y + 1


func test_rumor_passes_between_those_who_talk_and_is_weaker() -> void:
	_nobody_sees()
	Relations.act("idle", "", ["yon"])
	_together("yon", "agnes")
	var need: int = int(Relations.data()["rumor"]["talk_minutes"])
	for i: int in range(need - 1):
		Relations.on_minute()
	assert_false(Relations.knows("agnes", "idle"), "мало пробыли вместе")
	Relations.on_minute()
	assert_true(Relations.knows("agnes", "idle"), "слух дошёл")
	assert_eq(Relations.value("agnes", "noah", "trust"), 0, "слабее увиденного: -1 → 0")
	assert_true(WorldState.talk.is_empty(), "пересказали — счётчик пуст")


func test_enemies_do_not_share_rumors() -> void:
	_nobody_sees()
	Relations.act("idle", "", ["yon"])
	_together("yon", "agnes")
	Relations.shift("agnes", "yon", "trust", -1)
	for i: int in range(10):
		Relations.on_minute()
	assert_false(Relations.knows("agnes", "idle"))


func test_passive_world_keeps_no_counters() -> void:
	_together("yon", "agnes")
	Relations.on_minute()
	assert_true(WorldState.talk.is_empty(), "рассказывать нечего — ничего не копится")


func test_nickname_by_main_rumor() -> void:
	assert_eq(Relations.noah_name(), "Ной")
	assert_eq(Relations.say("Эй, {noah}!"), "Эй, Ной!")
	assert_eq(Relations.nickname_line(), "")
	for who: String in ["yon", "sivy", "agnes"]:
		Relations._remember(who, "theft")
	assert_eq(Relations.noah_name(), "Воронёнок", "трое знают о краже")
	assert_eq(Relations.say("Эй, {noah}!"), "Эй, Воронёнок!")
	assert_eq(Relations.nickname_line(), "Меня тут зовут «Воронёнок».")
	TestKit.die()
	assert_eq(Relations.noah_name(), "Ной", "новая жизнь — молвы нет")
