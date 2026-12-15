extends GutTest
## Следы в мире (Отклик, #123): выводятся из журнала изменений и откатываются с миром.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	WorldTraces.overlay = null
	World.load_arc()


func _labels() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in WorldTraces.current():
		out.append("%s@%d,%d" % [t["label"], (t["cell"] as Vector2i).x, (t["cell"] as Vector2i).y])
	return out


func test_death_leaves_empty_bed_then_grave_and_rolls_back() -> void:
	assert_eq(_labels(), [] as Array[String])
	WorldState.npcs.yon.out = ""
	var before: Dictionary = WorldState.snapshot()
	var at: Vector2i = WorldState.person_cell("yon")
	var bed: Vector2i = WorldTraces.bed_of("yon")
	assert_ne(bed, Vector2i(-1, -1), "у Йона есть место сна в распорядке")
	var changes: WorldChanges = WorldChanges.new()
	WorldState.npcs.yon.out = "dead"
	changes.finish()
	assert_eq(_labels(), ["пустая лежанка@%d,%d" % [bed.x, bed.y]])
	WorldState.step += 720 * Clock.STEPS_PER_MINUTE
	assert_true(_labels().has("свежая могила@%d,%d" % [at.x, at.y]), "могила — через полсуток, где умер")
	WorldState.restore(before)
	assert_eq(_labels(), [] as Array[String], "мир откатился — следов нет")


func test_object_state_and_fading_blood() -> void:
	WorldTraces.overlay = {"traces": [
		{"type": "place_changed", "state": "burned", "at": "object", "label": "пепелище"},
		{"type": "wounded", "at": "cell", "for_minutes": 1, "label": "кровь"}]}
	var errors: Array[String] = []
	WorldTraces.load_data(errors)
	assert_eq(errors, [] as Array[String])
	var id: String = str(Actions.object_cells.keys()[0])
	var cell: Vector2i = Actions.object_cells[id]
	Responses.record("place_changed", {"object": id, "state": "ok"})
	assert_eq(_labels(), [] as Array[String], "другое состояние — без следа")
	Responses.record("place_changed", {"object": id, "state": "burned"})
	Responses.record("wounded", {"who": "yon", "cell": "3,4"})
	assert_eq(_labels(), ["пепелище@%d,%d" % [cell.x, cell.y], "кровь@3,4"])
	WorldState.step += Clock.STEPS_PER_MINUTE
	assert_eq(_labels(), ["пепелище@%d,%d" % [cell.x, cell.y]], "кровь держится минуту")


func test_same_trace_on_one_cell_once() -> void:
	WorldTraces.overlay = {"traces": [{"type": "wounded", "at": "cell", "label": "кровь"}]}
	var errors: Array[String] = []
	WorldTraces.load_data(errors)
	Responses.record("wounded", {"who": "yon", "cell": "3,4"})
	Responses.record("wounded", {"who": "agnes", "cell": "3,4"})
	assert_eq(_labels(), ["кровь@3,4"])


func test_bad_traces_are_load_errors() -> void:
	for bad: Dictionary in [{"type": "nope", "at": "cell", "label": "x"}, {"type": "died", "at": "roof", "label": "x"},
			{"type": "died", "at": "cell", "label": ""}, {"type": "died", "at": "cell", "label": "x", "state": "burned"},
			{"type": "died", "at": "cell", "label": "x", "after_minutes": -1},
			{"type": "died", "at": "cell", "label": "x", "for_minutes": 0},
			{"type": "died", "at": "cell", "label": "x", "plot": "yon"}]:
		WorldTraces.overlay = {"traces": [bad]}
		var errors: Array[String] = []
		WorldTraces.load_data(errors)
		assert_eq(errors.size(), 1, str(bad))
	WorldTraces.overlay = {"nope": []}
	var errors2: Array[String] = []
	WorldTraces.load_data(errors2)
	assert_eq(errors2.size(), 1)


func test_shared_file_loads_clean() -> void:
	var errors: Array[String] = []
	WorldTraces.load_data(errors)
	assert_eq(errors, [] as Array[String])
