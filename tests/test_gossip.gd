extends GutTest
## Сплетни, шаг 1 (#279): дела людей (did:), Молва о людях цепочкой, правдивый слух Ноя в разговоре.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _cond(text: String) -> bool:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String])
	return Rules.check(c)


func _nobody_sees() -> void:
	var i: int = 0
	for who: String in ArcData.npc_codes():
		WorldState.npcs[who]["x"] = i * 6
		WorldState.npcs[who]["y"] = 0
		i += 1
	WorldState.noah_x = 0
	WorldState.noah_y = 40


func _together(a: String, b: String) -> void:
	var cell: Vector2i = WorldState.person_cell(a)
	WorldState.npcs[b]["x"] = cell.x
	WorldState.npcs[b]["y"] = cell.y + 1
	# Куда смотрят, задаёт тест, а не снимок (#436): a — на b, b — на a вполоборота (влево-вверх),
	# так клетка справа от a у b вне взгляда.
	WorldState.npcs[a]["dir"] = Rules.dir_towards(cell, cell + Vector2i(0, 1))
	WorldState.npcs[b]["dir"] = Rules.dir_towards(cell + Vector2i(0, 1), cell + Vector2i(-1, 0))


func _ids() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in Dialogues.options():
		out.append(str(o["id"]))
	return out


func test_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


func test_deed_is_known_by_those_who_see_it() -> void:
	_nobody_sees()
	_together("sivy", "agnes")
	Gossip.did("sivy", "murder")
	assert_true(Gossip.knows_of("agnes", "sivy", "murder"))
	assert_eq(Relations.value("agnes", "sivy", "trust"), -2, "видела убийство — как за поступок Ноя")
	assert_false(Gossip.knows_of("laska", "sivy", "murder"), "не видела — не знает")
	assert_false(Gossip.knows_of("noah", "sivy", "murder"), "Ной далеко")
	assert_true(_cond("knows_of:agnes.sivy.murder"))


func test_rumor_about_people_goes_by_chain_and_not_to_the_doer() -> void:
	_nobody_sees()
	_together("sivy", "agnes")
	Gossip.did("sivy", "murder")
	WorldState.npcs["sivy"]["x"] = 90
	_together("agnes", "laska")
	var need: int = int(Relations.data()["rumor"]["talk_minutes"])
	for i: int in range(need):
		Gossip.on_minute()
	assert_true(Gossip.knows_of("laska", "sivy", "murder"), "слух дошёл")
	assert_eq(Relations.value("laska", "sivy", "trust"), -1, "слабее увиденного: -2 → -1")
	assert_true(GossipState.of().talk.is_empty(), "пересказали — счётчик пуст")
	WorldState.npcs["agnes"]["x"] = 120
	_together("laska", "sivy")
	for i: int in range(need * 2):
		Gossip.on_minute()
	assert_false(Gossip.knows_of("sivy", "sivy", "murder"), "о нём самом ему не рассказывают")


func test_passive_world_keeps_no_counters() -> void:
	_together("yon", "agnes")
	Gossip.on_minute()
	assert_true(GossipState.of().talk.is_empty())


func test_noah_tells_what_he_saw() -> void:
	GossipState.of().knows["noah"] = ["sivy.murder"]
	WorldState.dialogue = {"id": "yon", "node": str(Dialogues.dialogues["yon"]["start"]), "back": "", "fact": "",
			"option": ""}
	assert_true(_ids().has(Gossip.OPEN), "Ною есть что рассказать — ответ на первом узле")
	Dialogues.command("say", Gossip.OPEN)
	assert_eq(str(WorldState.dialogue["node"]), Gossip.NODE)
	assert_true(_ids().has(Gossip.TELL + "sivy.murder"))
	Dialogues.command("say", Gossip.TELL + "sivy.murder")
	assert_eq(str(WorldState.dialogue["node"]), str(Dialogues.dialogues["yon"]["start"]), "назад к началу")
	assert_true(Gossip.knows_of("yon", "sivy", "murder"))
	assert_eq(Relations.value("yon", "sivy", "trust"), -2 + int(Gossip.data()["told_weaker"]), "поверил")


