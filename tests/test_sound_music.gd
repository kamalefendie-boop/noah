extends GutTest
## Музыка по состоянию — ночь, тревога, два трека боя — и «моно» (#576).

const PATH: String = "user://test_sound_music.json"


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.mood.reload()
	Sfx.set_process(false)
	Sfx._fight_count = 0
	Sfx._music_event = ""
	Sfx._paused_at.clear()


func after_each() -> void:
	Sfx.mood.calm()
	Sfx.set_process(true)
	WorldState.combat = {}
	Settings.load_from(TestKit.SETTINGS)
	Display.apply_audio()
	SaveFile.remove_all(PATH)


func _go_to(part: String) -> void:
	var from: int = WorldState.step
	for i: int in 48:
		WorldState.step = from + i * 240
		if Clock.day_part(WorldState.step) == part:
			return
	fail_test("нет части суток " + part)


func test_night_has_its_own_music() -> void:
	_go_to("noon")
	assert_eq(Sfx._music_slot("camp"), "music_camp")
	_go_to("night")
	assert_eq(Sfx._music_slot("camp"), "music_night")
	_go_to("deep_night")
	assert_eq(Sfx._music_slot("camp"), "music_night")


func test_every_music_file_is_here() -> void:
	for e: String in ["music_camp", "music_night", "music_tension", "music_combat"]:
		assert_true(Sfx.files.has(e), e)


## Музыка — фоном: тише, чем записана (автор, 24.12.2026, #602).
func test_music_stays_in_the_background() -> void:
	for e: String in ["music_camp", "music_night", "music_combat"]:
		assert_lt(float(Sfx.event_info(e).get("volume_db", 0.0)), -2.0, e)
	assert_eq(Sfx._slot_list("combat"), ["music_combat"], "в бою один трек")


func test_missing_night_track_falls_back_to_camp() -> void:
	_go_to("night")
	Sfx.files.erase("music_night")
	assert_eq(Sfx._music_slot("camp"), "music_camp")


func test_tension_when_noticed_and_holds() -> void:
	var mood: SoundMood = Sfx.mood
	_go_to("noon")
	mood._now = {"alert": true}
	mood._tension(0.1)
	assert_eq(Sfx._music_slot("camp"), "music_tension", "заметили — сразу")
	mood._now = {}
	mood._tension(3.0)
	assert_eq(Sfx._music_slot("camp"), "music_tension", "ещё держится")
	mood._tension(20.0)
	assert_eq(Sfx._music_slot("camp"), "music_camp", "отпустило")


func test_tension_waits_for_a_steady_look() -> void:
	var mood: SoundMood = Sfx.mood
	mood._now = {"watched": true}
	mood._tension(0.5)
	assert_eq(mood.tense_left, 0.0, "мельком — ещё нет")
	mood._now = {}
	mood._tension(0.1)
	mood._now = {"watched": true}
	mood._tension(0.7)
	assert_eq(mood.tense_left, 0.0, "счёт начался заново")
	mood._tension(0.7)
	assert_gt(mood.tense_left, 0.0, "присматриваются")
	mood._now = {"fight": true, "alert": true}
	mood._tension(0.1)
	assert_eq(mood.tense_left, 0.0, "в бою музыка боя")


func test_fights_take_turns_of_tracks() -> void:
	Sfx.data = Sfx.data.duplicate(true)  # данные общие: правим свою копию
	(Sfx.data["music"] as Dictionary)["combat"] = ["music_combat", "music_night"]  # список — на будущее: сейчас трек один (#602)
	var heard: Array[String] = []
	for i: int in 3:
		WorldState.combat = {"x": 1}
		Sfx._on_ticked()
		heard.append(Sfx._music_event)
		Sfx._on_ticked()
		assert_eq(Sfx._music_event, heard[i], "посреди боя трек не меняется")
		WorldState.combat = {}
		Sfx._on_ticked()
	assert_eq(heard, ["music_combat", "music_night", "music_combat"] as Array[String])


func test_camp_music_returns_from_the_same_place() -> void:
	Sfx._set_loop(Sfx._music, "_music_event", "music_camp")
	await wait_seconds(2.2)
	Sfx._set_loop(Sfx._music, "_music_event", "music_tension")
	assert_gt(float(Sfx._paused_at.get("music_camp", 0.0)), 0.1, "место запомнено")
	Sfx._set_loop(Sfx._music, "_music_event", "music_camp")
	await wait_seconds(1.9)
	assert_eq(str(Sfx._music.get_meta("event")), "music_camp", "быстрая смена туда и обратно")
	assert_false(Sfx._paused_at.has("music_tension"), "тревога — каждый раз с начала")


func test_frequent_sounds_have_variants() -> void:
	for e: String in ["watch_call", "throw_stone", "stun", "pin", "break_free", "exhausted", "combat_start", "combat_end"]:
		assert_gt((Sfx.files.get(e, []) as Array).size(), 2, e)


# --- моно ---

func test_mono_is_saved_and_off_by_default() -> void:
	SaveFile.remove_all(PATH)
	Settings.load_from(PATH)
	assert_false(Settings.mono)
	Settings.mono = true
	Settings.save()
	Settings.mono = false
	Settings.load_from(PATH)
	assert_true(Settings.mono)


func test_mono_switch_in_the_settings_page() -> void:
	Settings.load_from(PATH)
	var page: PausePage = PausePage.new()
	add_child_autofree(page)
	page.refresh()
	assert_false(page.mono.button_pressed)
	page.mono.button_pressed = true
	assert_true(Settings.mono)


## Громкость левого и правого уха на общей шине Effects → Master нельзя смотреть при музыке, поэтому
## эффект меряется на своей шине: копия того, что стоит на Master.
func _ears(mono: bool) -> Vector2:
	var bus: int = AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "MonoTest")
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectStereoEnhance:
			AudioServer.add_bus_effect(bus, AudioServer.get_bus_effect(0, i))
			AudioServer.set_bus_effect_enabled(bus, 0, mono)
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, cap)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = 44100
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(44100 * 2)
	for i: int in 22050:  # тон только в левом
		bytes.encode_s16(i * 4, int(sin(i * 0.06) * 12000.0))
	wav.data = bytes
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(p)
	p.stream = wav
	p.bus = "MonoTest"
	p.play()
	await wait_seconds(0.8)
	var sum: Vector2 = Vector2.ZERO
	for v: Vector2 in cap.get_buffer(cap.get_frames_available()):
		sum += v * v
	p.free()
	AudioServer.remove_bus(bus)
	return sum


func test_mono_really_reaches_both_ears() -> void:
	var stereo: Vector2 = await _ears(false)
	assert_gt(stereo.x, stereo.y * 100.0, "обычно — только слева")
	var mono: Vector2 = await _ears(true)
	assert_gt(mono.y, 0.01)
	assert_almost_eq(mono.x / maxf(mono.y, 0.0001), 1.0, 0.05, "моно — поровну")


func test_mono_turns_on_the_bus_and_centers_places() -> void:
	Settings.mono = true
	Display.apply_audio()
	assert_eq(SoundEar.panning(), 0.0)
	var on: bool = false
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectStereoEnhance:
			on = AudioServer.is_bus_effect_enabled(0, i)
	assert_true(on)
	Settings.mono = false
	Display.apply_audio()
	assert_gt(SoundEar.panning(), 0.5)
