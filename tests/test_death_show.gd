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
	Head.noah_thought.connect(on_thought)
	for i: int in range(n_steps):
		World.step()
	Timeline.fired.disconnect(on_fired)
	Head.noah_thought.disconnect(on_thought)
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


func test_show_data_is_valid() -> void:
	assert_eq(DeathShow.check(), [] as Array[String], "data/death_show.json")
	assert_lte(DeathShow.flashback_seconds(99), 3.0, "флешбек не дольше трёх секунд на любой стадии")


## #383: фирменный звук возврата — выбранный клип и запасные лежат в игре,
## а запуск такой, что обрыв клипа приходится на конец флешбека, один раз.
func test_return_motif_lands_its_cut_on_the_end_of_the_flashback() -> void:
	var m: Dictionary = DeathShow.conf().motif
	for clip: Variant in m.clips:
		assert_not_null(load(DeathShow.MOTIF_PATH % str(clip)) as AudioStream, str(clip))
	assert_true(ResourceLoader.exists(DeathShow.motif_path()))
	TestKit.die()
	Settings.load_once()
	var was: bool = Settings.calm_flashback
	Settings.calm_flashback = true
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	show.force_show = true
	Head.deaths[0]["frames"] = _frames()
	assert_true(show.play_flashback(1))
	var cut: float = float(m.cut)
	if show._flash_left > cut:
		assert_false(show._motif_played, "не раньше, чем за cut секунд до конца")
		show.advance(show._flash_left - cut - 0.05)
		assert_false(show._motif_played)
		show.advance(0.1)
	assert_true(show._motif_played, "запущен до конца флешбека")
	assert_true(show.blocking(), "флешбек ещё идёт")
	Settings.calm_flashback = was
	_cleanup(TMP)


## Кадры последней смерти в нарезке — по порядку (подпоследовательность) и с последним кадром.
func _assert_last_frames_in_order(cuts: Array[Dictionary], last: Array[String], what: String) -> void:
	var at: int = -1
	var mine: Array[String] = []
	for c: Dictionary in cuts:
		if bool(c["last"]):
			var i: int = last.find(str(c["path"]))
			assert_gt(i, at, "%s: кадры последней смерти по порядку" % what)
			at = i
			mine.append(str(c["path"]))
	assert_false(mine.is_empty(), what)
	if not mine.is_empty():
		assert_eq(mine[mine.size() - 1], last[last.size() - 1], "%s: последний кадр — миг смерти" % what)


func test_whole_fall_replays_at_double_speed_then_fades() -> void:
	TestKit.die()
	Settings.load_once()
	var was: bool = Settings.calm_flashback
	Settings.calm_flashback = false
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	show.force_show = true
	DirAccess.make_dir_recursive_absolute(TMP)
	var fps: float = DeathShow.num("dying", "capture_fps")
	for i_run: int in 2:
		var duration: float = DeathShow.dying_seconds()
		var paths: Array[String] = []
		for i: int in range(ceili(duration * fps) + 1):
			var ms: int = roundi(1000.0 * minf(duration, float(i) / fps))
			var path: String = "%st%07d.png" % [TMP, ms]
			var img: Image = Image.create(8, 8, false, Image.FORMAT_RGB8)
			img.fill(Color(float(ms) / (1000.0 * duration), 0.3, 0.4))
			assert_eq(img.save_png(path), OK)
			paths.append(path)
		assert_gt(paths.size(), 20)
		(Head.deaths[0] as Dictionary)["frames"] = paths
		assert_true(show.play_flashback(1))
		assert_eq(show._frame_i, 0)
		assert_almost_eq(show._flash_left, duration / 2.0 + DeathShow.fade_seconds(), 0.0001)
		show.advance(duration / 4.0)
		assert_eq(show._frame_i, floori(duration * fps / 2.0))
		show.advance(duration / 4.0)
		assert_eq(show._frame_i, paths.size() - 1)
		assert_true(show.blocking())
		show.advance(DeathShow.fade_seconds() + 0.001)
		assert_false(show.blocking())
		assert_null(show._next_frame)
	Settings.calm_flashback = true
	assert_true(show.play_flashback(1))
	assert_true(show.calm_now())
	assert_true(show._times.is_empty())
	show.advance(3.1)
	Settings.calm_flashback = was
	_cleanup(TMP)
	assert_lt(DeathShow.num("dying", "ink_strength"), 1.0)
	assert_lt(DeathShow.num("flashback", "ink_strength"), 1.0)
	assert_lt(DeathShow.num("dying", "live_size"), 512.0, "запись в бою не тяжелее прежней")
	assert_between(DeathShow.num("dying", "eye_size"), 1000.0, 1100.0, "смерть видна чётко")