func test_distrustful_does_not_believe_and_own_deeds_are_not_offered() -> void:
	GossipState.of().knows["noah"] = ["sivy.murder"]
	Relations.shift("yon", "noah", "trust", -1)
	Gossip.answer("yon", Gossip.TELL + "sivy.murder")
	assert_false(Gossip.knows_of("yon", "sivy", "murder"), "не доверяет Ною — не верит")
	assert_true(Gossip.topics("sivy").is_empty(), "о нём самом Ной ему не расскажет")


func test_gossip_lives_in_world_and_rolls_back() -> void:
	GossipState.of().knows["agnes"] = ["sivy.theft"]
	var snap: Dictionary = WorldState.snapshot()
	GossipState.of().knows = {}
	WorldState.restore(JSON.parse_string(JSON.stringify(snap)))
	assert_true(Gossip.knows_of("agnes", "sivy", "theft"))


func test_bad_words_are_data_errors() -> void:
	var errors: Array[String] = []
	Rules.compile_effects(["did:nobody.theft", "did:sivy.flying"], "тест", errors)
	Rules.compile_conditions(["knows_of:agnes.sivy"], "тест", errors)
	assert_eq(errors.size(), 3)


# --- шаг 2: наговор и заступничество ---------------------------------------------------

func _open(who: String) -> void:
	WorldState.dialogue = {"id": who, "node": str(Dialogues.dialogues[who]["start"]), "back": "", "fact": "",
			"option": ""}


func test_slander_works_until_exposed() -> void:
	_nobody_sees()
	_open("yon")
	assert_true(_ids().has(Gossip.OPEN), "наговорить можно всегда")
	Dialogues.command("say", Gossip.OPEN)
	Dialogues.command("say", Gossip.SLANDER)
	assert_true(_ids().has(Gossip.SLANDER + ".sivy"))
	assert_false(_ids().has(Gossip.SLANDER + ".yon"), "на него самого — нет")
	Dialogues.command("say", Gossip.SLANDER + ".sivy")
	Dialogues.command("say", Gossip.LIE + "sivy.assault")
	assert_eq(str(WorldState.dialogue["node"]), str(Dialogues.dialogues["yon"]["start"]), "назад к началу")
	assert_true(Gossip.knows_of("yon", "sivy", "assault"))
	var after: int = Relations.value("yon", "sivy", "trust")
	assert_lt(after, 0, "поверил наговору")
	WorldState.dialogue = {}
	_together("yon", "sivy")
	for i: int in range(Dialogues.LIE_EXPOSE_MINUTES):
		Gossip.on_minute()
	assert_false(Gossip.knows_of("yon", "sivy", "assault"), "вскрылось — дело забыто")
	assert_eq(Relations.value("yon", "sivy", "trust"), 0, "доверие к оговорённому вернулось")
	assert_true(Relations.knows("yon", "lie_exposed"), "у Ноя — вскрытая ложь")


func test_vouch_needs_trust_to_noah() -> void:
	var shift: int = int(Gossip.data()["vouch_shift"])
	Gossip.answer("yon", Gossip.FOR + "sivy")
	assert_eq(Relations.value("yon", "sivy", "trust"), 0, "мало доверяет Ною — не слушает")
	Relations.shift("yon", "noah", "trust", int(Gossip.data()["vouch_trust"]))
	Gossip.answer("yon", Gossip.FOR + "sivy")
	assert_eq(Relations.value("yon", "sivy", "trust"), shift)


# --- шаг 3: подстава ---------------------------------------------------------------------

