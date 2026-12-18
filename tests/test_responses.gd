extends GutTest
## Отклик на тестовой арке. Выбор не зависит от головы, порядка записей или частоты чтения.

const FILE: String = "responses/basic.json"
const SPECIAL: Dictionary = {"id": "special", "type": "relation_changed", "kind": "scene",
		"role": "observer", "participants": {"who": "noah"}, "if": ["state:yon.drunk>=1"],
		"text": "{свидетель}: {поступок}", "once": true}
const ACT: Dictionary = {"who": "noah", "поступок": "поступок"}


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	ArcData.overlay.clear()
	World.load_arc()


func _load(extra: Array, roles: Dictionary = {}) -> Array[String]:
	ArcData.overlay["responses/test.json"] = {"responses": extra, "roles": roles}
	return World.read_arc()


func _answer() -> String:
	Responses.record("relation_changed", ACT)
	return str(ResponsesState.of().changes.back().response)


func test_most_specific_once_and_cooldown_with_restore() -> void:
	var less: Dictionary = {"id": "less", "type": "relation_changed", "kind": "reaction",
			"participants": {"who": "noah"}, "text": "Ответ", "cooldown": 3}
	assert_eq(_load([less, SPECIAL]), [] as Array[String])
	WorldState.npcs.yon.states.drunk = 1
	WorldState.npcs.yon.out = ""
	var before: Dictionary = WorldState.snapshot()
	assert_eq(_answer(), "special")
	var change: Dictionary = ResponsesState.of().changes.back()
	var text: String = ArcData.npc_name("yon") + ": поступок"
	assert_eq(Responses.describe(change), {"kind": "scene", "text": text, "speaker": "yon"})
	assert_eq(_answer(), "less")
	var fp: String = WorldState.fingerprint()
	assert_true(LoopManager.save())
	assert_eq(_answer(), "default_relation_changed")
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(WorldState.fingerprint(), fp)
	WorldState.step += 2
	assert_eq(_answer(), "default_relation_changed")
	WorldState.step += 1
	assert_eq(_answer(), "less")
	WorldState.restore(before)
	assert_eq(_answer(), "special")
	assert_eq(_answer(), "less")
	assert_eq(WorldState.fingerprint(), fp)


func test_role_substitution_and_default_when_no_one_is_left() -> void:
	var rule: Dictionary = SPECIAL.duplicate(true)
	rule.role = "witness"
	rule.once = false
	rule.erase("if")
	assert_eq(_load([rule], {"witness": ["yon", "agnes"]}), [] as Array[String])
	WorldState.npcs.yon.out = "dead"
	WorldState.npcs.agnes.out = ""
	assert_eq(_answer(), "special")
	var first: Dictionary = ResponsesState.of().changes.back()
	assert_eq(first.speaker, "agnes")
	WorldState.npcs.agnes.out = "away"
	assert_eq(_answer(), "default_relation_changed")
	assert_eq(Responses.describe(first).text, ArcData.npc_name("agnes") + ": поступок")


func test_same_score_and_different_order_give_same_world() -> void:
	var a: Dictionary = SPECIAL.duplicate(true)
	var b: Dictionary = SPECIAL.duplicate(true)
	a.id = "a"
	b.id = "b"
	WorldState.npcs.yon.out = ""
	var before: Dictionary = WorldState.snapshot()
	var results: Array[String] = []
	for order: Array in [[a, b], [b, a]]:
		assert_eq(_load(order), [] as Array[String])
		WorldState.restore(before)
		WorldState.npcs.yon.states.drunk = 0
		assert_eq(_answer(), "default_relation_changed")
		WorldState.npcs.yon.states.drunk = 1
		assert_eq(_answer(), "a")
		results.append(WorldState.fingerprint())
	assert_eq(results[0], results[1])


func test_invalid_rules_and_missing_defaults_are_load_errors() -> void:
	for patch: Dictionary in [{"role": "missing"}, {"who": "yon"}, {"cooldown": -1},
			{"type": "unknown"}, {"if": ["fact:" + str(ArcData.facts()[0].id)]},
			{"id": "default_died"}, {"role": "", "if": [], "participants": {}}]:
		var rule: Dictionary = SPECIAL.duplicate(true)
		rule.merge(patch, true)
		assert_false(_load([rule]).is_empty(), str(patch))
	assert_false(_load([], {"bad": ["nobody"]}).is_empty())
	ArcData.overlay[FILE] = {"responses": []}
	assert_false(_load([]).is_empty())


