extends GutTest
## Подача смерти и возврата («Летопись», раздел 5): Ной застыл после возврата (логика мира, данные
## stress.json → death), условие frozen, реактивные события заглушек, повтор жизни, начавшейся
## с застывания; показ смерти и флешбек — только сцена: без графики кадров нет, голова от показа
## не меняется, отметка недоигранного флешбека сохраняется и снимается.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Clock.running = false
	Clock.paused = false
	LoopManager.booted = false
	LoopManager.present_deaths = false
	Hud.debug = false


# --- застывание (мир) --------------------------------------------------------------------------

func test_frozen_steps_come_from_data() -> void:
	var minutes: float = float((ArcData.stress_data()["death"] as Dictionary)["frozen_minutes"])
	assert_eq(Development.frozen_steps, roundi(minutes * float(Clock.STEPS_PER_MINUTE)))
	assert_eq(Development.frozen_steps, 4, "заглушка: полминуты — 4 шага")
	assert_false(WorldState.noah_frozen(), "в начале игры Ной не застыл")
	TestKit.die()
	var start: int = WorldState.step
	assert_eq(WorldState.noah_frozen_until, start + Development.frozen_steps)
	assert_true(WorldState.noah_frozen())
	for i: int in range(Development.frozen_steps - 1):
		World.step()
	assert_true(WorldState.noah_frozen(), "ещё стоит")
	World.step()
	assert_false(WorldState.noah_frozen(), "отмер ровно через столько шагов")


func test_frozen_noah_takes_no_commands_and_they_are_not_recorded() -> void:
	TestKit.die()
	var cell: Vector2i = WorldState.noah_cell()
	var dir: int = WorldState.noah_dir
	var to: Vector2i = TestKit.free_run_right(2)
	assert_ne(to, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [to.x, to.y])
	World.submit("look:%d" % posmod(dir + 4, 8))
	World.submit("sneak:on")
	World.step()
	assert_eq(WorldState.noah_cell(), cell, "не двинулся")
	assert_true(WorldState.path.is_empty(), "и не собрался")
	assert_eq(WorldState.noah_dir, dir, "не повернулся")
	assert_false(WorldState.sneak)
	assert_true(Recorder.commands.is_empty(), "непринятое в запись жизни не пишется")
	# Отладочная смерть проходит и застывшим (иначе F9 не работал бы).
	TestKit.die()
	assert_eq(Head.deaths.size(), 2)
	TestKit.wait_unfrozen()
	World.submit("move:%d,%d" % [to.x, to.y])
	World.step()
	assert_false(WorldState.path.is_empty() and WorldState.noah_cell() == cell, "отмер — идёт")
	assert_eq(Recorder.commands.size(), 1)


func test_frozen_condition() -> void:
	var c: Array = Rules.compile_conditions(["frozen"], "тест", [] as Array[String])
	assert_false(Rules.check(c))
	TestKit.die()
	assert_true(Rules.check(c), "застыл после возврата")
	TestKit.wait_unfrozen()
	assert_false(Rules.check(c))


## Человек рядом с Ноем: на соседней клетке, стоит на месте.
func _put_near(code: String, offset: Vector2i) -> void:
	var at: Vector2i = WorldState.noah_cell() + offset
	var npc: Dictionary = WorldState.npcs[code]
	npc["x"] = at.x
	npc["y"] = at.y
	npc["path"] = []
	var no_entries: Array[Dictionary] = []
	Schedules.entries[code] = no_entries
	assert_eq(str(npc["out"]), "", "%s в мире" % code)


func _fire_ids(n_steps: int) -> Dictionary:
	var out: Dictionary = {"ids": [], "thoughts": []}
	var on_fired: Callable = func(id: String, _label: String) -> void: (out["ids"] as Array).append(id)
	var on_thought: Callable = func(kind: String, text: String) -> void: (out["thoughts"] as Array).append([kind, text])
	Timeline.fired.connect(on_fired)
	World.noah_thought.connect(on_thought)
	for i: int in range(n_steps):
		World.step()
	Timeline.fired.disconnect(on_fired)
	World.noah_thought.disconnect(on_thought)
	return out


