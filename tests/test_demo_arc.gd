extends GutTest
## Арка игры из data/arcs.json (серая арка — полная тестовая арка на заглушках; её содержание
## автору не пересказывать). Тесты контента: 1 — пассивный прогон, 2 — снимки, 4 — пути,
## 5 — ссылки (каждый факт кто-то даёт), файлы разговоров собираются. Тесты систем идут на
## заглушках (ArcData.TEST_ARC); проверки наполнения 11, 18, 19 — тоже на этой арке, в своих файлах.

const REBUILD: String = "godot_console --headless -s res://tools/rebuild_snapshots.gd"
const RECORD: String = "godot_console --headless -s res://tools/record_paths.gd"


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func test_game_arc_is_not_the_stub_arc() -> void:
	assert_ne(ArcData.dir(), str(ArcData.TEST_ARC["dir"]), "игра идёт не по заглушкам тестов")


func test_arc_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


## Сторож каркаса (#139): старые привязки к сюжету в арке игры — список для перевода на каркас (#129).
## Пока чат «Идеи» не перевёл серую арку, провал «ждёт».
func test_game_arc_has_no_legacy_plot_ties() -> void:
	TestKit.fill_check(self, World.legacy, "сторож каркаса: арка игры переведена на каркас")


## Тест 1. Без вмешательства Ноя арка доходит до конца: пассивный Ной погибает (убивает кто-то в мире)
## позже последней точки возврата. «Кризиса арки» в системах нет (#135).
func test_passive_run_ends_in_catastrophe() -> void:
	SnapshotBuilder.begin_passive()
	var points: Array[Dictionary] = ArcData.return_points()
	var last_point: int = int(points[points.size() - 1]["step"])
	SnapshotBuilder.run_passive(WorldState.step + 4 * Clock.STEPS_PER_DAY, SnapshotBuilder.passive_by_step())
	assert_eq(Head.deaths.size(), 1, "пассивный Ной погибает")
	if Head.deaths.is_empty():
		return
	var death: Dictionary = Head.deaths[0]
	assert_gt(int(death["step"]), last_point, "всё решающее — позже последней точки возврата")


## Тест 2. Пересчёт снимков точек возврата даёт те же отпечатки, что сохранены.
func test_canonical_snapshots_are_up_to_date() -> void:
	var result: Dictionary = SnapshotBuilder.build_all()
	assert_eq(result["errors"], [] as Array[String])
	var built: Dictionary = result["snapshots"]
	for p: Dictionary in ArcData.return_points():
		var id: String = str(p["id"])
		var stored: Dictionary = ArcData.snapshot(id)
		assert_eq(str(built[id]["fingerprint"]), str(stored.get("fingerprint", "")), "%s устарел — %s" % [id, REBUILD])


## С прологом новая игра начинается раньше первой точки: обучение ведёт к ней (test_grey_prologue);
## без пролога старт и есть первая точка возврата.
func test_new_game_starts_at_the_first_point() -> void:
	if Prologue.enabled:
		var first: int = int(ArcData.return_points()[0]["step"])
		assert_lt(SnapshotBuilder.start_snapshot()["step"], first, "пролог — до первой точки возврата")
		return
	WorldState.restore(SnapshotBuilder.start_snapshot())
	var start_fp: String = WorldState.fingerprint()
	WorldState.restore(ArcData.snapshot(ArcData.first_point_id()))
	assert_eq(WorldState.fingerprint(), start_fp, "старт новой игры = первая точка возврата")


## Тест 4. Пути приходят к своим исходам, правило путей выполнено, команды не устарели.
func test_every_path_reaches_its_outcome() -> void:
	var paths: Array[Dictionary] = Paths.load_all()
	assert_gt(paths.size(), 0)
	var errors: Array[String] = []
	Paths.check_data(paths, errors)
	assert_eq(errors, [] as Array[String])
	for p: Dictionary in paths:
		var r: Dictionary = Paths.run(p)
		assert_eq(r["outcome"], p["outcome"], "путь %s" % p["id"])
		assert_false(bool(r["died"]), "путь %s: Ной не умирает" % p["id"])
		assert_eq(r["missing_keys"], [] as Array[String], "путь %s: ключи случились" % p["id"])


## Правило наполнения путей (#137: из начала арки — к каждому исходу). Пока серую арку не перевели
## на каркас, провал «ждёт».
func test_paths_follow_the_rule() -> void:
	TestKit.fill_check(self, Paths.audit(Paths.load_all()), "пути арки игры по правилу наполнения")


func test_recorded_commands_match_the_plans() -> void:
	for p: Dictionary in Paths.load_all():
		if (p["plan"] as Array).is_empty():
			continue
		var done: Dictionary = Paths.execute_plan(p)
		assert_eq(done["errors"], [] as Array[String], "план %s" % p["id"])
		assert_eq(JSON.stringify(done["commands"]), JSON.stringify(p["commands"]),
				"команды пути %s устарели: %s" % [p["id"], RECORD])


## Тест 5 (часть): каждый факт кто-то реально даёт — так игрок может его узнать (аудит 11.12, Т2).
## Пометка sources в facts.json — только справка; источник — последствие learn: (события, действия,
## разговоры, бои), реплика с fact, пассивный источник (застаёт пассивный Ной, снимок) или раны тела.
func test_every_fact_has_a_source() -> void:
	var given: Dictionary = TestKit.facts_given_in_data(ArcData.dir())
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		var id: String = str(fd["id"])
		if str(fd.get("wounds_of", "")) != "":
			continue  # узнаётся по ранам тела (Knowledge.wound_facts, действие «осмотреть раны»)
		var passive: bool = false
		for s: Variant in fd.get("sources", []):
			passive = passive or bool((s as Dictionary).get("passive", false))
		assert_true(passive or given.has(id), "факт %s: его никто не даёт (learn:, реплика с fact, пассивный источник)" % id)


func test_dialogue_files_compile_in_dialogue_manager() -> void:
	var compiler: GDScript = load("res://addons/dialogue_manager/compiler/compiler.gd")
	for f: String in DirAccess.get_files_at(Dialogues.dir_path()):
		if not f.ends_with(".dialogue"):
			continue
		var result: RefCounted = compiler.call("compile_string", FileAccess.get_file_as_string(Dialogues.dir_path() + f), Dialogues.dir_path() + f)
		var text: Array[String] = []
		for e: Variant in result.get("errors"):
			text.append("строка %d: ошибка %d" % [int((e as Object).get("line_number")) + 1, int((e as Object).get("error"))])
		assert_eq(text, [] as Array[String], "разговор %s" % f)