func test_recording_uses_actual_times_even_when_frames_are_missing() -> void:
	var paths: Array[String] = ["t0000000.png", "t0000034.png", "t0000700.png", "t0004500.png"]
	var times: Array[float] = DeathShow.replay_times(paths)
	assert_eq(times, [0.0, 0.017, 0.35, 2.25] as Array[float])
	paths.reverse()
	assert_true(DeathShow.replay_times(paths).is_empty())
	assert_true(DeathShow.replay_times(["0.png", "1.png"] as Array[String]).is_empty())


func test_delayed_eye_frames_keep_capture_order_and_do_not_cross_lives() -> void:
	var memory := DeathShow.Memory.new(DeathShow.conf().memory)
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	var first := {"at": 0.1, "done": false, "image": null}
	var second := {"at": 0.2, "done": false, "image": null}
	memory._pending.assign([first, second])
	DeathShow.Memory._complete(second, img)
	memory.tick(0.3)
	assert_true(memory.frames.is_empty())
	DeathShow.Memory._complete(first, img)
	memory.tick(0.1)
	assert_eq(memory.frames.size(), 2)
	assert_eq(memory.frames[0].at, 0.1)
	assert_eq(memory.frames[1].at, 0.2)
	var late := {"at": 0.4, "done": false, "image": null}
	memory._pending.append(late)
	memory.reset()
	DeathShow.Memory._complete(late, img)
	memory.tick(0.1)
	assert_true(memory.frames.is_empty())


func test_eye_frame_without_gpu_response_falls_back_and_releases_queue() -> void:
	var memory := DeathShow.Memory.new(DeathShow.conf().memory)
	memory._pending.append({"at": 0.0, "done": false, "image": null})
	memory.tick(float(DeathShow.conf().memory.history) + 0.1)
	assert_true(memory._sync_only)
	assert_true(memory._pending.is_empty())
	assert_true(memory.frames.is_empty())


func test_memory_keeps_only_recent_gameplay_and_plays_at_real_speed() -> void:
	var memory: DeathShow.Memory = DeathShow.Memory.new(DeathShow.conf().memory)
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGB8)
	for i: int in 360:
		if memory.tick(1.0 / 60.0):
			memory.push(img)
	assert_between(memory.frames.size(), 53, 55)
	assert_eq(DeathShow.num("dying", "capture_fps"), 30.0)
	assert_gte(float(memory.frames[0].at), 2.99)
	DirAccess.make_dir_recursive_absolute(TMP)
	var paths: Array[String] = []
	while not memory.frames.is_empty():
		paths.append(memory.flush_one(TMP))
	assert_false(paths.has(""))
	paths.append_array(["t0000000.png", "t0000120.png", "t0000900.png", "t0001870.png", "t0002000.png"])
	var times: Array[float] = memory.edit(paths)
	assert_eq(times.size(), paths.size())
	assert_almost_eq(times[0], 0.0, 0.001)
	assert_almost_eq(memory.lead, DeathShow.num("memory", "lead"), 0.001)
	# Обычная скорость от удара до последнего взгляда: между кадрами столько же, сколько при съёмке.
	for shot: Array in [[-5, 0.0], [-4, 0.12], [-3, 0.9], [-2, 1.87], [-1, 2.0]]:
		assert_almost_eq(times[int(shot[0])], memory.lead + float(shot[1]), 0.001, "без замедлений и ускорений")
	assert_almost_eq(memory.impact, memory.lead + DeathGaze.HIT, 0.001, "звук удара — когда он достал Ноя")
	assert_almost_eq(memory.duration - times[-1], DeathShow.num("memory", "hold"), 0.001, "пауза на последнем кадре")
	for i: int in range(1, times.size()):
		assert_gt(times[i], times[i - 1])
	_cleanup(TMP)


func test_memory_associates_way_then_attacker_and_ignores_expired_deaths() -> void:
	var records: Array = [{"way": "arrow"}, {"way": "arrow"}, {"by": "a"}, {"by": "b"},
			{"way": "arrow", "by": "a"}]
	assert_eq(DeathShow.Memory.associations(records, 5, 4, 2), [2, 3] as Array[int])
	assert_true(DeathShow.Memory.associations(records, 5, 4, 0).is_empty())


