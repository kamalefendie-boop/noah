extends GutTest
## Части мира систем (реестр систем, шаг 2; #233): поля Лиц, Отклика и Драматурга живут в своих
## частях (StatePart), а снимок мира остаётся прежним — те же ключи на верхнем уровне.


func before_each() -> void:
	TestKit.reset()


func test_every_part_is_reachable_by_its_key() -> void:
	var keys: Array[String] = []
	for p: StatePart in StateParts.make():
		assert_ne(p.key(), "", p.get_script().resource_path)
		assert_false(keys.has(p.key()), "ключ части повторяется: " + p.key())
		keys.append(p.key())
		assert_not_null(WorldState.part(p.key()))
	assert_true(FacesState.of() is FacesState)
	assert_true(ResponsesState.of() is ResponsesState)
	assert_true(DramaState.of() is DramaState)


func test_empty_parts_add_nothing_to_the_snapshot() -> void:
	WorldState.reset()
	var snap: Dictionary = WorldState.snapshot()
	for k: String in ["rel", "knows_noah", "thefts", "talk", "reports", "role_holders", "unrest", "plans",
			"changes", "response_steps", "responses_later", "drama"]:
		assert_false(snap.has(k), k)


func test_parts_survive_json_with_their_types() -> void:
	FacesState.of().rel = {"sivy": {"noah": {"trust": 2, "fear": -1}}}
	FacesState.of().knows_noah = {"sivy": ["theft"]}
	FacesState.of().thefts = [{"item": "coins", "knows": ["sivy", "yon"]}]
	FacesState.of().talk = {"a|b": 3}
	FacesState.of().reports = {"sivy": "theft"}
	FacesState.of().role_holders = {"command": ""}
	FacesState.of().unrest = {"command": 900}
	FacesState.of().plans = {"sivy": {"stage": "s1", "branch": "main"}}
	ResponsesState.of().response_steps = {"r1": 40}
	DramaState.of().drama = {"cycle": 1, "notice": 2, "plan": [[100, "p"]], "held": ["h"], "done": []}
	var snap: Dictionary = WorldState.snapshot()
	var fp: String = WorldState.fingerprint()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(snap))
	WorldState.reset()
	assert_true(FacesState.of().rel.is_empty(), "сброс мира чистит части")
	WorldState.restore(parsed)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(typeof(FacesState.of().rel["sivy"]["noah"]["trust"]), TYPE_INT)
	assert_true(Thefts.knows("yon"))
	assert_eq(typeof(FacesState.of().unrest["command"]), TYPE_INT)
	assert_eq(typeof(ResponsesState.of().response_steps["r1"]), TYPE_INT)
	assert_eq(typeof((DramaState.of().drama["plan"] as Array)[0][0]), TYPE_INT)
	assert_eq(int(DramaState.of().drama["cycle"]), 1)
