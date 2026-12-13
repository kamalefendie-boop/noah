extends GutTest
## Время и дела на экране (№8). Проверяем показ и команды, которые дойдут до мира.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	Thoughts.clear()


func test_marker_crosses_all_day_parts_and_wraps() -> void:
	var previous: Vector2 = DayTasks.DayArc.marker(0)
	for hour: int in Clock.DAY_PART_STARTS:
		var step: int = Clock.time_to_step(1, hour, 0)
		var p: Vector2 = DayTasks.DayArc.marker(step)
		assert_gt(p.x, previous.x)
		assert_almost_eq(p.distance_to(DayTasks.DayArc.CENTER), DayTasks.DayArc.RADIUS, 0.001)
		assert_eq(p, DayTasks.DayArc.marker(step + Clock.STEPS_PER_DAY))
		previous = p
	assert_eq(Clock.DAY_PART_STARTS.size(), 5)
	assert_lt(DayTasks.DayArc.marker(12 * Clock.STEPS_PER_HOUR).y, previous.y)


func test_errand_state_location_and_warning_once_at_three_quarters() -> void:
	World.step()
	var day: DayTasks = DayTasks.new()
	var label: Label = Label.new()
	add_child_autofree(label)
	var e: Dictionary = Errands.current()
	var zone: String = str(e["target"])
	var limit: int = Errands.abandon_steps * 3 / 4
	WorldState.errand["away"] = limit - 1
	day.update_errand(label)
	assert_string_contains(label.text, str(day.words["away"]))
	assert_eq(label.tooltip_text, ArcData.zones()[zone]["label"])
	Thoughts.tick(0)
	assert_eq(Thoughts.text(), "")
	WorldState.errand["away"] = limit
	var fp: String = WorldState.fingerprint()
	day.update_errand(label)
	assert_eq(WorldState.fingerprint(), fp)
	assert_string_contains(label.text, ArcData.npc_name(str(e["giver"])))
	Thoughts.tick(0)
	assert_eq(Thoughts.current["kind"], "errand_warning")
	assert_eq(Thoughts.rank_of("errand_warning"), Thoughts.rank_of("border"))
	Thoughts.clear()
	day.update_errand(label)
	Thoughts.tick(0)
	assert_eq(Thoughts.text(), "")
	var spot: Vector2i = Schedules.spots[zone][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	WorldState.errand["stay"] = 1
	day.update_errand(label)
	assert_string_contains(label.text, "на месте")
	for status: String in ["done", "abandoned"]:
		WorldState.errand["status"] = status
		day.update_errand(label)
		assert_string_contains(label.text, str(day.words[status]))
	WorldState.errand = {}
	day.update_errand(label)
	assert_eq(label.tooltip_text, "")
	assert_eq(label.text, "")


func test_auto_and_wait_explain_each_stop() -> void:
	var evening: int = Clock.time_to_step(2, 17, 0)
	assert_eq(DayTasks.stop_words("waited", evening), "Дождался: вечер")
	assert_eq(DayTasks.stop_words("noise", evening), "Шум.")
	assert_eq(DayTasks.stop_words("noticed", evening), "На меня смотрят.")
	assert_eq(DayTasks.stop_words("heard", evening), "Новое в разговоре.")
	for reason: String in ["alarm", "caught", "combat", "collapse", "shooed", "command", "done"]:
		assert_ne(DayTasks.stop_words(reason, evening), "")


func test_pulse_acknowledged_until_no_longer_on_edge() -> void:
	var day: DayTasks = DayTasks.new()
	var base: Color = Color("ebddbf")
	assert_eq(day.portrait_tint(base, false, false, 0.5), base)
	assert_ne(day.portrait_tint(base, true, false, 0.5), base)
	assert_eq(day.portrait_tint(base, true, true, 0.5), base)
	assert_eq(day.portrait_tint(base, true, false, 0.5), base)
	day.portrait_tint(base, false, false, 0.5)
	assert_ne(day.portrait_tint(base, true, false, 0.5), base)


func test_progress_keeps_duration_when_ctrl_changes() -> void:
	var day: DayTasks = DayTasks.new()
	WorldState.busy_action = "take_wine"
	var duration: int = int(Actions.actions["take_wine"]["duration"]) * 2
	WorldState.busy_until = WorldState.step + duration
	WorldState.sneak = true
	assert_eq(day.progress(), 0.0)
	WorldState.sneak = false
	WorldState.step += duration / 2
	assert_eq(day.progress(), 0.5)
	Actions.interrupt()
	assert_eq(day.progress(), 0.0)


func test_irreversible_includes_builtins_effects_and_deeds() -> void:
	assert_true(ActionKeys.irreversible("b:attack:target"))
	assert_true(ActionKeys.irreversible("b:stab:target"))
	assert_true(ActionKeys.irreversible("spike_drink_sleep@yon"))
	assert_false(ActionKeys.irreversible("take_wine"))
	Actions.actions["take_wine"]["effects"] = [{"k": "kill", "who": "yon"}]
	assert_true(ActionKeys.irreversible("take_wine"))
	var list: Array[Dictionary] = []
	for i: int in range(Actions.MAX_BUTTONS):
		list.append({"id": "b:attack:%d" % i})
	ActionKeys.assign(list)
	for entry: Dictionary in list:
		assert_ne(int(entry["key"]), 1)
		assert_true(entry["hold"])
	assert_eq(int(list[-1]["key"]), 0)


func test_fixed_keys_for_common_moves_and_their_opposites() -> void:
	var list: Array[Dictionary] = [{"id": "b:stone"}, {"id": "b:hide"}, {"id": "b:follow:yon"}]
	ActionKeys.assign(list)
	assert_eq(list.map(func(e: Dictionary) -> int: return int(e["key"])), [3, 4, 5])
	assert_eq(list[0]["id"], "b:hide")
	assert_eq(list[2]["id"], "b:stone")
	list = [{"id": "b:stone"}, {"id": "b:unfollow"}, {"id": "b:unhide"}, {"id": "take_wine"}]
	ActionKeys.assign(list)
	assert_eq(list.map(func(e: Dictionary) -> int: return int(e["key"])), [1, 3, 4, 5])


func test_available_irreversible_needs_full_hold_on_key_and_mouse() -> void:
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	var n: Dictionary = WorldState.npcs["sivy"]
	n["out"] = ""
	n["x"] = WorldState.noah_x
	n["y"] = WorldState.noah_y
	n["states"]["awake"] = 0
	WorldState.items["knives"] = 1
	var list: Array[Dictionary] = Actions.available_all()
	ActionKeys.assign(list)
	var index: int = list.find_custom(func(e: Dictionary) -> bool: return e["id"] == "b:stab:sivy")
	assert_gte(index, 0)
	if index < 0:
		return
	var key: int = int(list[index]["key"])
	assert_gt(key, 1)
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var sent: Array[String] = []
	hud.command.connect(func(cmd: String) -> void: sent.append(cmd))
	hud._refresh_buttons()
	var b: Button = (hud._buttons[index]["bar"] as ColorRect).get_parent() as Button
	var release: InputEventKey = InputEventKey.new()
	release.keycode = (KEY_1 + key - 1) as Key
	hud.press_button(key - 1)
	hud._update_hold(hud._hold._start + 599)
	assert_eq(sent.size(), 0)
	hud._input(release)
	hud._update_hold(hud._hold._start + 700)
	assert_eq(sent.size(), 0)
	hud.press_button(key - 1)
	hud._update_hold(hud._hold._start + 600)
	hud._update_hold(hud._hold._start + 900)
	assert_eq(sent, ["action:b:stab:sivy"])
	b.button_down.emit()
	b.button_up.emit()
	b.pressed.emit()
	hud._update_hold(hud._hold._start + 700)
	assert_eq(sent.size(), 1)
	b.button_down.emit()
	hud._update_hold(hud._hold._start + 600)
	b.button_up.emit()
	b.pressed.emit()
	assert_eq(sent.size(), 2)
	hud.press_button(key - 1)
	hud.toggle_journal()
	hud._update_hold(hud._hold._start + 700)
	assert_eq(sent.size(), 2, "окно прерывает удержание")