func test_return_uses_lead_in_current_death_and_calm_override() -> void:
	TestKit.die()
	Settings.load_once()
	var was: bool = Settings.calm_flashback
	Settings.calm_flashback = false
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	show.force_show = true
	DirAccess.make_dir_recursive_absolute(TMP)
	var paths: Array[String] = []
	for file: String in ["p0000000.png", "p0002950.png", "t0000000.png", "t0000120.png", "t0004500.png"]:
		var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
		assert_eq(img.save_png(TMP + file), OK)
		paths.append(TMP + file)
	Head.deaths[0]["frames"] = paths
	Head.deaths[0]["new"] = true
	assert_true(show.play_flashback(1))
	assert_true(show._edited)
	assert_eq(show._frame_i, 0)
	var lead: float = show._memory.lead
	show.advance(lead)
	assert_eq(show._frame_i, 2)
	assert_false(show._impact_sound, "сначала замах")
	show.advance(show._memory.impact - lead)
	assert_true(show._impact_sound, "звук удара — когда он достал Ноя")
	show.advance(show._memory.finish - show._memory.impact)
	assert_eq(show._frame_i, 4)
	assert_true(show.blocking())
	show.advance(show._flash_left - DeathShow.fade_seconds() * 0.5)
	assert_almost_eq(show._flash.modulate.a, 0.5, 0.001)
	assert_eq(show._flash_bg.modulate.a, 1.0, "общий план скрыт до вдоха")
	show.advance(0.5)
	assert_false(show.blocking())
	Settings.calm_flashback = true
	assert_true(show.play_flashback(1))
	assert_false(show._edited)
	assert_true(show._echoes.is_empty())
	assert_false(show._cuts.is_empty())
	show.advance(3.1)
	Settings.calm_flashback = was
	_cleanup(TMP)


## Последний взгляд с земли виден до век и у повторной смерти, хотя её воспоминание короче (#614).
func test_lids_wait_for_the_last_look() -> void:
	TestKit.die()
	Settings.load_once()
	var was: bool = Settings.calm_flashback
	Settings.calm_flashback = false
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	show.force_show = true
	show._eyes_closed = load(DeathShow.EYES_PATH % "closed.png")
	DirAccess.make_dir_recursive_absolute(TMP)
	for fresh: bool in [true, false]:
		# Запись как в игре: Ной касается земли на NoahFigure.LAID, съёмка идёт до полной темноты.
		var dark: float = NoahFigure.LAID + DeathShow.num("dying", "fade_end_new" if fresh else "fade_end")
		var paths: Array[String] = []
		for file: String in ["p0000000", "p0002900", "t0000000", "t0000120", "t%07d" % roundi(NoahFigure.LAID * 1000.0),
				"t%07d" % roundi(dark * 1000.0)]:
			var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
			assert_eq(img.save_png(TMP + file + ".png"), OK)
			paths.append(TMP + file + ".png")
		Head.deaths[0]["frames"] = paths
		Head.deaths[0]["new"] = fresh
		assert_true(show.play_flashback(1))
		var look: float = show._times[4]
		show._under_lids = true
		show._open_at = show._memory.finish
		show.advance(look + 0.6)
		assert_false(show._eyes.visible, "взгляд ещё открыт")
		show.advance(show._memory.finish - look - 0.6 - 0.1)
		assert_eq(show._shut, 1.0, "к обрыву веки закрыты")
		show._end_flashback()
	Settings.calm_flashback = was
	_cleanup(TMP)


func test_breath_follows_recording_and_releases_between_gasps() -> void:
	var cfg: Dictionary = DeathShow.conf().memory
	var full: AudioStream = load("res://assets/audio/return/gasp.wav")
	var short_clip: AudioStream = load("res://assets/audio/return/gasp_short.wav")
	assert_almost_eq(full.get_length(), float(cfg.wake), 0.01)
	assert_almost_eq(short_clip.get_length(), float(cfg.short_wake), 0.01)
	assert_lt(short_clip.get_length(), full.get_length())
	var prev: float = -1.0
	for key: Array in cfg.breath:
		assert_gt(float(key[0]), prev)
		assert_between(float(key[1]), 0.0, 1.0)
		prev = float(key[0])
	assert_lte(prev, full.get_length())
	assert_gt(NoahFigure.ReturnPose.breath_at(0.34, cfg.breath), 0.8)
	assert_lt(NoahFigure.ReturnPose.breath_at(0.49, cfg.breath), 0.6)
	assert_gt(NoahFigure.ReturnPose.breath_at(0.74, cfg.breath), 0.95)
	assert_eq(NoahFigure.ReturnPose.breath_at(full.get_length(), cfg.breath), 0.0)


