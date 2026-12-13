extends GutTest
## Сохранение через файл: записать, прочитать — тот же мир, та же голова,
## та же запись ввода и те же следующие числа генераторов.


func before_each() -> void:
	TestKit.reset(4242)


## Вложенный файл внутри обычного файла создать нельзя на любой платформе.
func _block_write() -> void:
	LoopManager.save()
	LoopManager.save_path = TestKit.SAVE_PATH.path_join("blocked.json")
	LoopManager.booted = true


func test_failed_save_retries_current_state_once_time_moves() -> void:
	_block_write()
	Head.dirty = true
	LoopManager.save_requested = true
	World.apply_queued()
	assert_push_error("SaveFile: не открыть")
	assert_true(Head.dirty)
	assert_true(LoopManager.save_requested)
	assert_eq(LoopManager.last_autosave_step, -1)

	LoopManager.save_path = TestKit.SAVE_PATH
	World.apply_queued()
	assert_true(LoopManager.save_requested, "пока шаг тот же, повторной записи нет")
	World.step()
	assert_false(Head.dirty)
	assert_false(LoopManager.save_requested)
	assert_eq(LoopManager.last_autosave_step, WorldState.step)
	var saved: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(int(saved["world"]["step"]), WorldState.step, "записан уже новый шаг")


func test_failed_periodic_save_retries_before_next_interval() -> void:
	_block_write()
	assert_eq(WorldState.step % World.AUTOSAVE_EVERY_STEPS, 0)
	World.apply_queued()
	assert_push_error("SaveFile: не открыть")
	assert_true(LoopManager.save_requested)
	LoopManager.save_path = TestKit.SAVE_PATH
	World.step()
	assert_false(LoopManager.save_requested)
	assert_eq(int(SaveFile.read(TestKit.SAVE_PATH)["world"]["step"]), WorldState.step)


func test_failed_death_save_retries_with_post_death_backup() -> void:
	_block_write()
	TestKit.die()
	assert_push_error("SaveFile: не открыть")
	assert_true(LoopManager.save_requested)
	LoopManager.save_path = TestKit.SAVE_PATH
	World.step()
	assert_false(LoopManager.save_requested)
	var saved: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(int(saved["head"]["life"]), 2)
	assert_true(FileAccess.file_exists(TestKit.SAVE_PATH + ".bak"))
	assert_eq(FileAccess.get_sha256(TestKit.SAVE_PATH + ".bak"), FileAccess.get_sha256(TestKit.SAVE_PATH))


func test_save_roundtrip_through_file() -> void:
	World.submit("move:30,30,run")
	TestKit.steps(30)
	TestKit.die("debug")
	World.submit("sneak:on")
	World.submit("move:12,20")
	TestKit.steps(25)
	Rng.head.randi()  # сдвинуть поток головы, чтобы state отличался от seed

	LoopManager.save()
	var fp: String = WorldState.fingerprint()
	var head: Dictionary = Head.to_dict()
	var record: Dictionary = Recorder.to_dict()
	var world_seed: String = Rng.world_seed
	var next_head: int = Rng.head.randi()

	# Испортить всё в памяти.
	WorldState.reset()
	Head.reset()
	Recorder.reset()
	Rng.world_seed = "1"
	Rng.head.seed = 2

	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq_deep(Head.to_dict(), head)
	assert_eq_deep(Recorder.to_dict(), record)
	assert_eq(Rng.world_seed, world_seed)
	assert_eq(Rng.head.randi(), next_head)


func test_previous_version_kept_as_bak() -> void:
	LoopManager.save()
	TestKit.steps(8)
	LoopManager.save()
	var abs_path: String = ProjectSettings.globalize_path(TestKit.SAVE_PATH)
	assert_true(FileAccess.file_exists(abs_path + ".bak"))
	assert_false(FileAccess.file_exists(abs_path + ".tmp"))


func test_broken_main_file_falls_back_to_bak() -> void:
	LoopManager.save()
	TestKit.steps(8)
	LoopManager.save()
	var abs_path: String = ProjectSettings.globalize_path(TestKit.SAVE_PATH)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	f.store_string("{обрыв")
	f.close()
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_false(data.is_empty())
	assert_true(data.has("world"))


func test_tests_do_not_touch_developer_save() -> void:
	assert_ne(LoopManager.save_path, LoopManager.DEFAULT_SAVE_PATH)


func test_restart_continues_from_same_place() -> void:
	LoopManager.boot()  # сохранения нет — новая игра
	World.submit("move:30,30")
	TestKit.steps(50)
	LoopManager.save()
	var fp: String = WorldState.fingerprint()
	var life: int = Head.life
	WorldState.reset()
	Head.reset()
	LoopManager.boot()  # как повторный запуск игры
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Head.life, life)
	LoopManager.booted = false
