class_name TestKit
extends RefCounted
## Общий сброс автозагрузок для тестов и мелкие помощники.
## Тесты пишут в папку своего прогона (К2 аудита 17.12; #240) и не трогают файлы игры: сохранение,
## память дара, кэш снимков, лог сессии, настройки и файлы отдельных тестов — в user://test_runs/<номер
## процесса>/. Номер процесса разводит прогоны, идущие одновременно на одной машине.

const RUNS_DIR: String = "user://test_runs/"
## Папки прогонов старше этого удаляются при первом сбросе (упавший прогон за собой не убрал).
const RUN_KEEP_SECONDS: int = 24 * 3600
const STAMP: String = ".started"
static var RUN_DIR: String = RUNS_DIR + str(OS.get_process_id()) + "/"
static var SAVE_PATH: String = run_path("test_save.json")
static var GIFT_PATH: String = run_path("test_gift_memory.json")
static var SNAPSHOT_CACHE: String = run_path("test_snapshots/")
## Настройки игрока на время тестов: тесты, что берут свой файл настроек, возвращаются к этому.
static var SETTINGS: String = run_path("settings.json")
static var _prepared: bool = false


## Путь в папке этого прогона: файл или папка («x/»).
static func run_path(file: String) -> String:
	return RUNS_DIR + str(OS.get_process_id()) + "/" + file


## Один раз за прогон: своя папка чистая, старые папки прогонов убраны.
static func prepare_run() -> void:
	if _prepared:
		return
	_prepared = true
	var now: int = int(Time.get_unix_time_from_system())
	# В новом профиле каталог ещё не создан, а перечисление отсутствующей папки даёт ошибку Godot.
	DirAccess.make_dir_recursive_absolute(RUNS_DIR)
	for d: String in DirAccess.get_directories_at(RUNS_DIR):
		var dir: String = RUNS_DIR + d + "/"
		var mine: bool = dir == RUN_DIR
		var stamp: String = dir + STAMP
		var old: bool = not FileAccess.file_exists(stamp) or now - int(FileAccess.get_modified_time(stamp)) > RUN_KEEP_SECONDS
		if mine or old:
			_remove_tree(dir)
	DirAccess.make_dir_recursive_absolute(RUN_DIR)
	Settings.load_from(SETTINGS)  # не настоящие настройки игрока; тест может взять свой файл
	var f: FileAccess = FileAccess.open(RUN_DIR + STAMP, FileAccess.WRITE)
	if f != null:
		f.store_string(str(now))
		f.close()


## Только внутри папки прогонов: путь, не начинающийся с RUNS_DIR (пустой — тоже), не трогается.
static func _remove_tree(dir: String) -> void:
	if not dir.begins_with(RUNS_DIR) or dir.length() <= RUNS_DIR.length():
		push_error("TestKit: удаление вне папки прогонов запрещено: «%s»" % dir)
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	for d: String in DirAccess.get_directories_at(dir):
		_remove_tree(dir + d + "/")
	DirAccess.remove_absolute(dir)


## Чистая новая игра в первой точке возврата, с заданным зерном головы.
## demo = false — на заглушках систем (ArcData.TEST_ARC); true — на арке игры из data/arcs.json
## (серая арка: проверки наполнения и контента — тесты 1, 2, 4, 11, 18, 19).
static func reset(head_seed: int = 12345, demo: bool = false) -> void:
	prepare_run()
	SessionLog.default_dir = run_path("session_logs/")  # не настоящая папка логов игры
	SaveFile.remove_all(SAVE_PATH)
	SaveFile.remove_all(GIFT_PATH)
	Outcomes.reset(GIFT_PATH)
	Snapshots.cache_dir = SNAPSHOT_CACHE
	Snapshots.clear()
	ArcData.arcs_override = [] if demo else [ArcData.TEST_ARC.duplicate()]
	ArcData.overlay = {}
	ArcData.clear_cache()
	ArcData.use_arc(ArcData.first_arc_id())
	Clock.reset()
	Catches.interactive = false
	SessionLog.stop()
	Development.auto_depth = "near"  # выбор глубины срыва (#118): в тестах — ближняя; test_breakdown_depth — сам
	Replay.reset()
	Senses.instant_notice = false
	Rules.cause_link = ""
	Combat.no_quiet = false
	Rng.reset()
	World.reset()
	Recorder.reset()
	LoopManager.reset(SAVE_PATH)
	var first: String = ArcData.first_point_id()
	Head.new_game(head_seed, first)
	WorldState.restore(Snapshots.for_point(first))
	Recorder.start_life()
	Knowledge.update_leads()