func test_wake_pose_stays_finite_for_every_injury() -> void:
	var camp: Node3D = _camp()
	var view: WorldView = camp.get("_view")
	var sk: Skeleton3D = view.figure._noah_skeleton
	var pose: NoahFigure.ReturnPose = view.figure.recovery
	pose.cfg = DeathShow.conf().memory
	pose.elapsed = 0.45 * float(pose.cfg.wake)
	for side: String in ["LeftShoulder", "RightShoulder"]:
		assert_gte(sk.find_bone(side), 0)
	var wrist: int = sk.find_bone(&"RightHand")
	var arm: int = sk.find_bone(&"RightLowerArm")
	for cause: String in pose.cfg.zones:
		sk.reset_bone_poses()
		var before: Vector3 = sk.get_bone_global_pose(wrist).origin
		var length: float = before.distance_to(sk.get_bone_global_pose(arm).origin)
		pose.way = cause
		pose.progress = 0.45
		pose._process_modification_with_delta(0.016)
		var after: Vector3 = sk.get_bone_global_pose(wrist).origin
		assert_true(after.is_finite())
		assert_gt(before.distance_to(after), 0.10)
		assert_almost_eq(length, after.distance_to(sk.get_bone_global_pose(arm).origin), 0.001)


func test_flashback_cuts_grow_with_stage_and_stay_short() -> void:
	var last: Array[String] = ["a0", "a1", "a2", "a3", "a4"]
	var older: Array[String] = ["b", "c", "d", "e", "f", "g"]
	var prev_len: float = 0.0
	var prev_n: int = 0
	var prev_old: int = 0
	for stage: int in range(4):
		var cuts: Array[Dictionary] = DeathShow.flashback_cuts(last, older, stage, 4)
		var length: float = DeathShow.cuts_length(cuts) + DeathShow.fade_seconds()
		assert_lte(length, 3.0, "стадия %d: не дольше трёх секунд" % stage)
		assert_almost_eq(length, DeathShow.flashback_seconds(stage), 0.001, "стадия %d: длина по данным" % stage)
		assert_gte(length, prev_len - 0.001, "стадия %d: длиннее с ростом стадии" % stage)
		assert_gte(cuts.size(), prev_n, "стадия %d: рванее" % stage)
		var shortest_last: float = 99.0
		var longest_old: float = 0.0
		var olds: int = 0
		for c: Dictionary in cuts:
			if bool(c["last"]):
				shortest_last = minf(shortest_last, float(c["seconds"]))
			else:
				longest_old = maxf(longest_old, float(c["seconds"]))
				olds += 1
		assert_gte(olds, prev_old, "стадия %d: врезок прошлых смертей не меньше" % stage)
		prev_len = length
		prev_n = cuts.size()
		prev_old = olds
		_assert_last_frames_in_order(cuts, last, "стадия %d" % stage)
		assert_gt(shortest_last, longest_old, "последняя смерть дольше, старые мелькают")
		assert_true(bool(cuts[cuts.size() - 1]["last"]), "кончается последней смертью")
	assert_gt(prev_old, 0, "на верхней стадии прошлые смерти врезаются")
	assert_true(DeathShow.flashback_cuts([] as Array[String], older, 2, 4).is_empty(), "кадров нет — флешбека нет")


## ux U29: не больше трёх смен «светлое/тёмное» в секунду при любой стадии, любом числе кадров
## и в обоих режимах.
func test_flashback_never_flips_more_than_three_times_a_second() -> void:
	var limit: int = int(DeathShow.num("flashback", "max_flips_per_second"))
	assert_lte(limit, 3)
	var olders: Array = [[] as Array[String], ["b"] as Array[String], ["b", "c", "d", "e", "f", "g", "h", "i"] as Array[String]]
	for n_last: int in [1, 3, 5, 7, 8]:
		var last: Array[String] = []
		for i: int in range(n_last):
			last.append("a%d" % i)
		for older: Variant in olders:
			for stage: int in range(6):
				for calm: bool in [false, true]:
					var cuts: Array[Dictionary] = DeathShow.flashback_cuts(last, older as Array[String], stage, 4, calm)
					var what: String = "кадров %d, прошлых %d, стадия %d%s" % [n_last, (older as Array).size(), stage,
							", спокойный" if calm else ""]
					assert_lte(DeathShow.flips_per_second(cuts), limit, what)
					for c: Dictionary in cuts:
						assert_gte(float(c["seconds"]), 1.0 / float(limit), "%s: кадр не короче 1/%d с" % [what, limit])
					assert_lte(DeathShow.cuts_length(cuts) + DeathShow.fade_seconds(), 3.0 + 0.001, what)
	# Проверка сама ловит рваную нарезку.
	var ragged: Array[Dictionary] = []
	for i: int in range(6):
		ragged.append({"path": "x", "seconds": 0.1, "last": true})
	assert_gt(DeathShow.flips_per_second(ragged), 3)