func test_people_near_react_to_frozen_noah_in_stubs() -> void:
	TestKit.die()
	_put_near("matilda", Vector2i(1, 0))
	_put_near("yon", Vector2i(-1, 0))
	var got: Dictionary = _fire_ids(1)
	assert_has(got["ids"], "frozen_hey", "«Эй, ты чего?»")
	assert_has(got["ids"], "frozen_slap", "подзатыльник")
	assert_has(got["thoughts"], ["event", "Подзатыльник. Я здесь. Живой."], "и мысль Ноя")


func test_people_near_do_not_react_when_noah_is_not_frozen() -> void:
	TestKit.start_at("rp1")
	_put_near("matilda", Vector2i(1, 0))
	_put_near("yon", Vector2i(-1, 0))
	var got: Dictionary = _fire_ids(3)
	assert_does_not_have(got["ids"], "frozen_hey")
	assert_does_not_have(got["ids"], "frozen_slap")


# --- детерминизм -------------------------------------------------------------------------------

func test_after_death_world_differs_from_the_snapshot_only_by_the_freeze() -> void:
	World.submit("move:30,30,run")
	TestKit.steps(30)
	TestKit.die()
	var live: Dictionary = WorldState.snapshot()
	var fp: String = WorldState.fingerprint()
	WorldState.restore(ArcData.snapshot(Head.current_point))
	assert_eq(WorldState.noah_frozen_until, 0, "в снимке точки — 0")
	assert_ne(WorldState.fingerprint(), fp, "застывание входит в отпечаток")
	WorldState.noah_frozen_until = int(live["noah_frozen_until"])
	assert_eq(WorldState.fingerprint(), fp, "больше отличий нет")


func test_replay_of_a_life_that_began_frozen_reaches_the_end() -> void:
	TestKit.start_at("rp1")
	TestKit.die()  # жизнь после смерти начинается с застывания
	assert_eq(Head.current_point, "rp1")
	var point_step: int = WorldState.step
	assert_true(WorldState.noah_frozen())
	TestKit.wait_unfrozen()
	var a: Vector2i = TestKit.free_run_right(3)
	assert_ne(a, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(40)
	World.submit("look:2")
	TestKit.steps(30)
	World.submit("move:%d,%d" % [a.x - 2, a.y])
	TestKit.steps(50)
	var last_step: int = WorldState.step
	var cell: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(20)
	TestKit.die()
	assert_eq(Head.current_point, "rp1")
	var recs: Array = Head.records_for("rp1")
	var r: Dictionary = recs[recs.size() - 1]
	assert_eq(int(r["frozen_until"]), point_step + Development.frozen_steps, "запись жизни помнит застывание")
	var lives: Array[int] = Replay.lives_here()
	assert_false(lives.is_empty())
	assert_true(Replay.start(lives[0]))
	assert_true(WorldState.noah_frozen(), "повтор начинается так же — с застывания")
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "end", "«Повторить путь» доходит до последнего решения")
	assert_eq(WorldState.step, last_step + 1)
	assert_eq(WorldState.noah_cell(), cell, "мир тот же, что в той жизни")
	# Запись старого формата (без застывания) читается: жизнь без него.
	assert_eq(int(Recorder.normalize({"commands": [], "fingerprints": []})["frozen_until"]), 0)


# --- показ смерти (сцена) ----------------------------------------------------------------------

func test_fall_back_or_forward_by_where_the_blow_came_from() -> void:
	var right: int = WorldState.DIRS.find(Vector2i(1, 0))
	var c: Vector2i = Vector2i(5, 5)
	assert_true(WorldView.death_falls_back(c, right, [7, 5]), "удар спереди — назад")
	assert_true(WorldView.death_falls_back(c, right, [6, 4]), "спереди наискось — назад")
	assert_false(WorldView.death_falls_back(c, right, [3, 5]), "сзади — вперёд")
	assert_false(WorldView.death_falls_back(c, right, [4, 6]), "сзади наискось — вперёд")
	assert_true(WorldView.death_falls_back(c, right, [5, 7]), "сбоку — как спереди")
	assert_true(WorldView.death_falls_back(c, right, []), "не знаем откуда — назад")
	assert_true(WorldView.death_falls_back(c, right, [5, 5]), "та же клетка — назад")


