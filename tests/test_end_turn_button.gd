extends GutTest
## Бой (#222): кнопка «Конец хода · Пробел» в ход Ноя шлёт cend, ярче, когда ход потрачен;
## бросаемая вещь — кнопкой, Q и щелчок переключают.

var _sent: Array[String] = []


func before_each() -> void:
	TestKit.reset()
	_sent.clear()


func after_each() -> void:
	TestKit.reset()


func _hud() -> Hud:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.command.connect(func(cmd: String) -> void: _sent.append(cmd))
	return hud


func test_button_visible_only_in_noahs_turn_and_sends_end() -> void:
	var hud: Hud = _hud()
	hud.refresh()
	assert_false(hud.end_turn_btn.visible, "вне боя кнопки нет")
	Combat.start("lesson")
	var guard: int = 0
	while not Combat.is_noah_turn() and Combat.is_active() and guard < 2000:
		World.step()
		guard += 1
	assert_true(Combat.is_noah_turn(), "ход Ноя")
	hud.refresh()
	assert_true(hud.end_turn_btn.visible, "в ход Ноя кнопка есть")
	assert_eq(hud.end_turn_btn.text, "Конец хода · Пробел")
	assert_eq(hud.end_turn_btn.modulate, Color.WHITE, "ход не потрачен — обычная")
	hud.end_turn_btn.pressed.emit()
	assert_eq(_sent, ["cend"] as Array[String])


func test_throw_words() -> void:
	assert_eq(Hud.throw_words("knife", false), "Нож")
	assert_eq(Hud.throw_words("knife", true), "Нож •")
	assert_eq(Hud.throw_words("knife", false, true), "Нож · предметы внизу")