func test_calm_flashback_has_longer_frames_and_no_ragged_cuts() -> void:
	var last: Array[String] = ["a0", "a1", "a2", "a3", "a4"]
	var older: Array[String] = ["b", "c", "d", "e", "f", "g"]
	for stage: int in range(4):
		var calm: Array[Dictionary] = DeathShow.flashback_cuts(last, older, stage, 4, true)
		var normal: Array[Dictionary] = DeathShow.flashback_cuts(last, older, stage, 4)
		assert_lte(calm.size(), normal.size(), "стадия %d: кадров не больше обычного" % stage)
		var shortest_normal: float = 99.0
		for c: Dictionary in normal:
			shortest_normal = minf(shortest_normal, float(c["seconds"]))
		for c: Dictionary in calm:
			assert_true(bool(c["last"]) and str(c["path"]) != "", "стадия %d: без врезок и чёрного" % stage)
			assert_gte(float(c["seconds"]), DeathShow.num("calm", "cut_seconds") - 0.001, "кадр держится долго")
			assert_gt(float(c["seconds"]), shortest_normal, "дольше, чем в обычном")
		_assert_last_frames_in_order(calm, last, "спокойный, стадия %d" % stage)
		assert_almost_eq(DeathShow.cuts_length(calm), DeathShow.cuts_length(normal), 0.001, "длина та же")
	var taped: Array[String] = ["p0000000.png", "p0000100.png", "t0000000.png", "t0000900.png", "t0002100.png"]
	for c: Dictionary in DeathShow.flashback_cuts(taped, older, 1, 4, true):
		assert_true(str(c["path"]).begins_with("t"), "кадров обычной игры в нём нет")


func _camp() -> Node3D:
	var scene: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	return scene


## #607: «Петля» — главный звук возврата: остальное под ней тише, и при частой смерти она звучит целиком.
func test_return_motif_leads_and_plays_whole() -> void:
	var m: Dictionary = DeathShow.conf().motif
	assert_gt(float(m.gain), float(m.gasp), "громче вдоха")
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	for repeat: bool in [false, true]:
		show._repeat = repeat
		assert_almost_eq(show.lids_seconds(), float(m.cut) + float(m.heart), 0.001, "без воспоминания глаза распахиваются на удар сердца")
		# Веки дрогнули — воспоминание оборвалось; до удара сердца глаза успевают открыться.
		show._under_lids = true
		show._cut_all = 1.0
		show._open_at = 4.0
		show._flash_left = 3.5
		assert_almost_eq(show.motif_lead() - 0.5 + show.opening(), float(m.cut) + float(m.heart), 0.001, "и после воспоминания")
	var sound: Node = DeathShow.Sound.new()
	add_child_autofree(sound)
	sound.setup(DeathShow.conf().memory, DeathShow.conf().dying)
	sound.cue("thread")
	var thread: AudioStreamPlayer = sound._voices[0]
	sound.motif()
	assert_true(sound._motif.playing)
	assert_lt(sound._motif.get_playback_position(), 0.1, "с начала")
	await wait_seconds(0.7)
	assert_almost_eq(thread.volume_linear, float(m.under), 0.02, "воспоминание отступило")
	sound.motif()
	sound.wake(false)
	await wait_seconds(0.6)
	var gasp: AudioStreamPlayer = sound._voices[0]
	assert_almost_eq(gasp.volume_linear, float(m.gasp), 0.02, "вдох не убавлен второй раз")
	assert_true(sound._motif.playing, "вдох её не обрывает")


func test_same_death_is_counted_by_cause_and_killer() -> void:
	var was: Array[Dictionary] = Head.deaths
	Head.deaths = [{"way": "blade", "by": "a"}, {"way": "blade", "by": "b"}, {"way": "blade", "by": "a"},
			{"way": "poison", "by": ""}, {"way": "blade", "by": "a"}] as Array[Dictionary]
	var counts: Array[int] = []
	for n: int in range(1, 6):
		counts.append(DeathShow.times_died(n))
	assert_eq(counts, [1, 1, 2, 1, 3] as Array[int], "другой убийца или причина — счёт заново")
	Head.deaths = was


## Уже в лагере показ не закрывает игру: мир идёт, слова слышны, но ввода ещё нет.
func test_waking_blocks_input_but_does_not_cover_the_camp() -> void:
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	for phase: DeathShow.Phase in [DeathShow.Phase.DYING, DeathShow.Phase.FLASHBACK, DeathShow.Phase.EYES]:
		show.phase = phase
		assert_true(show.covering())
	show.phase = DeathShow.Phase.WAKING
	assert_true(show.blocking())
	assert_false(show.covering())
	show.phase = DeathShow.Phase.IDLE
	assert_false(show.covering())


