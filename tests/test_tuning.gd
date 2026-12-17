extends GutTest
## Числа подгонки мира вне боя (аудит В5): из data/tuning.json, нет числа — ошибка загрузки.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func test_numbers_come_from_data() -> void:
	var d: Dictionary = ArcData.load_json(Tuning.FILE)
	assert_eq(Rules.NEAR_CELLS, int(d["near_cells"]))
	assert_eq(Actions.FOLLOW_DISTANCE, int(d["follow_distance"]))
	assert_eq(Dialogues.LIE_EXPOSE_MINUTES, int(d["lie_expose_minutes"]))
	assert_eq(Perception.HEAR_FRAGMENT, int(d["hear_fragment"]))
	assert_eq(Perception.INVESTIGATE_MINUTES, int(d["investigate_minutes"]))


func test_missing_number_is_an_error() -> void:
	var d: Dictionary = ArcData.load_json(Tuning.FILE)
	d.erase("near_cells")
	ArcData.overlay[Tuning.FILE] = d
	var errors: Array[String] = []
	Tuning.load_arc(errors)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "near_cells")
