extends GutTest
## Аудит звука 23.12.2026 (#551): чьего ползунка слушается звук, где звук молчит и что его вызывает.

const Sound = preload("res://scenes/death_sound.gd")
const WatchFeedback = preload("res://scenes/watch_feedback.gd")


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.life.reload()
	Sfx.played.clear()
	Sfx._last_ms.clear()


func after_each() -> void:
	WorldState.combat = {}
	World.skipping = false
	Sfx._death = false
	Clock.running = false


func test_death_sounds_follow_their_sliders() -> void:
	var sound: Node = Sound.new()
	add_child_autofree(sound)
	sound.setup(DeathShow.conf().memory, DeathShow.conf().dying)
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(sound._bus)), &"Ambience", "воздух — «Окружение»")
	assert_eq(sound._motif.bus, &"Effects", "звук возврата — «Звуки»")
	sound.cue("strike")
	assert_eq(sound._voices[0].bus, &"Effects", "удар — «Звуки»")
	sound.cue("gasp")
	assert_eq(sound._voices[1].bus, &"Voices", "вдох — «Голоса»")


func test_video_sound_follows_the_effects_slider() -> void:
	var video: VideoStreamPlayer = VideoStreamPlayer.new()
	add_child_autofree(video)
	assert_eq(video.bus, &"Effects")


func test_camp_life_is_ambience() -> void:
	for e: Variant in Sfx.data["events"]:
		if str(e).begins_with("life_") or str(e).begins_with("nature_") or str(e).begins_with("gear_"):
			assert_eq(str(Sfx.event_info(str(e))["bus"]), "Ambience", str(e))


func test_window_is_touched_only_when_its_settings_change() -> void:
	Display.screen_changed()
	assert_false(Display.screen_changed(), "ничего не сменилось — окно не трогаем")
	var was: String = Settings.window_mode
	Settings.window_mode = "borderless" if was != "borderless" else "windowed"
	assert_true(Display.screen_changed(), "сменился режим")
	Settings.window_mode = was
	assert_true(Display.screen_changed())


func test_camp_sound_leaves_in_menu_and_death_and_comes_back() -> void:
	Sfx._on_ticked()
	assert_ne(Sfx._amb_event, "", "в лагере — фон")
	var menu: StartMenu = StartMenu.new()
	add_child(menu)
	Sfx._process(0.0)
	assert_eq(Sfx._amb_event, "", "в меню лагеря не слышно")
	menu.free()
	Sfx._on_ticked()
	assert_ne(Sfx._amb_event, "", "вернулись — вернулся")
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	Sfx._death = true
	show.phase = DeathShow.Phase.DYING
	Sfx._process(0.0)
	assert_eq(Sfx._amb_event, "", "показ смерти")
	Sfx._on_ticked()
	assert_eq(Sfx._amb_event, "", "и шаг мира после отката его не будит")
	show.phase = DeathShow.Phase.IDLE
	Sfx._on_ticked()
	assert_ne(Sfx._amb_event, "")


func test_black_screen_is_quiet_but_waking_is_heard() -> void:
	World.skipping = true
	assert_false(Sfx.play_step("step_npc", WorldState.noah_cell(), true), "шаги под чёрным экраном")
	assert_false(Sfx.play("coins"))
	assert_true(Sfx.play("wake"), "пробуждение слышно")
	assert_true(Sfx.play("alarm"), "тревога слышна")
	World.skipping = false
	assert_true(Sfx.play("coins"))


func test_fright_gasps_and_drops() -> void:
	Perception.startled.emit("bread")
	assert_eq(Sfx.played, ["startle", "drop"] as Array[String])


func test_no_double_sound_on_back_and_catch() -> void:
	var sounds: MenuSounds = MenuSounds.new()
	add_child_autofree(sounds)
	var back: Button = Button.new()
	add_child_autofree(back)
	sounds.attach(back, "back")
	back.pressed.emit()
	assert_eq(sounds.last, "back")
	assert_false(Sfx.played.has("ui_click"), "у «Назад» свой звук")
	var plain: Button = Button.new()
	add_child_autofree(plain)
	sounds.attach(plain)
	plain.pressed.emit()
	assert_has(Sfx.played, "ui_click", "без своего файла — общий щелчок")
	Sfx.played.clear()
	var feedback: WatchFeedback = WatchFeedback.new()
	feedback.caught("yon", "x")
	assert_false(Sfx.played.has("watch_call"), "поимку озвучивает caught")


func test_dead_body_falls_after_the_blow() -> void:
	WorldState.combat = {"units": {"g1": {"x": 4, "y": 6, "kind": "goblin"}}}
	Sfx._combat_word("убит", "g1")
	assert_has(Sfx.played, "kill")
	assert_false(Sfx.played.has("body_fall"), "не сразу")
	await wait_seconds(float(Sfx.event_info("body_fall")["delay"]) + 0.2)
	assert_has(Sfx.played, "body_fall")


func test_fight_steps_follow_the_figure() -> void:
	WorldState.combat = {"units": {"g1": {"x": 4, "y": 6, "kind": "goblin", "armor": "none"}, "k1": {"x": 9, "y": 9, "armor": "plate"}}}
	var steps: FightSteps = FightSteps.new()
	assert_false(steps.moved("g1", Vector3(4.0, 0.0, 6.0)), "стоит")
	assert_false(steps.moved("g1", Vector3(4.4, 0.0, 6.0)), "ещё не шаг")
	assert_true(steps.moved("g1", Vector3(4.8, 0.0, 6.0)), "прошла шаг")
	assert_eq(Sfx.played.back(), "step_npc")
	assert_false(steps.moved("g1", Vector3(12.0, 0.0, 6.0)), "переставили — не шаг")
	Sfx._last_ms.clear()
	steps.moved(Combat.NOAH, Vector3(1.0, 0.0, 1.0))
	assert_true(steps.moved(Combat.NOAH, Vector3(1.8, 0.0, 1.0)))
	assert_eq(Sfx.played.back(), Sfx.gait_event(), "Ной — своей походкой")
	Sfx.played.clear()
	Sfx._last_ms.clear()
	steps.moved("k1", Vector3(9.0, 0.0, 9.0))
	steps.moved("k1", Vector3(9.9, 0.0, 9.0))
	assert_has(Sfx.played, "gear_plate", "доспех звякает")


func test_levels_belong_to_real_files_and_reach_the_player() -> void:
	var names: Dictionary = {}
	for e: Variant in Sfx.files:
		for path: Variant in Sfx.files[e]:
			names[str(path).get_file()] = true
	assert_gt(Sfx.levels.size(), 0)
	for f: Variant in Sfx.levels:
		assert_true(names.has(str(f)), "лишняя поправка — запусти tools/sound_levels.py: %s" % f)
		assert_between(float(Sfx.levels[f]), -10.0, 10.0)
	Sfx.files = {"coins": Sfx.files["coins"].slice(0, 1)}
	var file: String = str(Sfx.files["coins"][0]).get_file()
	Sfx.levels = {file: -6.0}
	for p: AudioStreamPlayer in Sfx._pool:
		p.stop()
	Sfx.play("coins")
	assert_almost_eq(Sfx._pool[0].volume_db, float(Sfx.event_info("coins")["volume_db"]) - 6.0, 0.001)


func test_rebuilt_world_view_is_not_held() -> void:
	var view: WorldView = WorldView.new()
	Sfx._view = view
	view.free()
	Sfx._process(0.0)
	assert_eq(Sfx.fight._last.size(), 0, "старой сцены нет — шагов нет, ошибок тоже")