## Рядом и так вот-вот заговорят по распорядку — своего оклика после возврата не нужно.
func test_scheduled_words_nearby_silence_the_greeting() -> void:
	TestKit.reset(1, true)
	var spoken: int = -1
	for at: int in range(WorldState.step + 1, WorldState.step + 3 * Clock.STEPS_PER_DAY):
		for id: Variant in Timeline.by_step.get(at, []):
			var e: Dictionary = Timeline.events[str(id)]
			if spoken < 0 and not (e["lines"] as Array).is_empty() and Rules.check(e["if"]) and str(e["lines"][0]["who"]) != "noah":
				spoken = at
				var who: Vector2i = WorldState.person_cell(str(e["lines"][0]["who"]))
				WorldState.npcs[str(e["lines"][0]["who"])]["out"] = ""
				WorldState.noah_x = who.x
				WorldState.noah_y = who.y
	assert_gt(spoken, 0, "есть слова по распорядку")
	assert_true(Foresight.someone_speaks_soon(spoken - 1))
	WorldState.noah_x += 60
	assert_false(Foresight.someone_speaks_soon(spoken - 1), "далеко — не слышно")
	TestKit.reset()


func test_headless_return_does_not_wait_for_the_eyes() -> void:
	var show: DeathShow = DeathShow.new()
	add_child_autofree(show)
	assert_false(show.play_return())
	TestKit.die()
	Head.flashback_pending = true
	assert_false(show.play_return())
	assert_false(show.blocking())
	assert_true(Head.flashback_pending)
	Head.flashback_pending = false


func test_without_graphics_nothing_is_captured_and_the_head_is_untouched() -> void:
	assert_false(DeathShow.can_capture(), "тесты идут без графики")
	var camp: Node3D = _camp()
	assert_false(LoopManager.present_deaths, "без графики флешбек не ждёт показа")
	var show: DeathShow = camp.get("_show")
	show.force_show = true  # показ и без графики — снимать нечем
	var view: WorldView = camp.get("_view")
	World.submit("debug_die:debug")
	World.advance(1)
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
	show.advance(DeathShow.dying_seconds() * 0.5)
	await wait_seconds(WorldView.CONE_OUT + 0.15)
	assert_false((view.get("_stealth").get("_dark") as MeshInstance3D).visible, "умер — конуса зрения не видно")
	show.advance(DeathShow.dying_seconds())
	assert_false(show.holding(), "показ кончился")
	assert_ne(camp.get("_view"), view, "вид пересобран по восстановленному миру")
	assert_false(show.blocking(), "кадров нет — флешбека нет")
	assert_null(show.eye_viewport(), "без графики камеры глаз нет")
	assert_false((Head.deaths[0] as Dictionary).has("frames"), "кадров нет — путей нет")
	assert_eq_deep(Head.to_dict(), head)
	assert_gt(show.phantom_left(), 0.0, "фантомная боль началась")


func test_last_breath_fades_with_the_screen() -> void:
	var sound: DeathShow.Sound = DeathShow.Sound.new()
	add_child_autofree(sound)
	sound.setup(DeathShow.conf().memory, DeathShow.conf().dying)
	sound.cue("fading")
	var breath: AudioStreamPlayer = sound._voices[0]
	sound.muffle(0.7, 0.5)
	assert_almost_eq(breath.volume_linear, 0.5, 0.001)
	sound.muffle(0.8, 1.0)
	assert_lt(breath.volume_linear, 0.001)
	assert_lt(sound._air.volume_linear, 0.001)


## Падение идёт с обычной скоростью и у новой, и у повторной смерти (решение автора 25.12.2026).
func test_fall_plays_at_normal_speed_and_fades_after_the_ground() -> void:
	for fresh: bool in [true, false]:
		var camp: Node3D = _camp()
		var show: DeathShow = camp.get("_show")
		var view: WorldView = camp.get("_view")
		show.force_show = true
		assert_true(show.begin({"new": fresh}, view))
		assert_eq((view.figure.get("_noah_anim") as AnimationPlayer).speed_scale, 1.0, "без замедления")
		assert_almost_eq(view.gaze.hit, DeathGaze.HIT, 0.001)
		assert_almost_eq(show._contact, view.figure.landing, 0.001, "звук и затемнение — от касания земли")
		show.advance(show._contact)
		assert_eq(float(show._ink_mat.get_shader_parameter("black")), 0.0)
		var tail: float = DeathShow.num("dying", "fade_end_new" if fresh else "fade_end")
		show.advance(tail - 0.25)
		assert_between(float(show._ink_mat.get_shader_parameter("black")), 0.5, 1.0)
		assert_true(show.holding())
		show.advance(0.251)
		assert_false(show.holding())


