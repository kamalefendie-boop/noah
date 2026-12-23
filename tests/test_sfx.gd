extends GutTest
## Звук (#334): файл по имени события — и он играет; каталог событий сходится с кодом и шинами.

const DIR: String = "user://test_sfx"


func _dir() -> String:
	return "%s_%d" % [DIR, OS.get_process_id()]


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.played.clear()


func after_each() -> void:
	var d: String = _dir()
	if DIR != "" and d.begins_with("user://test_sfx_"):
		for path: String in Sfx._walk(d):
			DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(d.path_join("effects"))
		DirAccess.remove_absolute(d)
	Sfx.reload()


## Короткий тихий WAV (8 кГц, моно, 16 бит).
func _write_wav(path: String) -> void:
	var samples: int = 80
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + samples * 2)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(8000)
	f.store_32(16000)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(samples * 2)
	for i: int in range(samples):
		f.store_16(0)
	f.close()


func test_event_of_reads_names() -> void:
	assert_eq(Sfx.event_of("res://assets/sound/effects/step_walk.ogg"), "step_walk")
	assert_eq(Sfx.event_of("res://assets/sound/effects/step_walk_02.ogg"), "step_walk")
	assert_eq(Sfx.event_of("res://assets/sound/effects/hit_flesh_3.wav.import"), "hit_flesh")
	assert_eq(Sfx.event_of("res://assets/sound/voices/voice_horst_01.mp3"), "voice_horst")
	assert_eq(Sfx.event_of("res://assets/sound/README.md"), "", "не звук")
	assert_eq(Sfx.event_of("res://assets/sound/effects/kill.OGG"), "kill", "расширение в любом регистре")


func test_report_sorts_files() -> void:
	var events: Dictionary = {"step_walk": {}, "kill": {}}
	var found: Dictionary = {
		"step_walk": ["res://a/step_walk_01.ogg", "res://a/step_walk_02.ogg"],
		"stepwalk": ["res://a/stepwalk.ogg"],
		"voice_horst": ["res://v/voice_horst.ogg"],
	}
	var r: Dictionary = Sfx.report(found, events, ["step_walk_01.ogg"])
	assert_eq(r["ready"], ["step_walk"] as Array[String])
	assert_eq(r["silent"], ["kill"] as Array[String])
	assert_eq(r["stray"], ["res://a/stepwalk.ogg"] as Array[String], "голос человека — не лишний")
	assert_eq((r["unlicensed"] as Array).size(), 3)


func test_licensed_files_skip_header() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())
	var csv: String = _dir().path_join("LICENSES.csv")
	var f: FileAccess = FileAccess.open(csv, FileAccess.WRITE)
	f.store_string("file,source,license,link,date\neffects/kill.ogg,freesound,CC0,https://x,2026-12-18\n")
	f.close()
	assert_eq(Sfx.licensed_files(csv), ["kill.ogg"] as Array[String])
	DirAccess.remove_absolute(csv)
	assert_eq(Sfx.licensed_files(csv), [] as Array[String], "нет файла — пусто")


func test_catalog_matches_code_and_buses() -> void:
	var events: Dictionary = Sfx.data.get("events", {})
	assert_gt(events.size(), 30)
	for e: Variant in events:
		var bus: String = str((events[e] as Dictionary).get("bus", ""))
		assert_gt(AudioServer.get_bus_index(bus), 0, "%s: шина %s" % [e, bus])
		assert_ne(str((events[e] as Dictionary).get("what", "")), "", "%s: что это" % e)
	for section: String in ["combat_words", "actions", "commands", "music"]:
		var map: Dictionary = Sfx.data.get(section, {})
		assert_false(map.is_empty(), section)
		for k: Variant in map:
			for e: Variant in (map[k] if map[k] is Array else [map[k]]):  # у музыки — и список треков (#576)
				assert_true(events.has(e), "%s → %s есть в событиях" % [k, e])
	for e: String in ["step_walk", "step_run", "step_sneak", "step_npc", "caught", "alarm", "startle",
			"combat_start", "combat_end", "ui_click", "ui_quill", "ui_chain", "ui_card", "ui_journal_open",
			"ui_journal_close", "wake", "relief", "breakdown", "death_thud", "death_ring", "voice", "amb_camp"]:
		assert_true(events.has(e), "событие из кода в каталоге: " + e)


func test_missing_file_is_silent() -> void:
	Sfx.files = {}
	assert_false(Sfx.play("kill"))
	assert_false(Sfx.play("no_such_event"))
	assert_eq(Sfx.played.size(), 0)


func test_put_file_and_it_plays() -> void:
	var d: String = _dir().path_join("effects")
	DirAccess.make_dir_recursive_absolute(d)
	_write_wav(d.path_join("kill_01.wav"))
	_write_wav(d.path_join("kill_02.wav"))
	Sfx.files = Sfx.scan(_dir())
	assert_eq((Sfx.files["kill"] as Array).size(), 2, "два варианта")
	assert_true(Sfx.play("kill"))
	assert_eq(Sfx.played, ["kill"] as Array[String])
	Sfx._combat_word("убит")
	assert_eq(Sfx.played.size(), 2, "слово боя → событие")


func test_cooldown_and_simulation_stay_quiet() -> void:
	var d: String = _dir().path_join("effects")
	DirAccess.make_dir_recursive_absolute(d)
	_write_wav(d.path_join("step_walk.wav"))
	Sfx.files = Sfx.scan(_dir())
	assert_true(Sfx.play("step_walk"))
	var cooldown: int = int(Sfx.event_info("step_walk").get("cooldown_ms", 0))
	if cooldown > 0:
		assert_false(Sfx.play("step_walk"), "пауза между повторами")
	RunState.simulating = true
	Sfx._last_ms.clear()
	assert_false(Sfx.play("step_walk"), "проигрыш без графики молчит")
	RunState.simulating = false


func test_prefix_picks_longest() -> void:
	assert_eq(Sfx._by_prefix("commands", "cthrow:stone,3,4"), "throw_stone")
	assert_eq(Sfx._by_prefix("commands", "cthrow:knife,3,4"), "throw_knife")
	assert_eq(Sfx._by_prefix("commands", "move:1,2"), "")


func test_loops_set_by_code() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())
	var path: String = _dir().path_join("amb_camp.wav")
	_write_wav(path)
	var wav: AudioStreamWAV = Sfx.loop_stream(Sfx.load_stream(path)) as AudioStreamWAV
	assert_not_null(wav)
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "фон по кругу без галочки")
	assert_gt(wav.loop_end, 0)


func test_flashback_keeps_only_its_own_sound() -> void:
	for event: String in ["death_thud", "death_ring", "music_death"]:
		assert_false(Sfx.files.has(event), "флешбек озвучен звуком возврата, поверх ничего: " + event)
	assert_true(ResourceLoader.exists(DeathShow.motif_path()), "звук возврата на месте")


func test_music_silent_in_death_show_and_back_after() -> void:
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	Sfx._death = true
	show.phase = DeathShow.Phase.DYING
	Sfx._on_ticked()
	assert_eq(Sfx._music_event, "music_death", "показ смерти: музыка лагеря уходит")
	show.phase = DeathShow.Phase.IDLE
	Sfx._on_ticked()
	assert_eq(Sfx._music_event, "music_camp", "показа нет — музыка возвращается")


func test_music_leaves_in_main_menu_without_world_steps() -> void:
	Sfx._on_ticked()
	assert_eq(Sfx._music_event, "music_camp")
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	Sfx._process(0.0)
	assert_eq(Sfx._music_event, "music_menu", "в меню музыка игры не звучит")
