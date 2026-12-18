extends GutTest
## Отклик, #123, шаг 4: слух из сказанного вслух и отложенные ответы (after, then, подстановки).
## Заглушки — data/arc1/responses/special.json (bystander_idlers, later_theft_told).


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


func _theft(victim: String) -> void:
	var c: Vector2i = WorldState.noah_cell()
	Responses.record("noah_acted", {"who": victim, "act": "theft", "cell": "%d,%d" % [c.x, c.y]}, _saw())


## Видели — все, кто стоит не дальше обрывков речи (кто видел — решает Relations.act).
func _saw() -> Array:
	var out: Array = []
	for who: String in WorldState.npcs:
		if Rules.dist(WorldState.person_cell(who), WorldState.noah_cell()) <= Perception.HEAR_FRAGMENT:
			out.append(who)
	return out


func _minutes(n: int) -> void:
	WorldState.step += n * Clock.STEPS_PER_MINUTE
	Responses.on_minute()


func test_spoken_deed_spreads_at_once() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	_put("agnes", 4)
	_put("laska", 20)
	var before: int = Relations.value("agnes", Relations.NOAH, "trust")
	_theft("sivy")
	assert_eq(ResponsesState.of().changes.back().response, "bystander_idlers", "встрял Йон")
	assert_true(Relations.knows("agnes", "theft"), "слышала целиком — знает сразу")
	assert_false(Relations.knows("laska", "theft"), "далеко — не слышала")
	assert_true(Relations.value("agnes", Relations.NOAH, "trust") <= before, "слух не поднимает доверие")


func test_no_deed_no_rumor() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	_put("agnes", 3)
	Responses.record("noah_acted", {"who": "sivy"}, _saw())
	assert_eq(FacesState.of().knows_noah.get("agnes", []), [], "повод без поступка — слуха нет")


func test_later_fires_in_time_with_consequence() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	Relations.shift("yon", Relations.NOAH, "trust", -3)
	var trust: int = Relations.value("sivy", Relations.NOAH, "trust")
	var changes: int = ResponsesState.of().changes.size()
	_theft("sivy")
	assert_eq(ResponsesState.of().changes.size(), changes, "отложенный ответ сразу не срабатывает")
	assert_eq(ResponsesState.of().responses_later.size(), 1)
	_minutes(179)
	assert_eq(ResponsesState.of().changes.size(), changes, "срок не пришёл")
	_minutes(1)
	assert_eq(ResponsesState.of().changes.back().response, "later_theft_told")
	assert_eq(ResponsesState.of().changes.back().speaker, "yon")
	assert_eq(Relations.value("sivy", Relations.NOAH, "trust"), trust - 1, "then с подстановкой {who}")
	assert_eq(ResponsesState.of().responses_later, [] as Array[Dictionary])


func test_later_rechecks_conditions() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	Relations.shift("yon", Relations.NOAH, "trust", -3)
	var trust: int = Relations.value("sivy", Relations.NOAH, "trust")
	_theft("sivy")
	Relations.shift("yon", Relations.NOAH, "trust", 5)  # Ной успел помириться
	_minutes(180)
	assert_ne(ResponsesState.of().changes.back().response, "later_theft_told")
	assert_eq(Relations.value("sivy", Relations.NOAH, "trust"), trust, "условие в срок не выполнено — последствия нет")
	assert_eq(ResponsesState.of().responses_later, [] as Array[Dictionary])


func test_later_waits_for_sleeper_and_drops_the_gone() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	Relations.shift("yon", Relations.NOAH, "trust", -3)
	var before: Dictionary = WorldState.snapshot()
	_theft("sivy")
	WorldState.set_npc_state("yon", "awake", 0)
	_minutes(180)
	assert_eq(ResponsesState.of().responses_later.size(), 1, "спит — ждёт")
	WorldState.set_npc_state("yon", "awake", 1)
	_minutes(1)
	assert_eq(ResponsesState.of().changes.back().response, "later_theft_told", "проснулся — рассказал")
	WorldState.restore(before)
	_theft("sivy")
	WorldState.npcs["yon"].out = "dead"
	_minutes(180)
	assert_eq(ResponsesState.of().responses_later, [] as Array[Dictionary], "выбыл — ответа нет")
	assert_ne(ResponsesState.of().changes.back().response, "later_theft_told")


func test_queue_rolls_back_and_survives_json() -> void:
	_put("sivy", 0)
	_put("yon", 2)
	Relations.shift("yon", Relations.NOAH, "trust", -3)
	var before: Dictionary = WorldState.snapshot()
	_theft("sivy")
	var queued: Array[Dictionary] = ResponsesState.of().responses_later.duplicate(true)
	var saved: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.restore(before)
	assert_eq(ResponsesState.of().responses_later, [] as Array[Dictionary], "очередь откатывается с миром")
	WorldState.restore(saved)
	assert_eq(ResponsesState.of().responses_later, queued, "типы после JSON")


func test_later_fields_checked_on_load() -> void:
	for rule: Dictionary in [
			{"id": "l1", "type": "noah_acted", "kind": "line", "participants": {"act": "theft"}, "after": -1, "text": "x"},
			{"id": "l2", "type": "noah_acted", "kind": "line", "participants": {"act": "theft"}, "then": "trust:sivy-1", "text": "x"},
			{"id": "l3", "type": "noah_acted", "kind": "line", "participants": {"act": "theft"}, "then": ["nope:sivy"], "text": "x"},
			{"id": "l4", "type": "noah_acted", "kind": "line", "participants": {"act": "theft"}, "if": ["nope:{who}"], "text": "x"},
			{"id": "l5", "type": "noah_acted", "kind": "line", "participants": {"act": "theft"}, "text": ""},
			{"id": "l6", "type": "died", "kind": "met_dead", "after": 5, "text": "x"}]:
		ArcData.overlay["responses/test.json"] = {"responses": [rule], "roles": {}}
		assert_true(World.read_arc().size() >= 1, str(rule))
	ArcData.overlay["responses/test.json"] = {"responses": [
			{"id": "l7", "type": "noah_acted", "kind": "reaction", "participants": {"act": "idle"}, "then": ["trust:{who}-1"]}],
			"roles": {}}
	assert_eq(World.read_arc(), [] as Array[String], "без text, но с then — можно")