## Лужа под Ноем (#626): ждёт, пока тело ляжет, и бывает только от клинка и стрелы. Без графики её нет.
func test_the_pool_waits_for_the_body_and_only_for_steel() -> void:
	assert_eq(LastSight.POOLS, ["blade", "arrow"] as Array[String])
	for way: String in LastSight.POOLS:
		assert_true(LastSight.BLOOD.has(way), way)
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	var view: WorldView = camp.get("_view")
	assert_false(view.figure.wound().is_finite(), "живой — раны нет")
	show.force_show = true
	assert_true(show.begin({"new": true}, view))
	show.advance(show._contact)
	assert_false(show._bled, "тело ещё проскальзывает")
	show.advance(DeathShow.POOL_AFTER + 0.01)
	assert_true(show._bled)
	assert_null(show._pool, "без графики лужи нет")
	assert_eq(float(show._ink_mat.get_shader_parameter("blood")), 0.0, "и красить нечего")
	var pool: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://wash/wash.json"))
	assert_gt(float(pool.blood_pool_seconds), DeathShow.num("dying", "fade_end_new") - DeathShow.POOL_AFTER)
	assert_between(float(pool.blood_pool_m), 0.5, 0.9)
	var cam: Camera3D = Camera3D.new()
	add_child_autofree(cam)
	cam.look_at_from_position(Vector3(6.0, 9.0, 6.0), Vector3.ZERO)
	var shift: Vector3 = WorldView.pool_shift(cam)
	assert_almost_eq(shift.length(), WorldView.POOL_FRONT, 0.001)
	assert_almost_eq(shift.y, 0.0, 0.001, "по земле")
	assert_gt(shift.dot(cam.global_position), 0.0, "к зрителю: дальний край лужи прячется за телом")
	assert_eq(WorldView.pool_shift(null), Vector3.ZERO)


## Ноги, вскинутые падением, успевают лечь до век и в первой смерти: иначе они закрывают убийцу (#617).
func test_the_legs_settle_before_the_lids_close() -> void:
	for fresh: bool in [true, false]:
		var camp: Node3D = _camp()
		var show: DeathShow = camp.get("_show")
		var figure: NoahFigure = (camp.get("_view") as WorldView).figure
		show.force_show = true
		assert_true(show.begin({"new": fresh}, camp.get("_view")))
		var player: AnimationPlayer = figure.get("_noah_anim")
		var clip: Animation = player.get_animation(&"death_back")
		var sk: Skeleton3D = figure.get("_noah_skeleton")
		var down: float = 0.0
		for i: int in int(clip.length / 0.02):
			for side: String in ["LeftFoot", "RightFoot"]:
				if NoahFigure.bone_pose_at(clip, sk, sk.find_bone(side), 0.02 * float(i)).origin.y > 0.15:
					down = 0.02 * float(i)
		var paths: Array[String] = ["p0002900.png"]
		for k: int in ceili(show._fade_end * 30.0) + 1:
			paths.append("t%07d.png" % roundi(minf(float(k) / 30.0, show._fade_end) * 1000.0))
		var memory: DeathShow.Memory = DeathShow.Memory.new(DeathShow.conf().memory)
		var times: Array[float] = memory.edit(paths)
		var at: int = ceili(down * 30.0) + 1
		var lids: float = memory.finish - DeathShow.num("eyes", "closed" if fresh else "closed_repeat")
		assert_lt(times[at], lids - 0.15, "новая %s: ноги легли, пока глаза ещё смотрят" % fresh)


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


## Три стоп-кадра во временной папке теста (не в user://deaths/ — там кадры игры).
func _frames() -> Array:
	DirAccess.make_dir_recursive_absolute(TMP)
	var paths: Array = []
	for i: int in range(3):
		var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2 * float(i), 0.3, 0.4))
		var p: String = "%s%d.png" % [TMP, i]
		assert_eq(img.save_png(p), OK)
		paths.append(p)
	return paths


## U2: строка о смерти и возврате — словами Ноя и только после флешбека, не под ним.
func test_death_line_comes_after_the_flashback_not_under_it() -> void:
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	show.force_show = true
	LoopManager.present_deaths = true  # как с графикой: флешбек ждёт показа
	var paths: Array = _frames()
	# Кадры «сняты» до восстановления мира (без графики камера глаз не снимает).
	var put: Callable = func(_info: Dictionary) -> void:
		(Head.deaths[Head.deaths.size() - 1] as Dictionary)["frames"] = paths
	LoopManager.death_presenting.connect(put)
	World.submit("debug_die:debug")
	World.advance(1)
	LoopManager.death_presenting.disconnect(put)
	assert_true(show.holding(), "идёт показ смерти")
	show.advance(DeathShow.dying_seconds() + 0.5)
	assert_eq(show.phase, DeathShow.Phase.FLASHBACK, "после показа — флешбек")
	var words: String = ArcData.death_words("debug")
	var hud: Hud = camp.get("_hud")
	assert_true(hud.return_line.begins_with(words), "строка словами Ноя: %s" % hud.return_line)
	camp.call("_process", 0.1)
	var messages: Control = camp.get("_messages")
	assert_false(messages.visible, "под флешбеком строк и мыслей нет")
	for i: int in range(80):
		show.advance(0.05)
	assert_false(show.blocking(), "флешбек кончился")
	camp.call("_process", 0.1)
	var thought: Label = camp.get("_thought")
	assert_true(messages.visible and thought.visible, "после флешбека — строка видна")
	assert_true(thought.text.contains(words), "строка о смерти — после флешбека: %s" % thought.text)
	_cleanup(TMP)


