extends GutTest
## Короткая подмена начала арки проверяет границу обучения независимо от длины маршрута.

const SEED: int = 3391


func before_each() -> void:
	TestKit.reset(SEED)
	var start: Dictionary = ArcData.start().duplicate(true)
	var first: int = int(ArcData.return_points()[0]["step"])
	start["time"] = Clock.format_step(first - 3 * Clock.STEPS_PER_MINUTE)
	ArcData.overlay["start.json"] = start
	ArcData.overlay["prologue.json"] = {"focus": [{"id": "begin", "if": [], "cell": start["noah"]}]}
	World.load_arc()


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()


func test_new_game_uses_start_and_does_not_record_tutorial() -> void:
	LoopManager.new_game(SEED)
	assert_true(Prologue.active())
	assert_eq(Head.current_point, "")
	assert_false(Replay.can_start())
	var fp: String = WorldState.fingerprint()
	WorldState.restore(SnapshotBuilder.start_snapshot())
	assert_eq(WorldState.fingerprint(), fp)
	World.submit("look:3")
	World.apply_queued()
	assert_eq(WorldState.noah_dir, 3)
	World.submit("sneak:on")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_true(WorldState.sneak)
	assert_true(Recorder.commands.is_empty())
	assert_true(Recorder.fingerprints.is_empty())


func test_no_prologue_keeps_first_snapshot() -> void:
	ArcData.overlay["prologue.json"] = {}
	World.load_arc()
	LoopManager.new_game(SEED)
	assert_false(Prologue.active())
	assert_eq(Head.current_point, ArcData.first_point_id())
	var fp: String = WorldState.fingerprint()
	WorldState.restore(Snapshots.for_point(ArcData.first_point_id()))
	assert_eq(WorldState.fingerprint(), fp)


func test_first_point_starts_recording_without_replacing_world() -> void:
	LoopManager.new_game(SEED)
	World.submit("sneak:on")
	TestKit.steps(Prologue.first_step - WorldState.step - 1)
	assert_true(Prologue.active())
	World.step()
	assert_false(Prologue.active())
	assert_true(Snapshots.is_wake(Head.current_point), "точка ноль — пробуждение этой жизни (#226)")
	assert_eq(Head.current_point, Head.zero())
	assert_true(WorldState.sneak)
	assert_true(Recorder.commands.is_empty())
	assert_true(Recorder.fingerprints.is_empty())
	World.submit("sneak:off")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq_deep(Recorder.commands, [[Prologue.first_step, 0, "sneak:off"]])
	assert_eq(Recorder.fingerprints.size(), 1)


func test_continued_prologue_is_not_offered_for_replay_even_after_load() -> void:
	LoopManager.new_game(SEED)
	World.submit("sneak:on")
	TestKit.steps(Prologue.first_step - WorldState.step)
	World.submit("sneak:off")
	World.step()
	World.submit("sneak:on")
	World.step()
	assert_eq(Recorder.commands.size(), 2)
	assert_true(LoopManager.save())
	Recorder.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	TestKit.die()
	assert_eq(Head.last_death()["rec"], -1)
	assert_true(Replay.lives_here().is_empty())
	assert_false(Replay.start(0))

	# Следующая жизнь начинается из снимка и уже доступна для повтора.
	TestKit.steps(maxi(0, WorldState.noah_frozen_until - WorldState.step))
	World.submit("sneak:on")
	World.step()
	World.submit("sneak:off")
	World.step()
	TestKit.die()
	assert_eq(Replay.lives_here(), [0] as Array[int])
	assert_true(Replay.start(0))


## Точка ноль — мир игрока (каркас, разделы 3 и 6; #226): смерть после пролога возвращает туда, где
## Ной был в конце пролога, а не в снимок, собранный без него.
func test_death_after_prologue_returns_to_the_players_world() -> void:
	LoopManager.new_game(SEED)
	World.submit("sneak:on")
	TestKit.steps(Prologue.first_step - WorldState.step)
	assert_false(Prologue.active())
	var zero: String = Head.current_point
	assert_eq(Head.zero_point, zero)
	assert_eq(Snapshots.point_step(zero), Prologue.first_step)
	assert_false(bool(ArcData.snapshot(ArcData.first_point_id()).get("sneak", false)), "в каноническом снимке Ной не крадётся")
	World.submit("sneak:off")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	TestKit.die()
	assert_eq(Head.current_point, zero)
	assert_eq(WorldState.step, Prologue.first_step)
	assert_true(WorldState.sneak, "сделанное в прологе осталось")
	assert_eq(str(Development.breakdown_depths()["far"]), zero, "глубокий срыв ведёт в точку ноль этой жизни")
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.zero(), zero, "переживает сохранение")


func test_death_on_last_tutorial_step_returns_without_recording() -> void:
	LoopManager.new_game(SEED)
	TestKit.steps(Prologue.first_step - WorldState.step - 1)
	TestKit.die()
	assert_eq(Head.life, 2)
	assert_eq(Head.current_point, ArcData.first_point_id())
	assert_eq(WorldState.step, Prologue.first_step)
	assert_false(Head.recordings.has(""))
	assert_false(Head.recordings.has(ArcData.first_point_id()))
	assert_eq(Head.last_death()["rec"], -1)
	assert_true(Prologue.take_focus().is_empty())


func test_save_keeps_world_and_seen_focus_until_a_new_game() -> void:
	LoopManager.new_game(SEED)
	World.step()
	assert_eq(Prologue.take_focus().get("id"), "begin")
	var fp: String = WorldState.fingerprint()
	assert_true(LoopManager.save())
	Head.reset()
	WorldState.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(WorldState.fingerprint(), fp)
	assert_true(Prologue.active())
	assert_eq(Head.prologue_seen, ["begin"] as Array[String])
	assert_true(Prologue.take_focus().is_empty())
	TestKit.die()
	assert_eq(Head.prologue_seen, ["begin"] as Array[String])
	assert_false(Prologue.active())
	LoopManager.new_game(SEED)
	assert_true(Head.prologue_seen.is_empty())


func test_version_seven_continues_without_restarting_tutorial() -> void:
	var data: Dictionary = LoopManager.save_data()
	data["version"] = 7
	(data["head"] as Dictionary).erase("prologue_seen")
	var fp: String = WorldState.fingerprint()
	Head.reset()
	WorldState.reset()
	assert_true(LoopManager.load_save_data(data))
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Head.current_point, ArcData.first_point_id())
	assert_false(Prologue.active())
	assert_true(Head.prologue_seen.is_empty())
	assert_eq(int(LoopManager.save_data()["version"]), 8)
