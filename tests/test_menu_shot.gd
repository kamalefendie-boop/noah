extends GutTest
## Стоп-кадр сохранения рядом с портретом (#340, #347): нет кадра — один портрет; высота меню не меняется.


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.shot_path()))
	SaveFile.remove_all(TestKit.SAVE_PATH)
	TestKit.reset()


func _menu() -> StartMenu:
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	return m


func test_shot_stands_beside_the_portrait_without_growing_the_menu() -> void:
	assert_true(LoopManager.save())
	var plain: StartMenu = _menu()
	var height: float = plain._frame.get_combined_minimum_size().y
	assert_false(plain.shot.visible, "кадра нет — портрет")
	var img: Image = Image.create(384, 216, false, Image.FORMAT_RGB8)
	img.fill(Color.DARK_RED)
	img.save_png(LoopManager.shot_path())
	var m: StartMenu = _menu()
	assert_true(m.shot.visible, "есть кадр — он виден")
	assert_true(m._portrait.is_visible_in_tree(), "лицо Ноя остаётся")
	assert_true((m.shot.get_parent() as Control).visible)
	assert_eq(m._frame.get_combined_minimum_size().y, height, "высота меню от кадра не зависит")
