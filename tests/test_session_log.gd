extends GutTest
## Лог для теста на друзьях (раздел 17): события сессии и итог прохождения пишутся в файлы,
## мир и голову лог не трогает.

const DIR: String = "user://test_logs/"
const FIGHT: String = "test_log_fight"


func before_each() -> void:
	TestKit.reset()
	_clean()
	SessionLog.start(DIR)


func after_each() -> void:
	SessionLog.stop()
	Combat.combats.erase(FIGHT)
	_clean()


func _clean() -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var text: String = FileAccess.get_file_as_string(SessionLog.session_path())
	for l: String in text.split("\n", false):
		out.append(JSON.parse_string(l))
	return out


func _kinds() -> Array[String]:
	var out: Array[String] = []
	for l: Dictionary in _lines():
		out.append(str(l["kind"]))
	return out


func _events(kind: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for line: Dictionary in _lines():
		if line["kind"] == kind:
			result.append(line)
	return result


func _command(cmd: String) -> void:
	World.submit(cmd)
	World.apply_queued()


func _place_noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func test_sleep_log_uses_game_hours_and_the_actual_wake_reason() -> void:
	Body.lie_down()
	WorldState.step += 2 * Clock.STEPS_PER_HOUR
	Body.wake("rested")
	Body.wake()
	WorldState.noah_woke_at = WorldState.step - Clock.STEPS_PER_DAY
	WorldState.noah_still_since = WorldState.noah_woke_at
	Body.on_step(WorldState.step)
	assert_eq(WorldState.noah_sleep, "collapse")
	WorldState.step += Clock.STEPS_PER_HOUR / 2
	Perception.make_noise(WorldState.noah_cell(), Perception.LOUD)
	var rows: Array[Dictionary] = _events("sleep")
	assert_eq(rows.size(), 2)
	if rows.size() == 2:
		assert_eq(rows[0]["mode"], "bed")
		assert_eq(rows[0]["reason"], "rested")
		assert_eq(rows[0]["hours"], 2.0)
		assert_eq(rows[1]["mode"], "collapse")
		assert_eq(rows[1]["reason"], "noise")
		assert_eq(rows[1]["hours"], 0.5)


func test_session_starts_and_deaths_count_rewards_streak_and_points() -> void:
	assert_eq(_kinds()[0], "session_start")
	TestKit.die("debug")  # жизнь без награды
	var s: Dictionary = SessionLog.summary()
	assert_eq(int(s["lives_without_reward"]), 1)
	assert_eq(int(s["longest_without_reward"]), 1)
	var fact: String = str((ArcData.facts()[0] as Dictionary)["id"])
	Knowledge.learn(fact)
	Growth.fought(["kind:spear"] as Array[String])  # копилка дала очко (#284)
	TestKit.die("debug_heavy")
	s = SessionLog.summary()
	assert_eq(int(s["lives_without_reward"]), 0, "награда обрывает серию")
	assert_eq(int(s["longest_without_reward"]), 1)
	assert_eq(int(s["points"]), 1)
	assert_eq((s["points_by_source"] as Dictionary).get("fight"), 1)
	assert_eq(int(s["deaths"]), 2)
	var deaths: Array[Dictionary] = []
	for l: Dictionary in _lines():
		if l["kind"] == "death":
			deaths.append(l)
	assert_eq(deaths.size(), 2)
	assert_eq(deaths[1]["rewards"], ["fact", "point"])
	assert_true(deaths[1].has("familiar_s") and deaths[1].has("life_s"))
	var woke: Dictionary = s["woke_at"]
	var total: int = 0
	for k: Variant in woke:
		total += int(woke[k])
	assert_eq(total, 2, "где просыпался — по каждой смерти")
	assert_true(FileAccess.file_exists(DIR + "playthrough_%s.json" % str(Head.playthrough_seed)),
			"итог прохождения пишется при смерти")


func test_actions_how_answers_wine_and_exit() -> void:
	Actions._finish("ring_alarm")
	SessionLog.how_answer("yon", "how_silent", "how_silent")
	SessionLog.how_answer("yon", "how_lie", "how_silent")
	SessionLog.promise("yon", "promised")
	SessionLog.promise("yon", "paid")
	var s: Dictionary = SessionLog.summary()
	assert_eq((s["actions"] as Dictionary).get("ring_alarm"), 1)
	assert_eq(int(s["how_repeated"]), 1)
	assert_eq((s["wine"] as Dictionary).get("promised"), 1)
	assert_eq((s["wine"] as Dictionary).get("paid"), 1)
	SessionLog.exit()
	assert_false(SessionLog.enabled)
	var last: Dictionary = _lines()[-1]
	assert_eq(last["kind"], "exit")
	assert_true((last["last_minute"] as Array).size() >= 3, "что было за минуту до выхода")
	var saved: Dictionary = SaveFile.read(DIR + "playthrough_%s.json" % str(Head.playthrough_seed))
	assert_eq((saved["exits"] as Array).size(), 1)
	assert_eq(int(saved["sessions"]), 1)


## ux U29: сколько прошло от смерти до первого нажатия игрока (одно событие на смерть).
func test_time_from_death_to_first_input() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	SessionLog._input(key)
	assert_false(_kinds().has("death_first_input"), "до смерти ждать нечего")
	TestKit.die("debug")
	SessionLog.screen = "death"
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	SessionLog._input(click)
	SessionLog._input(key)
	var firsts: Array[Dictionary] = []
	for l: Dictionary in _lines():
		if l["kind"] == "death_first_input":
			firsts.append(l)
	assert_eq(firsts.size(), 1, "одно событие — первое нажатие")
	assert_gte(float(firsts[0]["after_s"]), 0.0)
	assert_eq(firsts[0]["screen"], "death", "ещё идёт показ — ввод не принят")
	assert_eq(int(SessionLog.summary()["death_first_inputs"]), 1)
	TestKit.die("debug")
	SessionLog.screen = "world"
	SessionLog._input(key)
	assert_eq(_kinds().count("death_first_input"), 2, "у следующей смерти — своё")


func test_quiet_in_passive_runs_and_does_not_touch_the_world() -> void:
	var fp: String = WorldState.fingerprint()
	var n: int = _lines().size()
	RunState.building = true
	Actions._finish("ring_alarm")
	SessionLog.event("x")
	SessionLog.sneak(true)
	RunState.building = false
	assert_eq(_lines().size(), n, "в прогонах лог молчит")
	assert_false(SessionLog.summary().has("event_counts"))
	WorldState.restore(Snapshots.for_point(Head.current_point))
	fp = WorldState.fingerprint()
	SessionLog.event("something", {"a": 1})
	SessionLog.reward("fact")
	assert_eq(WorldState.fingerprint(), fp)


func test_sneak_changes_and_move_interrupts_action_at_its_actual_progress() -> void:
	var barrel: Vector2i = Actions.object_cells["wine_barrel"]
	_place_noah(barrel + Vector2i(0, 1))
	_command("sneak:on")
	_command("sneak:on")
	var started: int = WorldState.step
	_command("action:take_wine")
	assert_eq(WorldState.busy_action, "take_wine")
	var duration: int = WorldState.busy_until - started
	assert_gt(duration, 0)
	WorldState.step += duration / 2
	_command("sneak:off")
	_command("move:%d,%d" % [barrel.x, barrel.y + 1])
	assert_eq(WorldState.busy_action, "")
	assert_false(WorldState.has_item("wine_jug"))
	var changes: Array[Dictionary] = _events("sneak")
	assert_eq(changes.map(func(e: Dictionary) -> bool: return bool(e["on"])), [true, false])
	var interrupted: Array[Dictionary] = _events("interrupt")
	assert_eq(interrupted.size(), 1)
	assert_eq(str(interrupted[0]["action"]), "take_wine")
	assert_almost_eq(float(interrupted[0]["progress"]), 0.5, 0.001)
	var counts: Dictionary = SessionLog.summary()["event_counts"]
	assert_eq(int(counts["sneak"]), 2)
	assert_eq(int(counts["interrupt"]), 1)


func test_border_logs_entry_once_and_notice_logs_glance_reset_and_catch() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.errand = {}
	var guard: Dictionary = WorldState.npcs["patrol_1"]
	guard["out"] = ""
	guard["x"] = 26
	guard["y"] = 6
	guard["path"] = []
	guard["dir"] = Rules.dir_towards(Vector2i(26, 6), Vector2i(26, 9))
	(guard["states"] as Dictionary)["awake"] = 1
	_place_noah(Vector2i(26, 8))
	WorldState.path.assign([Vector2i(26, 9), Vector2i(27, 9)])
	World.move_noah_step(WorldState.next_cell_step)
	World.move_noah_step(WorldState.next_cell_step)
	var entered: Array[Dictionary] = _events("border")
	assert_eq(entered.size(), 1)
	assert_eq(str(entered[0]["zone"]), "captain_tent")
	assert_eq(str(entered[0]["access"]), "forbidden")
	for i: int in range(40):
		Perception._watch_noah("patrol_1", WorldState.step)
		if int(guard["notice"]) >= Senses.notice_glance():
			break
	_place_noah(Vector2i(20, 15))
	for i: int in range(40):
		Perception._watch_noah("patrol_1", WorldState.step)
	_place_noah(Vector2i(26, 9))
	for i: int in range(40):
		Perception._watch_noah("patrol_1", WorldState.step)
	var noticed: Array[Dictionary] = _events("notice")
	assert_eq(noticed.map(func(e: Dictionary) -> String: return str(e["phase"])),
			["glance", "reset", "glance", "caught"])
	for e: Dictionary in noticed:
		assert_eq(str(e["who"]), "patrol_1")
		assert_gte(float(e["t"]), float(entered[0]["t"]))


func test_notice_log_has_place_light_gait_and_time_from_glance_to_catch() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.errand = {}
	var guard: Dictionary = WorldState.npcs["patrol_1"]
	guard["out"] = ""
	guard["x"] = 26
	guard["y"] = 6
	guard["path"] = []
	guard["dir"] = Rules.dir_towards(Vector2i(26, 6), Vector2i(26, 9))
	(guard["states"] as Dictionary)["awake"] = 1
	_place_noah(Vector2i(26, 9))
	for i: int in range(60):
		Perception._watch_noah("patrol_1", WorldState.step)
		WorldState.step += 1
	var noticed: Array[Dictionary] = _events("notice")
	assert_eq(noticed.map(func(e: Dictionary) -> String: return str(e["phase"])), ["glance", "caught"])
	var caught: Dictionary = noticed[1]
	assert_eq([int(caught["cell"][0]), int(caught["cell"][1])], [26, 9])
	assert_eq(str(caught["gait"]), "still")
	assert_eq(str(caught["access"]), "forbidden")
	assert_eq(int(caught["dist"]), 3)
	assert_gte(int(caught["react_steps"]), int(Senses.notice["min_react_steps"]), "от «?» до поимки")
	assert_true(caught.has("react_s"))
	assert_eq(int(SessionLog.summary()["stealth_glances"]), 1)
	assert_eq(int(SessionLog.summary()["stealth_caught"]), 1)


func test_blocked_run_combat_move_and_throw_keep_their_existing_effects() -> void:
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	var target: Vector2i = TestKit.free_run_right(3)
	_command("move:%d,%d,run" % [target.x, target.y])
	assert_eq(WorldState.gait, "walk")
	assert_false(WorldState.path.is_empty())
	WorldState.step = Clock.time_to_step(2, 12, 0)
	_place_noah(Vector2i(9, 18))
	WorldState.noah_heading = 0
	WorldState.noah_dir = 0
	WorldState.items["knives"] = 2
	var enemy: Dictionary = {"id": "armored", "name": "Латник", "kind": "goblin",
			"cell": [12, 18], "dir": 4, "armor": "plate", "wounds_max": 3, "ai": "melee"}
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [enemy],
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	WorldState.combat["moves"] = 0
	_command("cmove:20,36")
	assert_eq(WorldState.noah_cell(), Vector2i(9, 18))
	assert_true(Combat.can_target_throw("armored"))
	assert_false(Combat.can_throw("armored"), "нож не возьмёт — броска нет (U14а)")
	assert_eq(Combat.throw_zone("armored"), 0.0)
	_command("cthrow:armored,body,miss")
	assert_eq(int(WorldState.items["knives"]), 2, "бросок с нулевой зоной не тратит нож")
	assert_eq(int(WorldState.combat["units"]["armored"]["wounds"]), 0)
	var blocked: Array[Dictionary] = _events("blocked")
	assert_eq(blocked.map(func(e: Dictionary) -> String: return str(e["action"])), ["move", "cmove", "cthrow"])
	assert_eq(blocked.map(func(e: Dictionary) -> String: return str(e["reason"])), ["hungry", "too_far", "no_zone"])


func test_minigames_log_the_shown_width_and_submitted_result() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var commands: Array[String] = []
	hud.command.connect(func(cmd: String) -> void: commands.append(cmd))
	hud.minigame.target = "test_target"
	hud.minigame.show_band(0.2)
	hud.minigame.opened_ms -= 700
	hud.minigame.t = PI * 1.5 / hud.minigame.speed
	hud.stop_minigame()
	hud.minigame.grab = true
	hud.minigame.show_band(0.35)
	hud.minigame.t = PI * 0.5 / hud.minigame.speed
	hud.stop_minigame()
	Head.skills["herbs_wounds"] = 2
	hud.press_button_id("spike_drink_sleep@yon")
	hud.minigame.t = MinigameBand.POUR_SPAN * 0.3 / hud.minigame.speed
	hud.stop_minigame()
	assert_eq(commands, ["cthrow:test_target,body,hit", "cgrab:center", "action:spike_drink_sleep@yon#30"])
	var games: Array[Dictionary] = _events("minigame")
	assert_eq(games.size(), 3)
	assert_eq(games.map(func(e: Dictionary) -> String: return str(e["game"])), ["throw", "grab", "dose"])
	assert_eq(int(games[0]["pass"]), 2)
	assert_gte(int(games[0]["elapsed_ms"]), 700)
	assert_eq(str(games[0]["result"]), "hit")
	assert_almost_eq(float(games[0]["zone_width"]), 0.2, 0.001)
	assert_eq(str(games[1]["result"]), "center")
	assert_almost_eq(float(games[1]["zone_width"]), 0.35, 0.001)
	assert_eq(int(games[2]["pass"]), 1)
	assert_eq(int(games[2]["result"]), 30)
	assert_almost_eq(float(games[2]["zone_width"]), 0.25, 0.001)


func test_r_denied_and_buttons_over_five_logged_once() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var camp: Node3D = (load("res://scenes/main.gd") as GDScript).new()
	autofree(camp)
	camp._hud = hud
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	camp._service = MessageLine.new()
	camp.add_child(camp._service)
	camp._unhandled_input(key)
	assert_string_contains(camp._service.text, "нет записи")
	hud.journal.visible = true
	camp._unhandled_input(key)
	hud.journal.visible = false
	var denied: Array[Dictionary] = _events("replay_denied")
	assert_eq(denied.map(func(e: Dictionary) -> String: return str(e["reason"])), ["no_recording", "modal"])
	assert_false(Replay.active)
	# До пяти кнопок без листания (13.12.2026): больше — ошибка наполнения, пишется buttons_over.
	hud._refresh_buttons()
	assert_true(_events("buttons_over").is_empty(), "кнопок мало — писать нечего")
	var cell: Vector2i = WorldState.noah_cell()
	for item: String in ["knife", "stone", "wine_jug", "sleep_herbs", "coins", "note"]:
		WorldState.ground.append([cell.x, cell.y, item])
	hud._refresh_buttons()
	hud._refresh_buttons()
	var over: Array[Dictionary] = _events("buttons_over")
	assert_eq(over.size(), 1, "одно и то же число — одна запись")
	assert_gt(int(over[0]["count"]), Actions.MAX_BUTTONS)
	assert_eq(hud._buttons.size(), Actions.MAX_BUTTONS, "на экране — пять")


func test_screen_time_belongs_to_the_ended_life_and_counters_are_saved() -> void:
	var life: int = Head.total_lives
	SessionLog.screen = "world"
	SessionLog._screen_since_ms -= 1500
	SessionLog.screen = "journal"
	SessionLog._screen_since_ms -= 750
	LoopManager.restart_life("replay")
	assert_true(_events("screen_time").is_empty(), "повтор не завершает жизнь")
	TestKit.die("debug")
	var screens: Array[Dictionary] = _events("screen_time")
	assert_eq(screens.size(), 1)
	assert_eq(int(screens[0]["life"]), life)
	assert_eq(str(screens[0]["reason"]), "death")
	var seconds: Dictionary = screens[0]["seconds"]
	assert_gte(float(seconds["world"]), 1.5)
	assert_gte(float(seconds["journal"]), 0.75)
	SessionLog.screen = "cards"
	SessionLog._screen_since_ms -= 500
	SessionLog.exit()
	screens = _events("screen_time")
	assert_eq(screens.size(), 2)
	assert_eq(int(screens[1]["life"]), life + 1)
	assert_eq(str(screens[1]["reason"]), "exit")
	seconds = screens[1]["seconds"]
	assert_false(seconds.has("world"))
	assert_gte(float(seconds["cards"]), 0.5)
	var saved: Dictionary = SaveFile.read(DIR + "playthrough_%s.json" % str(Head.playthrough_seed))
	assert_eq(int(saved["event_counts"]["screen_time"]), 2)
