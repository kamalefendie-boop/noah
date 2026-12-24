extends GutTest
## Звук отвечает на место и состояние Ноя (#559): стены, стресс, опасность, рана, возврат, порядок громкости.

const CAMP: Dictionary = {"stage": "normal", "inside": false, "fight": false, "hush": false, "alert": false,
		"watched": false, "night": false}

var mood: SoundMood


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	mood = Sfx.mood
	mood.reload()
	Sfx.set_process(false)
	Sfx.played.clear()
	Sfx._last_ms.clear()


func after_each() -> void:
	mood.calm()
	Sfx.set_process(true)
	Sfx._death = false
	Clock.running = false
	WorldState.combat = {}


func _now(changes: Dictionary) -> Dictionary:
	var out: Dictionary = CAMP.duplicate()
	out.merge(changes, true)
	return out


func _want(changes: Dictionary) -> Dictionary:
	return SoundMood.wanted(mood.data, _now(changes))


# --- шины ---

func test_mood_buses_end_in_the_player_sliders() -> void:
	var into: Dictionary = {"Outside": "Ambience", "MusicMood": "Music", "WallEffects": "Effects", "WallVoices": "Voices",
			"WallAmbience": "Outside"}
	for bus: String in into:
		var i: int = AudioServer.get_bus_index(bus)
		assert_gt(i, 0, bus)
		assert_eq(str(AudioServer.get_bus_send(i)), str(into[bus]), bus)
		assert_lt(AudioServer.get_bus_index(str(into[bus])), i, "шина смешивается после своих: " + bus)


func test_limiter_guards_the_common_bus() -> void:
	var found: bool = false
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			found = AudioServer.is_bus_effect_enabled(0, i)
	assert_true(found)


# --- стены ---

func test_route_by_walls() -> void:
	assert_eq(SoundMood.route("Effects", "", "", true), "Effects", "оба на улице")
	assert_eq(SoundMood.route("Effects", "", "", false), "Effects", "на улице стена не глушит")
	assert_eq(SoundMood.route("Effects", "", "tent", false), "WallEffects", "шаги в палатке, Ной снаружи")
	assert_eq(SoundMood.route("Voices", "tent", "", false), "WallVoices", "голос снаружи, Ной внутри")
	assert_eq(SoundMood.route("Voices", "tent", "other", false), "WallVoices", "соседняя палатка")
	assert_eq(SoundMood.route("Voices", "", "tent", true), "Voices", "через открытый проём — ясно")
	assert_eq(SoundMood.route("Ambience", "tent", "tent", true), "Ambience", "в одной палатке")
	assert_eq(SoundMood.route("Ambience", "", "", true), "Outside")
	assert_eq(SoundMood.route("Ambience", "tent", "", false), "Outside", "улица глохнет своей шиной")
	assert_eq(SoundMood.route("Ambience", "", "tent", false), "WallAmbience", "храп за полотном")


func test_rooms_of_the_game_camp_muffle() -> void:
	TestKit.reset(12345, true)
	mood._arc = "?"
	var rooms: Dictionary = ArcData.map().get("rooms", {})
	assert_gt(rooms.size(), 5, "в лагере есть палатки")
	var first: String = str(rooms.keys()[0])
	var c: Variant = rooms[first][0]
	var cell: Vector2i = c if c is Vector2i else Vector2i(int(c[0]), int(c[1]))
	assert_eq(mood.room_of(cell), first)
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	assert_eq(mood.bus_at("Effects", WorldView.cell_center(cell)), "Effects", "рядом внутри — ясно")
	assert_eq(mood.bus_at("Effects", WorldView.cell_center(cell + Vector2i(0, 40))), "WallEffects", "далеко снаружи — глухо")
	assert_true(bool(mood.read("camp")["inside"]))
	assert_lt(float(_want({"inside": true})["outside_hz"]), 2000.0, "улица глохнет")


# --- стресс, опасность ---

func test_stress_stages_grow() -> void:
	var before: Dictionary = _want({})
	assert_eq(float(before["outside_db"]), 0.0, "норма — всё как есть")
	for stage: String in ["tremor", "nightmares", "edge"]:
		var now: Dictionary = _want({"stage": stage})
		assert_true(float(now["outside_db"]) <= float(before["outside_db"]) and float(now["outside_hz"]) <= float(before["outside_hz"]),
				stage + " не громче прежней")
		before = now
	assert_lt(float(before["outside_hz"]), 4000.0, "на грани лагерь глух")
	for s: Variant in ArcData.stress_data().get("stages", []):
		var id: String = str((s as Dictionary)["id"])
		assert_true(id == "normal" or (mood.data["stages"] as Dictionary).has(id), "стадия в данных: " + id)


