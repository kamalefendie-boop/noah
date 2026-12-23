extends GutTest
## Живое меню (#347): свет фона и лицо Ноя — из сохранения, один и тот же первый миг, глаза при «Продолжить».

const Camp = preload("res://scenes/menu/background.gd")


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)


func after_each() -> void:
	SaveFile.remove_all(TestKit.SAVE_PATH)
	LoopManager.booted = false
	TestKit.reset()


func _saved(step: int, stress: int = 0, top: int = -1) -> void:
	var data: Dictionary = LoopManager.save_data()
	(data["world"] as Dictionary)["step"] = step
	(data["head"] as Dictionary)["stress"] = stress
	(data["head"] as Dictionary)["top_stage"] = top
	SaveFile.write(LoopManager.save_path, data)


func test_every_part_of_the_day_has_its_picture() -> void:
	assert_eq(Camp.saved_part(), Camp.NO_SAVE, "сохранения нет — вечер")
	for hour: int in Clock.DAY_PART_STARTS:
		_saved(Clock.time_to_step(2, hour, 0))
		var part: String = Camp.saved_part()
		assert_eq(part, Clock.day_part(Clock.time_to_step(2, hour, 0)))
		assert_true(Camp.SHOTS.has(part), part)
		assert_true(ResourceLoader.exists(str(Camp.SHOTS[part])), part)
	SaveFile.write(LoopManager.save_path, {"world": {"step": "???"}})
	assert_eq(Camp.saved_part(), Camp.NO_SAVE, "негодный файл — вечер, без ошибок")


func test_backdrop_starts_from_the_same_moment() -> void:
	assert_true(ResourceLoader.exists(str(MenuBackdrop.data()["background"])))
	var packed: PackedScene = load(str(MenuBackdrop.data()["background"])) as PackedScene
	for i: int in 2:
		var camp: Camp = packed.instantiate() as Camp
		add_child_autofree(camp)
		assert_eq(camp.time, 0.0)
		camp.advance(2.0)
		assert_eq(float((camp.material as ShaderMaterial).get_shader_parameter("t")), 2.0)


func test_calm_setting_stops_the_camera() -> void:
	var was: bool = Settings.calm_flashback
	Settings.calm_flashback = true
	var camp: Camp = (load(str(MenuBackdrop.data()["background"])) as PackedScene).instantiate() as Camp
	add_child_autofree(camp)
	camp.advance(9.0)
	assert_eq((camp.material as ShaderMaterial).get_shader_parameter("drift") as Vector2, Vector2.ZERO)
	Settings.calm_flashback = was


func test_face_follows_the_saved_stress_and_the_top_stage() -> void:
	assert_eq(StartMenu.saved_face(), "normal")
	var stages: Array = Growth.stages
	for i: int in range(stages.size()):
		_saved(100, int((stages[i] as Dictionary)["from"]))
		assert_eq(StartMenu.saved_face(), str((stages[i] as Dictionary)["id"]))
	_saved(100, 0, stages.size() - 1)
	assert_eq(StartMenu.saved_face(), str((stages[-1] as Dictionary)["id"]), "стадия не откатывается")


func test_only_continue_opens_the_eyes() -> void:
	for fresh: bool in [true, false]:
		var fade: ScreenFade = ScreenFade.new()
		add_child_autofree(fade)
		var menu: StartMenu = StartMenu.new()
		menu.fade = fade
		add_child_autofree(menu)
		menu._begin(fresh, false)
		assert_eq(fade.eyes, not fresh)
		fade.from_black()
		assert_false(fade.eyes, "один раз")
		assert_false(fade.lids.visible)


func test_column_fits_the_smallest_window() -> void:
	_saved(100)
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	await wait_process_frames(2)
	assert_lte(menu._frame.get_combined_minimum_size().y, 648.0)
