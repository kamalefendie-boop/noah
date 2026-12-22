extends GutTest
## «Сорваться» — удержанием и с отменой; «пьян» — словами (#481).


func before_each() -> void:
	TestKit.reset()
	Development.auto_depth = ""  # глубину выбирает «игрок», а не помощник тестов


func after_each() -> void:
	TestKit.reset()


func _ready_to_break() -> void:
	for i: int in ArcData.return_setting("voluntary_breakdown_after"):
		TestKit.die("debug")
		TestKit.wait_unfrozen()
	Head.skill_deal.clear()
	assert_true(Development.can_break_voluntarily())


func _hud() -> Hud:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.refresh()
	return hud


func test_one_click_does_nothing_and_holding_opens_the_choice() -> void:
	_ready_to_break()
	var hud: Hud = _hud()
	assert_true(hud.break_button.visible)
	hud.break_button.button_down.emit()
	hud.break_button.button_up.emit()
	hud.break_button.pressed.emit()
	hud._update_hold(Time.get_ticks_msec() + ActionKeys.HOLD_MS * 2)
	assert_true(Head.breakdown_choice.is_empty(), "щелчок срыв не открывает")
	hud.break_button.button_down.emit()
	hud._update_hold(Time.get_ticks_msec() + ActionKeys.HOLD_MS + 50)
	assert_true(bool(Head.breakdown_choice.get("voluntary", false)), "удержал — выбор глубины")
	assert_true(hud.breakdown_panel.visible)


func test_voluntary_breakdown_can_be_cancelled_and_costs_nothing() -> void:
	_ready_to_break()
	var world: String = WorldState.fingerprint()
	var stress: int = Head.stress
	var lives: int = Head.total_lives
	Development.break_voluntarily()
	Development.cancel_breakdown()
	assert_true(Head.breakdown_choice.is_empty())
	assert_eq(Head.stress, stress)
	assert_eq(Head.total_lives, lives)
	assert_eq(WorldState.fingerprint(), world)
	assert_true(Development.can_break_voluntarily(), "передумал — потом снова можно")


func test_breakdown_from_stress_limit_has_no_way_back() -> void:
	Head.breakdown_choice = {"near": Head.current_point, "far": Head.current_point, "voluntary": false}
	Development.cancel_breakdown()
	assert_false(Head.breakdown_choice.is_empty())
	var hud: Hud = _hud()
	assert_eq(_buttons(hud), 1, "только «Проснуться»")
	Head.breakdown_choice["voluntary"] = true
	hud.refresh()
	assert_eq(_buttons(hud), 2, "и «Нет»")


func _buttons(hud: Hud) -> int:
	var n: int = 0
	for ch: Node in hud.breakdown_panel._box.get_children():
		if ch is Button and not ch.is_queued_for_deletion():
			n += 1
	return n
