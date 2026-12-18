extends GutTest
## Встревание (Отклик, #123, шаг 2): реплику говорит любой подходящий из тех, кто рядом с поводом.
## Заглушки — data/arc1/responses/special.json (bystander_any, bystander_idlers).


func before_each() -> void:
	TestKit.reset()
	for who: String in WorldState.npcs:
		WorldState.npcs[who].out = ""
		WorldState.set_npc_state(who, "awake", 1)
		_put(who, 40)


func after_each() -> void:
	ArcData.overlay.clear()
	World.load_arc()


func _put(who: String, offset: int) -> void:
	var c: Vector2i = WorldState.noah_cell() + Vector2i(offset, 0)
	WorldState.npcs[who].x = c.x
	WorldState.npcs[who].y = c.y


## Поступок Ноя на victim; видели — все, кто стоит не дальше обрывков речи (кто видел — решает Relations.act).
func _act_on(victim: String, seen: Array = []) -> Dictionary:
	var saw: Array = seen.duplicate()
	if seen.is_empty():
		for who: String in WorldState.npcs:
			if Rules.dist(WorldState.person_cell(who), WorldState.noah_cell()) <= Perception.HEAR_FRAGMENT:
				saw.append(who)
	Responses.record("noah_acted", {"who": victim}, saw)
	return ResponsesState.of().changes.back()


func test_nobody_near_nobody_speaks() -> void:
	_put("sivy", 0)
	var ch: Dictionary = _act_on("sivy")
	assert_false(str(ch.response).begins_with("bystander"), "рядом никого, кроме участника")


func test_trait_speaker_wins_over_anyone() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	_put("horst", 2)
	var ch: Dictionary = _act_on("sivy")
	assert_eq(ch.response, "bystander_idlers", "у Йона черта «злят бездельники» — точнее общего")
	assert_eq(ch.speaker, "yon")


func test_named_before_nameless_and_pause() -> void:
	_put("sivy", 0)
	_put("patrol_1", 1)
	_put("horst", 2)
	var first: Dictionary = _act_on("sivy")
	assert_eq(first.response, "bystander_any")
	assert_eq(first.speaker, "horst", "именной выигрывает у безымянного")
	var second: Dictionary = _act_on("sivy")
	assert_eq(second.speaker, "patrol_1", "Хорст только что встрял — пауза")
	WorldState.step += 60 * Clock.STEPS_PER_MINUTE
	assert_eq(_act_on("sivy").speaker, "horst", "пауза прошла")


func test_asleep_and_far_do_not_speak() -> void:
	_put("sivy", 0)
	_put("horst", 2)
	WorldState.set_npc_state("horst", "awake", 0)
	_put("agnes", Perception.HEAR_FRAGMENT + 2)
	assert_false(str(_act_on("sivy").response).begins_with("bystander"))


func test_same_input_same_speaker() -> void:
	_put("sivy", 0)
	for who: String in ["horst", "agnes", "laska"]:
		_put(who, 2)
	var before: Dictionary = WorldState.snapshot()
	var a: String = str(_act_on("sivy").speaker)
	WorldState.restore(before)
	assert_eq(str(_act_on("sivy").speaker), a, "тот же ввод — тот же говорящий (бросок мира)")


func test_fragment_from_afar() -> void:
	watch_signals(Perception)
	_put("sivy", 0)
	_put("yon", 2)
	# Ной отходит: повод в 5 клетках — между «целиком» и «обрывками».
	_put("sivy", 5)
	_put("yon", 6)
	var ch: Dictionary = _act_on("sivy")
	assert_eq(ch.response, "bystander_idlers")
	assert_signal_emitted_with_parameters(Perception, "overheard", ["yon", "…опять щенок…"])


func test_bystander_fields_checked_on_load() -> void:
	for rule: Dictionary in [
			{"id": "b1", "type": "noah_acted", "kind": "line", "speaker_traits": ["drinks"], "text": "x"},
			{"id": "b2", "type": "noah_acted", "kind": "thought", "speaker": "bystander", "text": "x"},
			{"id": "b3", "type": "noah_acted", "kind": "line", "speaker": "bystander", "speaker_traits": ["nope"], "text": "x"},
			{"id": "b4", "type": "noah_acted", "kind": "line", "speaker": "bystander", "speaker_relation": {"love": 1}, "text": "x"},
			{"id": "b5", "type": "noah_acted", "kind": "line", "speaker": "bystander", "pause": -1, "text": "x"},
			{"id": "b7", "type": "noah_acted", "kind": "line", "speaker": "bystander", "group_pause": 1.5, "text": "x"},
			{"id": "b8", "type": "noah_acted", "kind": "line", "group_pause": 5, "text": "x"},
			{"id": "b6", "type": "noah_acted", "kind": "reaction", "far": "x", "text": "x"}]:
		ArcData.overlay["responses/test.json"] = {"responses": [rule], "roles": {}}
		assert_eq(World.read_arc().size(), 1, str(rule))


func test_only_who_saw_speaks() -> void:
	_put("sivy", 0)
	_put("horst", 1)
	_put("yon", 2)
	var ch: Dictionary = _act_on("sivy", ["sivy", "horst"])
	assert_eq(ch.response, "bystander_any", "Йон стоит рядом, но не видел — встревает Хорст")
	assert_eq(ch.speaker, "horst")


func test_noah_partner_does_not_interject() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	_put("horst", 2)
	var did: String = ""
	for d: String in Dialogues.dialogues:
		if str(Dialogues.dialogues[d]["who"]) == "yon":
			did = d
	assert_ne(did, "", "в заглушках есть разговор с Йоном")
	WorldState.dialogue = {"id": did, "node": "", "back": "", "fact": "", "option": ""}
	var ch: Dictionary = _act_on("sivy")
	WorldState.dialogue = {}
	assert_eq(ch.speaker, "horst", "Йон разговаривает с Ноем — не встревает")


func test_group_pause() -> void:
	ArcData.overlay["responses/zz_group.json"] = {"roles": {}, "responses": [
			{"id": "bystander_group", "type": "noah_acted", "kind": "line", "speaker": "bystander",
			"speaker_traits": ["hates_idlers"], "group_pause": 30, "text": "{свидетель}: «х»"}]}
	World.load_arc()
	_put("sivy", 0)
	_put("yon", 2)
	_put("horst", 3)
	_put("laska", 6)
	var first: Dictionary = _act_on("sivy")
	assert_eq(first.response, "bystander_group")
	assert_eq(first.speaker, "yon")
	var second: Dictionary = _act_on("sivy")
	assert_false(["yon", "horst"].has(str(second.speaker)), "Хорст слышал Йона целиком — группа молчит")
	WorldState.step += 30 * Clock.STEPS_PER_MINUTE
	assert_eq(str(_act_on("sivy").speaker), "yon", "перерыв группы прошёл")
