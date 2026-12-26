extends GutTest
## Выход в меню (#321): «Продолжить» начинает жизнь с последнего возврата — мир и память Ноя как в тот
## миг; выход из игры сохраняет миг выхода. Главное меню: настройки, строка о сохранении.


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.checkpoint_path()))


func after_each() -> void:
	LoopManager.booted = false
	SaveFile.remove_all(TestKit.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.checkpoint_path()))
	TestKit.reset()


func test_menu_exit_returns_world_and_memory_to_the_return_point() -> void:
	var step0: int = WorldState.step
	var life0: int = Head.life
	LoopManager.world_restored.emit({"reason": "death"})  # возврат к жизни — точка
	assert_true(FileAccess.file_exists(LoopManager.checkpoint_path()))
	for i: int in range(40):
		World.step()
	Head.seen_deeds["sivy.theft"] = true  # Ной узнал что-то за эту жизнь
	LoopManager.save()
	assert_true(LoopManager.leave_to_menu())
	WorldState.step = 1  # в памяти процесса — не то, что в файле
	assert_true(LoopManager.try_continue())
	assert_eq(WorldState.step, step0, "мир — как в миг возврата")
	assert_eq(Head.life, life0)
	assert_false(Head.seen_deeds.has("sivy.theft"), "память — как в миг возврата")
	var bak: Dictionary = SaveFile.read(LoopManager.save_path + ".bak", false)
	assert_true(bak.is_empty() or int((bak["world"] as Dictionary)["step"]) == step0, "в .bak — не миг выхода")


func test_menu_exit_keeps_the_end_of_the_arc() -> void:
	LoopManager.world_restored.emit({"reason": "death"})  # точка: арка ещё идёт
	LoopManager.booted = true
	LoopManager.arc_end("ambush")
	assert_true(LoopManager.leave_to_menu())
	WorldState.arc_outcome = ""
	Head.chronicle.clear()
	assert_true(LoopManager.try_continue())
	assert_eq(WorldState.arc_outcome, "ambush", "конец арки на месте")
	assert_eq(Head.chronicle.size(), 1)


func test_quit_keeps_the_moment() -> void:
	LoopManager.world_restored.emit({"reason": "death"})
	for i: int in range(40):
		World.step()
	var now: int = WorldState.step
	assert_true(LoopManager.save())
	WorldState.step = 1
	assert_true(LoopManager.try_continue())
	assert_eq(WorldState.step, now, "выход из игры — с того же мига")


func test_load_does_not_move_the_point_and_no_point_saves_the_moment() -> void:
	assert_false(LoopManager.leave_to_menu(), "точки нет — сохраняем миг, как раньше")
	assert_true(FileAccess.file_exists(LoopManager.save_path))
	LoopManager.world_restored.emit({"reason": "load"})
	assert_false(FileAccess.file_exists(LoopManager.checkpoint_path()), "загрузка точку не пишет")


func test_start_menu_settings_and_summary() -> void:
	LoopManager.save()
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	assert_eq(menu.settings_button.text, "Настройки")
	assert_true(StartMenu.save_summary().begins_with("Жизнь %d · " % Head.life))
	menu.settings_button.pressed.emit()
	assert_true(menu.settings_open())
	assert_false("to_menu" in menu.settings, "у настроек нет выхода (#328)")
	menu.close_settings()
	assert_false(menu.settings_open())