func test_heart_by_stage() -> void:
	var d: Dictionary = mood.data
	assert_false(SoundMood.heart_beats(d, _now({"fight": true})), "норма — не слышно")
	assert_false(SoundMood.heart_beats(d, _now({"stage": "tremor"})))
	assert_true(SoundMood.heart_beats(d, _now({"stage": "tremor", "hush": true})), "дрожь — в опасности")
	assert_false(SoundMood.heart_beats(d, _now({"stage": "tremor", "night": true})))
	assert_true(SoundMood.heart_beats(d, _now({"stage": "nightmares", "night": true})), "кошмары — и ночью")
	assert_true(SoundMood.heart_beats(d, _now({"stage": "edge"})), "на грани — всегда")


func test_heart_is_played_and_waits_for_the_clock() -> void:
	mood._now = _now({"stage": "edge"})
	mood._heart(1.0)
	assert_eq(Sfx.played, [] as Array[String], "часы стоят — тихо")
	Clock.running = true
	mood._heart(0.1)
	assert_eq(Sfx.played, ["noah_heart"] as Array[String])
	mood._heart(0.1)
	assert_eq(Sfx.played.size(), 1, "между ударами — пауза")


func test_hush_and_alert_take_the_music() -> void:
	assert_lt(float(_want({"hush": true})["music_db"]), -30.0, "крадётся где нельзя")
	assert_eq(float(_want({"hush": true, "tense": true})["music_db"]), 0.0, "тревожная слышна и там (#576)")
	assert_lt(float(_want({"alert": true})["outside_db"]), float(_want({"hush": true})["outside_db"]) - 6.0, "заметили — провал")
	assert_eq(float(_want({"fight": true})["music_db"]), 0.0, "в бою музыка боя")


func test_hush_reads_sneaking_in_a_forbidden_place() -> void:
	var bad: Vector2i = Vector2i(-1, -1)
	var good: Vector2i = Vector2i(-1, -1)
	for y: int in ArcData.map_size().y:
		for x: int in ArcData.map_size().x:
			var cell: Vector2i = Vector2i(x, y)
			if not Grid.is_walkable(cell):
				continue
			if Perception.access_at(cell) == "allowed":
				good = cell
			else:
				bad = cell
	assert_ne(bad, Vector2i(-1, -1))
	WorldState.noah_x = bad.x
	WorldState.noah_y = bad.y
	WorldState.sneak = true
	assert_true(bool(mood.read("camp")["hush"]))
	WorldState.sneak = false
	assert_false(bool(mood.read("camp")["hush"]), "идёт открыто")
	WorldState.sneak = true
	WorldState.noah_x = good.x
	WorldState.noah_y = good.y
	assert_false(bool(mood.read("camp")["hush"]), "здесь можно")


func test_background_falls_fast_and_returns_slowly() -> void:
	var down: float = 0.0
	mood.duck(-12.0, 1.0)
	while mood.outside_db > -11.9 and down < 5.0:
		mood.advance(0.02, "camp")
		down += 0.02
	assert_lt(down, 0.4, "провал быстрый")
	mood.duck_left = 0.0
	var up: float = 0.0
	while mood.outside_db < -0.1 and up < 20.0:
		mood.advance(0.02, "camp")
		up += 0.02
	assert_gt(up, 1.0, "возврат медленный")
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Outside")), mood.outside_db, 0.01, "дошло до шины")


func test_important_sound_ducks_the_background() -> void:
	assert_true(Sfx.play("alarm"))
	assert_gt(mood.duck_left, 0.3)
	mood.calm()
	Sfx.play("coins")
	assert_eq(mood.duck_left, 0.0, "обычный звук фон не трогает")


# --- рана ---

func test_heavy_wound_deafens_for_a_moment() -> void:
	assert_true(SoundMood.heavy("ранен", 2), "осталась последняя")
	assert_false(SoundMood.heavy("ранен", 1), "лёгкая")
	assert_true(SoundMood.heavy("в спину", 3))
	assert_false(SoundMood.heavy("ранен", 4), "смерть — свой показ")
	var w: Dictionary = mood.data["wound"]
	assert_eq(SoundMood.wound_hz(w, 0.0), SoundMood.OPEN_HZ, "сначала удар")
	assert_lt(SoundMood.wound_hz(w, 0.2), 1000.0, "мир глохнет")
	assert_eq(SoundMood.wound_hz(w, 5.0), -1.0, "и возвращается")
	WorldState.noah_wounds = 2
	Sfx._combat_word("ранен", Combat.NOAH)
	mood.advance(0.2, "combat")
	assert_true(AudioServer.is_bus_effect_enabled(0, 0))
	for i: int in 20:
		mood.advance(0.1, "combat")
	assert_false(AudioServer.is_bus_effect_enabled(0, 0), "фильтр выключен")