func test_death_presenting_comes_before_the_restore_with_the_blow() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	var got: Dictionary = {}
	var cb: Callable = func(info: Dictionary) -> void:
		got.merge(info)
		got["fp"] = WorldState.fingerprint()
		got["step"] = WorldState.step
	LoopManager.death_presenting.connect(cb)
	LoopManager.die("debug", cell + Vector2i(1, 0))
	World.step()
	LoopManager.death_presenting.disconnect(cb)
	assert_eq(got.get("cell"), [cell.x, cell.y])
	assert_eq(got.get("hit_from"), [cell.x + 1, cell.y])
	assert_eq(int(got.get("n", 0)), 1)
	assert_true(bool(got.get("new", false)))
	assert_false(bool(got.get("crisis", true)))
	assert_ne(str(got.get("fp", "")), WorldState.fingerprint(), "показ видел старый мир, мир уже восстановлен")
	assert_false(Head.flashback_pending, "без графики флешбек не ждёт")


func test_flashback_cuts_grow_with_stage_and_stay_short() -> void:
	var last: Array[String] = ["a0", "a1", "a2", "a3", "a4"]
	var older: Array[String] = ["b", "c", "d", "e", "f", "g"]
	var prev_len: float = 0.0
	var prev_n: int = 0
	for stage: int in range(4):
		var cuts: Array[Dictionary] = DeathShow.flashback_cuts(last, older, stage, 4)
		var length: float = DeathShow.cuts_length(cuts) + DeathShow.FLASH_FADE
		assert_lte(length, 3.0, "стадия %d: не дольше трёх секунд" % stage)
		assert_gte(length, prev_len - 0.001, "стадия %d: длиннее с ростом стадии" % stage)
		assert_gte(cuts.size(), prev_n, "стадия %d: рванее" % stage)
		prev_len = length
		prev_n = cuts.size()
		var mine: Array[String] = []
		var shortest_last: float = 99.0
		var longest_old: float = 0.0
		for c: Dictionary in cuts:
			if bool(c["last"]):
				mine.append(str(c["path"]))
				shortest_last = minf(shortest_last, float(c["seconds"]))
			else:
				longest_old = maxf(longest_old, float(c["seconds"]))
		assert_eq(mine, last, "кадры последней смерти — все и по порядку")
		assert_gt(shortest_last, longest_old, "последняя смерть дольше, старые мелькают")
		assert_true(bool(cuts[cuts.size() - 1]["last"]), "кончается последней смертью")
	assert_true(DeathShow.flashback_cuts([] as Array[String], older, 2, 4).is_empty(), "кадров нет — флешбека нет")


func _camp() -> Node3D:
	var scene: Node3D = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	return scene


func test_without_graphics_nothing_is_captured_and_the_head_is_untouched() -> void:
	assert_false(DeathShow.can_capture(), "тесты идут без графики")
	var camp: Node3D = _camp()
	assert_false(LoopManager.present_deaths, "без графики флешбек не ждёт показа")
	var show: DeathShow = camp.get("_show")
	show.force_show = true  # показ и без графики — снимать нечем
	var view: WorldView = camp.get("_view")
	World.submit("debug_die:debug")
	Clock.advance(1)
	assert_eq(Head.deaths.size(), 1)
	assert_true(show.holding(), "идёт показ смерти")
	assert_true(view.held, "вид держит последний миг старого мира")
	assert_eq(camp.get("_view"), view, "вид ещё не пересобран")
	assert_true(Clock.paused, "часы стоят")
	var head: Dictionary = Head.to_dict()
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = KEY_CTRL
	ev.pressed = true
	camp._unhandled_input(ev)
	assert_true(World.queue.is_empty(), "ввод заблокирован")
	show.advance(DeathShow.NEW_SECONDS * 0.5)
	assert_lt(view.cone, 1.0, "конус сужается")
	show.advance(DeathShow.NEW_SECONDS)
	assert_false(show.holding(), "показ кончился")
	assert_ne(camp.get("_view"), view, "вид пересобран по восстановленному миру")
	assert_false(show.blocking(), "кадров нет — флешбека нет")
	assert_null(show.eye_viewport(), "без графики камеры глаз нет")
	assert_false((Head.deaths[0] as Dictionary).has("frames"), "кадров нет — путей нет")
	assert_eq_deep(Head.to_dict(), head)
	assert_gt(show.phantom_left(), 0.0, "фантомная боль началась")


