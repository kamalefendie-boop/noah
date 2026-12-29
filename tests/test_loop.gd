extends GutTest
## Петля: мир откатывается, голова — нет; новизна смерти; смерть одним файлом.


func before_each() -> void:
	TestKit.reset()


## Дойти до шага, после которого не пишется контрольный отпечаток, чтобы запись жизни
## перед смертью можно было предсказать точно.
func _align_off_minute() -> void:
	while (WorldState.step + 1) % Clock.STEPS_PER_MINUTE == 0:
		World.step()


func test_loop_does_not_leak() -> void:
	World.submit("move:30,30,run")
	TestKit.steps(37)
	_align_off_minute()

	var from_point: String = Head.current_point
	var death_step: int = WorldState.step
	var death_cell: Vector2i = WorldState.noah_cell()
	var heading: int = WorldState.noah_heading
	var head_before: Dictionary = Head.to_dict()
	var expected_record: Dictionary = Recorder.to_dict()
	(expected_record["commands"] as Array).append([death_step, 0, "debug_die:debug"])

	# Ожидаемую точку и состояние потока головы считаем копией генератора.
	var rng_copy: RandomNumberGenerator = RandomNumberGenerator.new()
	Rng.load_into(rng_copy, head_before["rng_head"])
	# Возврат — в закреплённую точку (#117): без пробуждений это та же точка, поток головы не тратится.
	var expected_point: String = from_point

	TestKit.die("debug")

	# Мир равен снимку точки возврата; единственное отличие — Ной стоит застывший
	# (noah_frozen_until, stress.json → death; в снимке точки — 0).
	var world_after: String = WorldState.fingerprint()
	var live: Dictionary = WorldState.snapshot()
	assert_eq(Head.current_point, expected_point)
	var snap: Dictionary = ArcData.snapshot(expected_point)
	assert_eq(int(snap.get("noah_frozen_until", 0)), 0, "в снимке точки Ной не застыл")
	WorldState.restore(snap)
	var diff: Array[String] = _diff_keys(live, WorldState.snapshot())
	assert_eq(diff, ["noah_frozen_until"] as Array[String], "после смерти мир отличается от снимка только застыванием")
	assert_eq(int(live["noah_frozen_until"]), WorldState.step + Development.frozen_steps)
	assert_gt(Development.frozen_steps, 0)
	WorldState.noah_frozen_until = int(live["noah_frozen_until"])
	assert_eq(world_after, WorldState.fingerprint(), "мир после смерти = снимок точки + застывание")

	# Голова отличается ровно на ожидаемое — сравниваем целиком.
	var expected: Dictionary = head_before.duplicate(true)
	(expected["deaths"] as Array).append({
		"cause": "debug", "way": "debug", "by": LoopManager.UNKNOWN, "step": death_step, "x": death_cell.x, "y": death_cell.y,
		"from": from_point, "to": expected_point, "new": true, "point": false, "arc": "arc1",
		"heavy": false, "fresh": false, "stale": false, "rec": 0 if Replay.replayable(expected_record) else -1,
		"leaf": {"duration": death_step - int(head_before.ink.start), "rescues": 0, "secrets": 0,
				"betrayals": 0, "life": 1},
		"further": false, "dir": heading, "hit": [],  # поза тени смерти (#386)
	})
	# В следующую жизнь переходят наблюдения за прежней. Новый маршрут пока пуст.
	expected["previous_ink"] = {"places": head_before.ink.places, "seen": head_before.ink.seen}
	expected.ink.places = []
	expected.ink.seen = {}
	expected["stress"] = 1
	expected["top_stage"] = 0  # смерть запомнила достигнутую стадию (ревью избыточности B6)
	expected["skill_points"] = 0  # новая причина, но ничего не узнал — без очка (тест 17)
	expected["life"] = 2
	expected["total_lives"] = 2
	expected["current_point"] = expected_point
	expected["facts_at_life_start"] = 0
	# У точки — последняя жизнь, которую есть что повторить (одно решение до смерти — нечего: повтор
	# встал бы на нём же; аудит Fable 11 декабря 2026, П2).
	(expected["recordings"] as Dictionary)[from_point] = [expected_record] if Replay.replayable(expected_record) else []
	expected["scars"] = Head.to_dict()["scars"]
	# Раздача карт тянет тот же поток головы после выбора точки: повторяем её на копии.
	var actual: Dictionary = Head.to_dict()
	Rng.load_into(Rng.head, Rng.dump(rng_copy))
	Head.skill_deal.clear()
	Development.deal("debug")
	expected["rng_head"] = Rng.dump(Rng.head)
	expected["skill_deal"] = Head.to_dict()["skill_deal"]
	assert_eq_deep(actual, expected)

	# Новая жизнь начинается с пустой записью и пустой очередью.
	assert_eq((Recorder.to_dict()["commands"] as Array).size(), 0)
	assert_eq(World.queue.size(), 0)


func test_death_written_as_one_file() -> void:
	World.submit("move:30,30")
	TestKit.steps(20)
	TestKit.die("debug")
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_false(data.is_empty(), "файл записан при смерти")
	var live_world: String = WorldState.fingerprint()
	var head_in_file: Dictionary = data["head"]
	assert_eq((head_in_file["deaths"] as Array).size(), 1, "смерть записана один раз")
	assert_eq(int(head_in_file["life"]), 2)
	WorldState.restore(data["world"])
	assert_eq(WorldState.fingerprint(), live_world, "в файле уже восстановленный мир")
	var frozen_until: int = WorldState.noah_frozen_until
	WorldState.restore(ArcData.snapshot(Head.current_point))
	WorldState.noah_frozen_until = frozen_until  # Ной после возврата стоит застывший
	assert_eq(WorldState.fingerprint(), live_world, "и он равен снимку точки возврата")


## Ключи мира, в которых два снимка расходятся (сравнение через JSON — как в отпечатке).
func _diff_keys(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var keys: Dictionary = {}
	for k: Variant in a:
		keys[k] = true
	for k: Variant in b:
		keys[k] = true
	for k: Variant in keys:
		if JSON.stringify(a.get(k)) != JSON.stringify(b.get(k)):
			out.append(str(k))
	out.sort()
	return out


func test_no_more_steps_after_death_in_same_frame() -> void:
	World.submit("debug_die:debug")
	var done: int = World.advance(50)
	assert_eq(done, 1)
	assert_eq(WorldState.step, int(ArcData.point(Head.current_point)["step"]))


func test_one_death_per_step() -> void:
	World.submit("debug_die:debug")
	World.submit("debug_die:debug_heavy")
	World.step()
	assert_eq(Head.deaths.size(), 1)
	assert_eq(Head.deaths[0]["cause"], "debug")


func test_never_returns_forward() -> void:
	var points: Array[Dictionary] = ArcData.return_points()
	TestKit.reset(777)
	for i: int in range(30):
		# Прыгаем вперёд на случайное (детерминированное) число часов и умираем.
		TestKit.steps(Clock.STEPS_PER_HOUR * (i % 7))
		var death_step: int = WorldState.step
		TestKit.die("debug" if i % 2 == 0 else "debug_heavy")
		var p: Dictionary = ArcData.point(Head.current_point)
		assert_true(int(p["step"]) <= death_step or Head.current_point == str(points[0]["id"]),
				"жизнь %d: точка %s позже смерти" % [Head.life, Head.current_point])