func test_death_and_menu_clear_everything() -> void:
	mood._now = _now({"stage": "edge"})
	mood.hurt()
	mood.advance(0.2, "combat")
	mood.advance(0.1, "death")
	assert_false(AudioServer.is_bus_effect_enabled(0, 0))
	assert_eq(mood.outside_db, 0.0)
	assert_eq(mood.outside_hz, SoundMood.OPEN_HZ)


# --- возврат ---

## Глаза распахнулись, и уже день (#522): лагерь слышен сразу, музыка ждёт.
func test_abrupt_return_has_no_silence() -> void:
	mood.awake()
	Sfx._on_ticked()
	assert_eq(mood.silence_left, 0.0)
	assert_ne(Sfx._amb_event, "", "лагерь слышен сразу")
	assert_eq(Sfx._music_event, "", "музыка ждёт")
	mood.advance(0.1, "camp")
	assert_gt(mood.outside_db, 6.0, "после черноты день оглушает")
	for i: int in 30:
		mood.advance(0.1, "camp")
	assert_almost_eq(mood.outside_db, float(SoundMood.wanted(mood.data, mood._now)["outside_db"]), 0.01, "и стихает до нормы")
	assert_eq(Sfx.played.count("noah_breath"), 0, "дышит показ, не звук лагеря")


## Показ потом кончился — второй раз тишина не наступает.
func test_end_of_the_show_does_not_silence_a_camp_already_back() -> void:
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	Sfx._death = true
	show.back_in_camp.emit()
	assert_eq(Sfx.music_state(), "camp")
	show.flashback_done.emit()
	assert_eq(mood.silence_left, 0.0, "лагерь не умолкает")
	Sfx._death = true
	show.flashback_done.emit()
	assert_gt(mood.silence_left, 0.0, "мягкий возврат — с тишиной")


func test_return_is_silence_then_the_camp_at_once_then_music() -> void:
	mood.returned()
	Sfx._on_ticked()
	assert_eq(Sfx._amb_event, "", "сначала тишина")
	assert_eq(Sfx._music_event, "", "и без музыки")
	for i: int in 20:
		mood.advance(0.1, "camp")
		Sfx._last_ms.clear()
	assert_eq(Sfx.played.count("noah_breath"), (mood.data["back"]["breaths"] as Array).size(), "слышно дыхание")
	assert_true(mood.sudden)
	Sfx._on_ticked()
	assert_ne(Sfx._amb_event, "", "лагерь вернулся")
	assert_false(mood.sudden)
	assert_eq(Sfx._music_event, "", "музыка ещё ждёт")
	for i: int in 200:
		mood.advance(0.1, "camp")
	Sfx._on_ticked()
	assert_eq(Sfx._music_event, "music_camp")


func test_burst_wakes_busy_people_together() -> void:
	var who: String = ArcData.npc_codes()[0]
	var n: Dictionary = WorldState.npcs[who]
	n["activity"] = "count"
	n["path"] = []
	n["out"] = ""
	n["chase"] = 0
	Sfx.life.burst(1.4)
	assert_between(float(Sfx.life._left[who + ":life_coins"]), 0.0, 1.4)


# --- настоящий микшер ---

func _level(bus: String) -> float:
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 2.0
	var out: int = AudioServer.get_bus_index("Effects")
	AudioServer.add_bus_effect(out, cap)
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(p)
	p.stream = Sfx.load_stream(str(Sfx.files["life_coins"][0]))
	p.bus = bus
	p.play()
	await wait_seconds(0.8)
	var sum: float = 0.0
	var frames: PackedVector2Array = cap.get_buffer(cap.get_frames_available())
	for v: Vector2 in frames:
		sum += v.x * v.x
	p.free()
	AudioServer.remove_bus_effect(out, AudioServer.get_bus_effect_count(out) - 1)
	return 10.0 * log(sum / maxf(1.0, float(frames.size())) + 1e-12) / log(10.0)


func test_wall_really_muffles() -> void:
	var clear: float = await _level("Effects")
	var wall: float = await _level("WallEffects")
	assert_lt(wall, clear - 10.0, "звонкое за стеной: %.1f → %.1f дБ" % [clear, wall])
	assert_gt(wall, -90.0, "но слышно")