func test_phantom_pain_is_on_the_portrait_not_the_screen_edge() -> void:
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	for ch: Node in show.get_children():
		assert_null(ch.get_script(), "у показа нет своего рисунка по краю экрана: %s" % ch.name)
	var face: TextureRect = camp.get("_noah_face")
	var stage_face: String = str(Growth.stage()["id"])
	var pain_face: Texture2D = Portraits.texture("noah", str((DeathShow.conf()["phantom"] as Dictionary)["face"]))
	assert_not_null(pain_face, "лицо боли — из портретов Ноя")
	assert_ne(pain_face, Portraits.texture("noah", stage_face))
	camp.call("_update_player_view")
	assert_eq(face.texture, Portraits.texture("noah", stage_face), "без боли — лицо стадии")
	assert_eq(face.self_modulate, Color.WHITE)
	show.start_phantom()
	camp.call("_update_player_view")
	assert_eq(face.texture, pain_face, "после возврата болит — лицо боли")
	var tint: Color = face.self_modulate
	assert_ne(tint, Color.WHITE, "и оттенок")
	var secs: float = DeathShow.num("phantom", "seconds")
	Clock.paused = true
	show.advance(secs)
	assert_eq(show.phantom_left(), secs, "часы стоят — боль не проходит")
	Clock.paused = false
	show.advance(secs * 0.5)
	camp.call("_update_player_view")
	assert_eq(face.texture, pain_face, "полминуты ещё не прошло")
	assert_gt(face.self_modulate.g, tint.g, "оттенок тает")
	show.advance(secs * 0.5 + 0.1)
	camp.call("_update_player_view")
	assert_eq(show.phantom_left(), 0.0)
	assert_eq(face.texture, Portraits.texture("noah", stage_face), "прошло — лицо стадии")
	assert_eq(face.self_modulate, Color.WHITE)
	assert_eq(DeathShow.noah_face("edge", 0.0), "edge")


func test_calm_flashback_setting_is_saved_and_used() -> void:
	Settings.load_once()
	var was: bool = Settings.calm_flashback
	var path: String = "user://test_settings.json"
	Settings.calm_flashback = true
	Settings.save(path)
	Settings.calm_flashback = false
	Settings.load_from(path)
	assert_true(Settings.calm_flashback, "настройка переживает перезапуск")
	DirAccess.remove_absolute(path)
	TestKit.die()
	var camp: Node3D = _camp()
	var show: DeathShow = camp.get("_show")
	show.force_show = true
	(Head.deaths[0] as Dictionary)["frames"] = _frames()
	assert_true(show.play_flashback())
	assert_true(show.calm_now(), "флешбек спокойный")
	for i: int in range(80):
		show.advance(0.05)
	assert_false(show.blocking(), "и кончается")
	Settings.calm_flashback = false
	assert_true(show.play_flashback())
	assert_false(show.calm_now(), "выключили — обычный")
	Settings.calm_flashback = was
	_cleanup(TMP)


func test_draft_and_game_do_not_share_or_display_each_others_frames() -> void:
	var save := LoopManager.save_path
	var original := DeathShow.frames_dir(1) + "0.png"
	assert_eq(original, "user://deaths/1/0.png")
	LoopManager.save_path = "user://draft.json"
	var draft := DeathShow.frames_dir(1) + "0.png"
	assert_eq(draft, "user://draft_deaths/1/0.png")
	assert_false(DeathShow.profile_frame(original))
	assert_true(DeathShow.profile_frame(draft))
	assert_eq(DeathMoment.frame_of({"frames":[original]}), "")
	LoopManager.save_path = save
	assert_true(DeathShow.profile_frame(original))
	assert_false(DeathShow.profile_frame(draft))
	assert_eq(DeathMoment.frame_of({"frames":[draft]}), "")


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
	assert_eq(DeathShow.keep_deaths(), 12, "заглушка: 12 смертей")
	assert_eq(left, ["14", "15", "5"] as Array[String], "хранятся последние %d смертей" % DeathShow.keep_deaths())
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