## Проверки наполнения (тесты 11 — тысяча зёрен, 18, 19) ждут, пока автор не скажет, что данные
## серой арки устоялись (ревью избыточности B11): провал — «ждёт» (GUT pending), а не падение.
## Когда скажет — поставить false.
const FILL_CHECKS_WAIT: bool = true


## Итог проверки наполнения: нет замечаний — прошла; есть — ждёт (или падает, если ждать больше нечего).
static func fill_check(t: GutTest, problems: Array[String], what: String) -> void:
	if problems.is_empty():
		t.pass_test(what)
	elif FILL_CHECKS_WAIT:
		t.pending("%s — ждёт данных серой арки: %s" % [what, "; ".join(problems.slice(0, 4))])
	else:
		for p: String in problems:
			t.fail_test(p)


## Варианты мира с несколькими вариантами (в демо у каждой переменной один, ревью избыточности B3):
## подмена variants.json и события, которое читает вариант, — для тестов механизма (тест 14).
static func two_variants() -> void:
	var v: Dictionary = ArcData.load_json("variants.json")
	v["variables"] = {
		"watch_mood": {"options": ["calm", "drunk"], "weights": [2, 1]},
		"wine_cache": {"options": ["woodpile", "forest_edge", "ford"], "same_snapshots": true},
	}
	var e: Dictionary = ArcData.load_json("events.json")
	(e["events"] as Array).append({"id": "watch_setup", "at": "d1 21:00", "label": "Часовые с вечера (вариант, тест)",
			"if": ["variant:watch_mood==drunk"], "then": ["state:sivy.drunk+1"]})
	ArcData.overlay = {"variants.json": v, "events.json": e}
	World.load_arc()
	assert(World.data_errors.is_empty(), "two_variants: %s" % [World.data_errors])


## Начать жизнь в точке возврата (без смерти).
static func start_at(point_id: String) -> void:
	Head.current_point = point_id
	WorldState.restore(Snapshots.for_point(point_id))
	Recorder.start_life()
	World.clear_queue()


## Сделать n шагов мира (смерть останавливает, как в игре).
static func steps(n: int) -> int:
	return World.advance(n)


## Умереть отладочной смертью в следующем шаге.
static func die(cause: String = "debug") -> void:
	World.submit("debug_die:" + cause)
	World.step()


## После возврата Ной стоит застывший (stress.json → death.frozen_minutes): команды не принимаются.
## Дождаться, пока отомрёт (шаги мира, как в игре).
static func wait_unfrozen() -> void:
	while WorldState.noah_frozen() and WorldState.arc_outcome == "":
		World.step()


## Проиграть запись жизни из точки возврата до шага until_step.
static func replay(record: Dictionary, from_point: String, until_step: int) -> void:
	start_at(from_point)
	var by_step: Dictionary = {}
	for c: Variant in record["commands"]:
		var entry: Array = c
		var s: int = int(entry[0])
		if not by_step.has(s):
			by_step[s] = []
		(by_step[s] as Array).append(str(entry[2]))
	while WorldState.step < until_step:
		for cmd: Variant in by_step.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()


## Какие факты данные арки реально дают: последствие learn:<факт> в любом файле арки (события,
## действия, разговоры, бои, предметы) и реплика с "fact": "<факт>" (подслушанная целиком).
static func facts_given_in_data(arc_dir: String) -> Dictionary:
	var out: Dictionary = {}
	var learn: RegEx = RegEx.create_from_string("learn:([A-Za-z0-9_]+)")
	var line_fact: RegEx = RegEx.create_from_string("\"fact\"\\s*:\\s*\"([A-Za-z0-9_]+)\"")
	for path: String in _data_files(arc_dir):
		if path.get_file() == "facts.json" or path.get_file() == "deductions.json":
			continue  # справка о фактах, а не источник
		var text: String = FileAccess.get_file_as_string(path)
		for m: RegExMatch in learn.search_all(text):
			out[m.get_string(1)] = true
		for m: RegExMatch in line_fact.search_all(text):
			out[m.get_string(1)] = true
	return out


static func _data_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var path: String = dir if dir.ends_with("/") else dir + "/"
	for f: String in DirAccess.get_files_at(path):
		if f.ends_with(".json") or f.ends_with(".dialogue"):
			out.append(path + f)
	for d: String in DirAccess.get_directories_at(path):
		if d != "snapshots" and d != "paths":
			out.append_array(_data_files(path + d))
	return out


## Хоть одна свободная клетка рядом с Ноем по прямой вправо: для тестов движения.
static func free_run_right(length: int) -> Vector2i:
	var start: Vector2i = WorldState.noah_cell()
	for i: int in range(1, length + 1):
		if not Grid.is_walkable(start + Vector2i(i, 0)):
			return Vector2i(-1, -1)
	return start + Vector2i(length, 0)