func test_systems_write_before_fingerprint_and_replay_is_identical() -> void:
	var s: int = WorldState.step
	var empty: Array[Dictionary] = []
	var effects: Array[Dictionary] = [{"k": "item_give", "name": "coins"},
			{"k": "learn", "name": str(ArcData.facts()[0].id)}, {"k": "out", "who": "yon", "value": "dead"}]
	Timeline.events["probe"] = {"id": "probe", "label": "", "when": empty,
			"if": empty, "then": effects, "lines": []}
	Timeline.by_step[s + 1] = ["probe"]
	var base: int = ResponsesState.of().changes.size()
	World.submit("sneak:on")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	var seen: Dictionary = {}
	for entry: Dictionary in ResponsesState.of().changes.slice(base):
		if entry.step == s + 1:
			seen[entry.type] = entry.participants
	var at: Vector2i = WorldState.person_cell("yon")
	assert_eq(seen.get("died"), {"who": "yon", "cell": "%d,%d" % [at.x, at.y]}, "клетка — для следов")
	assert_eq(seen.get("item_found"), {"who": "noah", "item": "coins"})
	assert_true(seen.has("revealed"))
	var fp: String = WorldState.fingerprint()
	assert_eq(Recorder.fingerprints.back()[1], fp)
	World.submit("sneak:off")
	World.step()
	TestKit.die()
	assert_eq(ResponsesState.of().changes.size(), base)
	assert_true(Replay.start(0))
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.fingerprint(), fp)
	World.step()
	assert_eq(Replay.stopped_reason, "end")


func test_commands_on_same_step_do_not_cancel_changes_in_replay() -> void:
	for zone: String in Perception.zone_access_data:
		if Perception.zone_access_data[zone].stash:
			var spot: Vector2i = Schedules.spots[zone][0]
			WorldState.noah_x = spot.x
			WorldState.noah_y = spot.y
			break
	WorldState.items.pockets = ["coins"]
	var start: Dictionary = WorldState.snapshot()
	var count: int = ResponsesState.of().changes.size()
	for cmd: String in ["action:b:stash:coins", "action:b:unstash:coins"]:
		World.submit(cmd)
		World.apply_queued()
	var separate: String = WorldState.fingerprint()
	assert_eq(ResponsesState.of().changes.size(), count + 2)
	WorldState.restore(start)
	World.submit("action:b:stash:coins")
	World.submit("action:b:unstash:coins")
	World.apply_queued()
	assert_eq(WorldState.fingerprint(), separate)


func test_ground_keeps_duplicate_items_and_their_places() -> void:
	var before: int = ResponsesState.of().changes.size()
	var changes: WorldChanges = WorldChanges.new()
	WorldState.ground.append([2, 3, "bucket"])
	WorldState.ground.append([2, 3, "bucket"])
	changes.finish()
	assert_eq(ResponsesState.of().changes.size(), before + 2)
	changes = WorldChanges.new()
	WorldState.ground.pop_back()
	changes.finish()
	assert_eq(ResponsesState.of().changes.back().type, "item_lost")
	assert_eq(ResponsesState.of().changes.back().participants, {"cell": "2,3", "item": "bucket"})


func test_changes_only_and_old_snapshot_without_log() -> void:
	var old: Dictionary = WorldState.snapshot()
	old.erase("changes")
	old.erase("response_steps")
	WorldState.npcs.yon.out = ""
	WorldState.npcs.yon.states.debt = 0
	var index: int = ResponsesState.of().changes.size()
	var changes: WorldChanges = WorldChanges.new()
	WorldState.npcs.yon.out = "away"
	WorldState.npcs.yon.states.debt = 1
	WorldState.noah_wounds += 1
	WorldState.items.knives -= 1
	var place: String = str(WorldState.objects.keys()[0])
	WorldState.objects[place] = "changed"
	changes.finish()
	changes = WorldChanges.new()
	WorldState.npcs.yon.out = ""
	changes.finish()
	WorldChanges.new().finish()
	var types: Array[String] = []
	for entry: Dictionary in ResponsesState.of().changes.slice(index):
		types.append(entry.type)
	# У Йона роль (заглушки): ушёл — роль опустела, вернулся — снова его (#247).
	assert_eq(types, ["wounded", "left", "relation_changed", "role_changed", "item_lost", "place_changed", "arrived",
			"role_changed"] as Array[String])
	WorldState.restore(old)
	assert_false(WorldState.snapshot().has("changes"))
	assert_false(WorldState.snapshot().has("response_steps"))
