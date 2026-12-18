extends GutTest
## Общий слой (#371): палитра и бумага поверх всей игры — автозагрузка, выше всех слоёв, мышь не ловит,
## числа из data/grade.json, выключатель «Бумага и цвет» сохраняется в настройках.


func before_each() -> void:
	TestKit.reset()
	Settings.load_from(TestKit.SETTINGS)


func after_each() -> void:
	Settings.paper_grade = true
	var layer: GradeLayer = _layer()
	if layer != null:
		layer.apply_setting()


func _layer() -> GradeLayer:
	return get_tree().root.get_node_or_null("Grade") as GradeLayer


func test_layer_is_on_top_and_ignores_mouse() -> void:
	var layer: GradeLayer = _layer()
	assert_not_null(layer, "автозагрузка Grade")
	var display: CanvasLayer = get_tree().root.get_node("Display") as CanvasLayer
	assert_gt(layer.layer, display.layer, "выше монитора производительности и всего интерфейса")
	assert_eq(layer.rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "клики проходят сквозь слой")
	assert_eq(layer.rect.anchor_right, 1.0)
	assert_eq(layer.rect.anchor_bottom, 1.0)
	assert_not_null(layer.material.get_shader_parameter("lut"))
	assert_not_null(layer.material.get_shader_parameter("paper"))


func test_numbers_come_from_data() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GradeLayer.DATA))
	var layer: GradeLayer = _layer()
	for key: String in GradeLayer.NUMBERS:
		assert_almost_eq(float(layer.material.get_shader_parameter(key)), float(data[key]), 0.0001, key)
	assert_eq(GradeLayer.read_numbers().size(), GradeLayer.NUMBERS.size())


func test_switch_is_saved_and_reset_turns_it_on() -> void:
	assert_true(Settings.paper_grade, "по умолчанию включён")
	Settings.paper_grade = false
	Settings.save()
	Settings.load_from(TestKit.SETTINGS)
	assert_false(Settings.paper_grade, "выключатель сохраняется")
	var layer: GradeLayer = _layer()
	layer.apply_setting()
	assert_false(layer.visible)
	Settings.reset()
	assert_true(Settings.paper_grade, "«Сбросить настройки» включает слой обратно")
	layer.apply_setting()
	assert_true(layer.visible)