## Ной рядом с человеком, за его спиной (тот Ноя не видит); false — такой клетки нет.
func _behind(who: String) -> bool:
	var at: Vector2i = WorldState.person_cell(who)
	for d: Vector2i in WorldState.DIRS:
		WorldState.noah_x = at.x + d.x
		WorldState.noah_y = at.y + d.y
		if not Perception.can_see(who, "noah"):
			return true
	return false


func test_frame_makes_onlookers_see_a_theft() -> void:
	_nobody_sees()
	_together("sivy", "agnes")
	assert_true(_behind("sivy"), "есть клетка за спиной")
	assert_false(str(Actions.available_all()).contains("b:frame:"), "без чужой вещи — нечего подсунуть")
	WorldState.give_item("coins")
	var ids: Array[String] = []
	for b: Dictionary in Actions.available_all():
		ids.append(str(b["id"]))
	assert_true(ids.has("b:frame:sivy"))
	assert_false(Perception.can_see("agnes", "noah"), "Агнес видит Сивого, но не Ноя")
	assert_true(Perception.can_see("agnes", "sivy"))
	Actions.start("b:frame:sivy", WorldState.step)
	assert_false(WorldState.has_item("coins"), "вещь подсунута")
	assert_true(Gossip.knows_of("agnes", "sivy", "theft"), "видела Сивого с краденым")
	assert_lt(Relations.value("agnes", "sivy", "trust"), 0)
	assert_false(Gossip.knows_of("noah", "sivy", "theft"), "Ной знает, что это ложь")


# --- дела из прошлой жизни ---------------------------------------------------------------

func test_deed_from_a_past_life_is_impossible_knowledge() -> void:
	Head.seen_deeds["sivy.murder"] = true  # видел в прошлой жизни, в этой — нет
	_open("yon")
	Dialogues.command("say", Gossip.OPEN)
	var tell: Dictionary = {}
	for o: Dictionary in Dialogues.options():
		if str(o["id"]) == Gossip.TELL + "sivy.murder":
			tell = o
	assert_true(bool(tell.get("impossible", false)), "пометка «спросит, откуда знаю»")
	Dialogues.command("say", Gossip.TELL + "sivy.murder")
	assert_eq(str(WorldState.dialogue["node"]), Gossip.HOW + "sivy.murder", "откуда знаешь?")
	assert_false(_ids().has(Gossip.SRC + "sivy.sivy.murder"), "на самого Сивого не сошлёшься")
	var before: int = WorldState.witchcraft
	Dialogues.command("say", Gossip.SILENT + "sivy.murder")
	assert_eq(WorldState.witchcraft, before + 1, "промолчал — колдовство")
	assert_false(Gossip.knows_of("yon", "sivy", "murder"), "не поверил")
	assert_eq(str(WorldState.dialogue["node"]), str(Dialogues.dialogues["yon"]["start"]))


func test_past_life_deed_with_a_source_is_believed_until_exposed() -> void:
	_nobody_sees()
	Head.seen_deeds["sivy.murder"] = true
	Gossip.answer("yon", Gossip.SRC + "agnes.sivy.murder")
	assert_true(Gossip.knows_of("yon", "sivy", "murder"), "поверил ссылке")
	assert_eq(WorldState.lies.size(), 1, "ложь может вскрыться")
	assert_eq(str(WorldState.lies[0][1]), "agnes")


func test_seen_deed_goes_to_the_head_and_this_life_is_possible() -> void:
	_nobody_sees()
	var at: Vector2i = WorldState.person_cell("sivy")
	WorldState.noah_x = at.x + 1
	WorldState.noah_y = at.y
	for d: int in range(8):
		WorldState.noah_dir = d
		if Perception.can_see("noah", "sivy"):
			break
	assert_true(Perception.can_see("noah", "sivy"))
	Gossip.did("sivy", "theft")
	assert_true(Head.seen_deeds.has("sivy.theft"), "голова помнит")
	assert_false(Gossip.impossible("sivy.theft"), "в этой жизни видел — можно рассказать")
