extends GutTest
## Особые реакции Отклика (#123): последние слова, внутренний голос, «помнишь…», встреча с погибшим.
## Заглушки — data/arc1/responses/special.json.


func before_each() -> void:
	TestKit.reset()
	Meetings._life = -1
	for who: String in ["yon", "sivy", "agnes", "laska"]:
		WorldState.npcs[who].out = ""


func after_each() -> void:
	ArcData.overlay.clear()
	World.load_arc()


func _place(who: String, offset: int) -> String:
	var c: Vector2i = WorldState.noah_cell() + Vector2i(offset, 0)
	WorldState.npcs[who].x = c.x
	WorldState.npcs[who].y = c.y
	return "%d,%d" % [c.x, c.y]


func _die(who: String, offset: int) -> Dictionary:
	var cell: String = _place(who, offset)
	WorldState.npcs[who].out = "dead"
	Responses.record("died", {"who": who, "cell": cell})
	return ResponsesState.of().changes.back()


func test_last_words_only_when_noah_hears() -> void:
	watch_signals(Perception)
	var near: Dictionary = _die("yon", 1)
	assert_eq(near.response, "last_words_any")
	assert_eq(near.speaker, "yon", "говорит сам умирающий")
	var text: String = Responses.describe(near).text
	assert_true(text.begins_with(ArcData.npc_name("yon")))
	assert_signal_emitted_with_parameters(Perception, "overheard", ["yon", Responses.speech(text)])
	assert_false(Responses.speech(text).contains(ArcData.npc_name("yon")), "имя на экране ставит сама строка — не дважды")
	var mid: Dictionary = _die("agnes", Perception.HEAR_FULL + 2)
	assert_eq(mid.response, "last_words_any", "дальше — обрывками")
	assert_signal_emitted_with_parameters(Perception, "overheard", ["agnes", "…никому… не говори…"])
	var far: Dictionary = _die("laska", Perception.HEAR_FRAGMENT + 2)
	assert_ne(far.response, "last_words_any", "совсем далеко — не слышно")
	assert_signal_emit_count(Perception, "overheard", 2)


func test_last_words_by_trait_win() -> void:
	assert_true(Faces.traits_of(Faces.subject_of("sivy")).has("drinks"))
	assert_eq(_die("sivy", 1).response, "last_words_drinker", "черта точнее общего ответа")


func test_inner_voice_for_own_wound() -> void:
	watch_signals(Head)
	Responses.record("wounded", {"who": "noah", "cell": "0,0"})
	var ch: Dictionary = ResponsesState.of().changes.back()
	assert_eq(ch.response, "thought_own_wound")
	assert_eq(ch.speaker, "noah")
	assert_signal_emitted_with_parameters(Head, "noah_thought", ["event", "Кровь. Моя. Не останавливаться."])


func test_recall_needs_shared_past_and_fires_once() -> void:
	_place("yon", 1)
	Responses.record("noah_acted", {"who": "yon"})
	assert_ne(ResponsesState.of().changes.back().response, "recall_debt", "общего прошлого ещё нет")
	var before: Dictionary = WorldState.snapshot()
	Responses.record("relation_changed", {"who": "yon", "other": "noah", "relation": "debt"})
	Responses.record("noah_acted", {"who": "yon"})
	assert_eq(ResponsesState.of().changes.back().response, "recall_debt")
	assert_eq(ResponsesState.of().changes.back().speaker, "yon")
	Responses.record("noah_acted", {"who": "yon"})
	assert_ne(ResponsesState.of().changes.back().response, "recall_debt", "особая реакция — раз")
	WorldState.restore(before)
	Responses.record("relation_changed", {"who": "yon", "other": "noah", "relation": "debt"})
	Responses.record("noah_acted", {"who": "yon"})
	assert_eq(ResponsesState.of().changes.back().response, "recall_debt", "откат возвращает право на реакцию")


func test_meeting_the_dead_is_head_only_and_once_per_life() -> void:
	watch_signals(Head)
	Head.deaths_seen.append({"who": "yon", "step": 0, "by": ""})
	_place("yon", Perception.HEAR_FRAGMENT + 3)
	var fp: String = WorldState.fingerprint()
	Meetings.after_step()
	assert_signal_emit_count(Head, "noah_thought", 0, "далеко — не видит")
	_place("yon", 2)
	fp = WorldState.fingerprint()
	Meetings.after_step()
	Meetings.after_step()
	assert_signal_emit_count(Head, "noah_thought", 1, "раз за жизнь")
	assert_signal_emitted_with_parameters(Head, "noah_thought",
			["met_dead", ArcData.npc_name("yon") + "… живой. Я же видел, как…"])
	assert_eq(WorldState.fingerprint(), fp, "встреча — показ, мир не меняется")
	Head.life += 1
	Meetings.after_step()
	assert_signal_emit_count(Head, "noah_thought", 2, "новая жизнь — снова")


func test_meeting_needs_the_person_alive() -> void:
	watch_signals(Head)
	Head.deaths_seen.append({"who": "yon", "step": 0, "by": ""})
	_place("yon", 1)
	WorldState.npcs.yon.out = "dead"
	Meetings.after_step()
	assert_signal_emit_count(Head, "noah_thought", 0)


func test_special_fields_are_checked_on_load() -> void:
	var bad: Array[Dictionary] = [
		{"id": "b1", "type": "wounded", "kind": "thought", "speaker": "yon", "text": "x"},
		{"id": "b2", "type": "noah_acted", "kind": "recall", "text": "x"},
		{"id": "b3", "type": "noah_acted", "kind": "line", "past": "died", "text": "x"},
		{"id": "b4", "type": "wounded", "kind": "met_dead", "text": "x"},
		{"id": "b5", "type": "died", "kind": "last_words", "role": "observer", "text": "x"},
		{"id": "b6", "type": "died", "kind": "last_words", "traits": {"who": "no_such_trait"}, "text": "x"},
		{"id": "b7", "type": "died", "kind": "reaction", "witness": "yes", "text": "x"},
		{"id": "b8", "type": "noah_acted", "kind": "recall", "past": "nope", "text": "x"},
		{"id": "b9", "type": "died", "kind": "met_dead", "once": true, "text": "x"}]
	for rule: Dictionary in bad:
		ArcData.overlay["responses/test.json"] = {"responses": [rule], "roles": {}}
		assert_eq(World.read_arc().size(), 1, str(rule))
