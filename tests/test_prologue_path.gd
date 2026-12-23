extends GutTest
## Идём по обучению с начала новой игры, не выдавая Ною вещей, знаний и исходов напрямую.


func test_prologue_path_reaches_first_point() -> void:
	TestKit.reset()
	assert_eq(World.data_errors, [] as Array[String])
	if not World.data_errors.is_empty():
		return
	LoopManager.new_game(12345)
	var start: int = WorldState.step
	var knives: int = int(WorldState.items["knives"])
	var path: Dictionary = ArcData.load_json("paths/prologue.json")
	var ctx: Dictionary = {}
	var errors: Array[String] = []
	var follow: Callable = func() -> void: Prologue.collect()  # как сцена: раз в шаг мира
	World.ticked.connect(follow)
	for step: Dictionary in path["plan"]:
		var at: String = "%s, %s" % [Clock.format_step(WorldState.step), step]
		if not _play(step, ctx, at, errors) or Head.life != 1:
			World.ticked.disconnect(follow)
			fail_test("%s — шаг не удался: %s" % [at, errors])
			return
	World.ticked.disconnect(follow)
	assert_eq(int(WorldState.items["knives"]), knives, "нож после боя снова на перевязи")
	assert_eq(WorldState.noah_wounds, 0, "перевязанная рана зажила")
	var seconds: float = float(WorldState.step - start) / Clock.STEPS_PER_SECOND
	assert_between(seconds, 600.0, 900.0, "от десяти до пятнадцати минут на x1")
	assert_eq(WorldState.step, int(ArcData.return_points()[0]["step"]))
	var data: Dictionary = ArcData.load_json("prologue.json")
	for focus: Dictionary in data["focus"]:
		assert_has(Head.prologue_seen, focus["id"], "урок сделан: " + str(focus["id"]))


func _play(step: Dictionary, ctx: Dictionary, at: String, errors: Array[String]) -> bool:
	if step.has("cmd"):
		World.step()  # событие на границе минуты начинает бой
		if not Combat.is_noah_turn():
			errors.append("нет хода Ноя")
			return false
		World.submit(str(step["cmd"]))
		World.step()
		if Combat.is_noah_turn():
			World.submit("cend")
			World.step()
		if Combat.is_active():
			errors.append("бой не завершился")
		return not Combat.is_active()
	if step.has("button"):
		# Мгновенные действия не посылают Actions.finished, которого ждёт Paths.plan_step.
		var id: String = str(step["button"])
		if not Actions.can_start(id):
			return false
		World.submit("action:" + id)
		World.step()
		if id == "b:hide":
			assert_true(WorldState.hidden)
			assert_eq(Senses.light_at(WorldState.noah_cell()), Senses.DIM, "укрылись в тени")
		return true
	if step.has("dose_for"):
		return Actions.dose_tier(str(step["dose_for"]), str(step["item"])) == step["tier"]
	if step.has("check"):
		return World.check(str(step["check"]))
	if step.has("errand"):
		return WorldState.errand.get("id") == step["errand"] and WorldState.errand.get("status") == "done"
	return Paths.plan_step(step, ctx, at, errors) == "ok"
