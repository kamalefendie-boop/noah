extends GutTest
## Настройки из паузы (#339): одно имя «Настройки», Esc возвращает в меню паузы, а не в игру.

const SETTINGS_PATH: String = "user://test_pause_back_settings.json"
var _scene: Node
var _hud: Hud


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_hud = _scene.get("_hud")


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _esc() -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	_scene._unhandled_input(ev)


func test_settings_from_pause_go_back_to_pause() -> void:
	var pause: PauseMenu = _scene.get("_pause")
	_esc()
	assert_true(pause.visible)
	pause.settings_button.pressed.emit()
	assert_false(pause.visible)
	assert_true(_hud.pause_page.is_visible_in_tree())
	var title: Label = (_hud.pause_page.get_child(0) as VBoxContainer).get_child(0) as Label
	assert_eq(title.text, "Настройки", "в игре страница тоже «Настройки»")
	_esc()
	assert_false(_hud.journal.visible)
	assert_true(pause.visible, "Esc из настроек — назад в паузу")
	_esc()
	assert_false(pause.visible)
	assert_false(Clock.paused)


func test_journal_opened_by_hand_closes_to_the_game() -> void:
	var pause: PauseMenu = _scene.get("_pause")
	_hud.show_journal_page(Hud.SETTINGS_TAB)
	_esc()
	assert_false(_hud.journal.visible)
	assert_false(pause.visible, "открыли не из паузы — Esc в игру")