func test_scene_structure_of_the_show() -> void:
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	assert_not_null(show)
	assert_eq(show.layer, 10, "поверх интерфейса")
	var view: WorldView = camp.get("_view")
	assert_not_null(view.noah_eye_anchor(), "точка глаз у Ноя есть")
	assert_gt(view.noah_death_length(true), 0.0, "анимация смерти назад есть")
	assert_gt(view.noah_death_length(false), 0.0, "и вперёд")
	var slump: Node = view.find_child("Slump", true, false)
	assert_true(slump is SkeletonModifier3D, "поза «застыл» — модификатор скелета")
	assert_true((load(DeathShow.FLASHBACK_SHADER) as Shader) != null, "шейдер флешбека грузится")
	assert_true((load(DeathShow.INK_SHADER) as Shader) != null, "шейдер чернил грузится")


const TMP: String = "user://test_deaths/"


func _cleanup(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d: String in DirAccess.get_directories_at(dir):
		_cleanup(dir.path_join(d))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_flashback_plays_the_frames_blocks_input_and_clears_the_flag() -> void:
	TestKit.die()
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	show.force_show = true
	DirAccess.make_dir_recursive_absolute(TMP)
	var paths: Array = []
	for i: int in range(3):
		var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2 * float(i), 0.3, 0.4))
		var p: String = "%s%d.png" % [TMP, i]
		assert_eq(img.save_png(p), OK)
		paths.append(p)
	(Head.deaths[0] as Dictionary)["frames"] = paths
	Head.flashback_pending = true
	assert_eq(DeathShow.frames_of(1).size(), 3)
	assert_true(show.play_flashback(), "кадры есть — флешбек идёт")
	assert_true(show.blocking())
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = KEY_CTRL
	ev.pressed = true
	camp._unhandled_input(ev)
	assert_true(World.queue.is_empty(), "не пропускается и ввода нет")
	for i: int in range(60):
		show.advance(0.05)
	assert_false(show.blocking(), "флешбек кончился не позже трёх секунд")
	assert_false(Head.flashback_pending, "отметка снята")
	assert_gt(show.phantom_left(), 0.0, "после флешбека — фантомная боль")
	_cleanup(TMP)


func test_old_death_frames_are_pruned() -> void:
	var root: String = "user://test_deaths_prune/"
	for k: int in [1, 2, 5, 14, 15, 20]:
		DirAccess.make_dir_recursive_absolute("%s%d" % [root, k])
		var f: FileAccess = FileAccess.open("%s%d/0.png" % [root, k], FileAccess.WRITE)
		f.store_string("x")
		f.close()
	for i: int in range(15):
		Head.deaths.append({"cause": "debug", "frames": ["%s%d/0.png" % [root, i + 1]]})
	DeathShow.prune(15, root)
	var left: Array[String] = []
	for d: String in DirAccess.get_directories_at(root):
		left.append(d)
	left.sort()
	assert_eq(left, ["14", "15", "5"] as Array[String], "хранятся последние %d смертей" % DeathShow.KEEP_DEATHS)
	assert_false((Head.deaths[2] as Dictionary).has("frames"), "у старой записи пути сняты")
	assert_true((Head.deaths[3] as Dictionary).has("frames"))
	_cleanup(root)


func test_unfinished_flashback_flag_is_saved_and_cleared_on_load() -> void:
	LoopManager.present_deaths = true  # как в игре с графикой
	TestKit.die()
	assert_true(Head.flashback_pending, "смерть ставит отметку до показа")
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_true(bool((data["head"] as Dictionary)["flashback_pending"]), "и она уже в файле")
	var copy: Dictionary = Head.to_dict()
	Head.from_dict(JSON.parse_string(JSON.stringify(copy)))
	assert_true(Head.flashback_pending, "переживает сохранение")
	# Закрыли игру посреди показа: сцена при загрузке доигрывает флешбек; кадров нет — снимает отметку.
	_camp()
	assert_false(Head.flashback_pending)
	assert_false(bool((SaveFile.read(TestKit.SAVE_PATH)["head"] as Dictionary)["flashback_pending"]), "и пишет")


func test_breakdown_has_its_own_show_and_no_flashback() -> void:
	LoopManager.present_deaths = true
	Head.stress = Development.limit - 1
	var got: Dictionary = {}
	var cb: Callable = func(info: Dictionary) -> void: got.merge(info)
	LoopManager.death_presenting.connect(cb)
	TestKit.die()
	LoopManager.death_presenting.disconnect(cb)
	assert_true(bool(got.get("crisis", false)), "смерть довела до предела")
	assert_false(Head.flashback_pending, "у срыва своя подача — флешбека нет")
