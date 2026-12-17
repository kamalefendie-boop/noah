extends GutTest
## Отладочные клавиши F3 и F9–F12 работают только в отладочной сборке (#73).
## Релиз проверяем подменой поля сцены `debug_keys`: тесты сами идут в отладочной сборке.

const SETTINGS_PATH: String = "user://test_debug_keys_settings.json"
var _scene: Node3D


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func test_default_follows_build_type() -> void:
	assert_eq(_scene.get("debug_keys"), OS.is_debug_build())


func test_debug_build_keeps_debug_keys() -> void:
	_scene.set("debug_keys", true)
	_key(KEY_F3)
	assert_true(Hud.debug, "F3 включает режим отладки")
	var start: int = WorldState.step
	_key(KEY_F11)
	assert_gte(WorldState.step, start + Clock.STEPS_PER_HOUR, "F11 — +1 час")
	_key(KEY_F9)
	World.advance(1)
	assert_eq(Head.life, 2, "F9 — смерть")


func test_release_build_ignores_debug_keys() -> void:
	_scene.set("debug_keys", false)
	_key(KEY_F3)
	assert_false(Hud.debug, "F3 не включает режим отладки")
	# Даже если режим отладки как-то включён, команды F9–F12 не проходят.
	Hud.debug = true
	var start: int = WorldState.step
	var point_before: String = Head.current_point
	for code: Key in [KEY_F9, KEY_F10, KEY_F11, KEY_F12]:
		_key(code)
	assert_eq(WorldState.step, start, "F11 не сдвигает время")
	World.advance(1)
	assert_eq(Head.life, 1, "F9 и F10 не убивают")
	assert_eq(Head.deaths.size(), 0)
	assert_eq(Head.current_point, point_before, "F12 не начинает новую игру")
	assert_eq(WorldState.step, start + 1, "мир тот же, прошёл один шаг")


func test_release_build_keeps_player_keys() -> void:
	_scene.set("debug_keys", false)
	_key(KEY_CTRL)
	World.advance(1)
	assert_true(WorldState.sneak, "Ctrl — красться")
	var calm: bool = Settings.calm_flashback
	_key(KEY_F5)
	assert_ne(Settings.calm_flashback, calm, "F5 — спокойный флешбек")


func test_release_debug_keys_are_swallowed() -> void:
	_scene.set("debug_keys", false)
	for code: Key in [KEY_F3, KEY_F9, KEY_F10, KEY_F11, KEY_F12]:
		var ev: InputEventKey = InputEventKey.new()
		ev.keycode = code
		ev.pressed = true
		assert_true(_scene.call("_blocked_debug_key", ev), "клавиша %s молчит" % OS.get_keycode_string(code))
	var other: InputEventKey = InputEventKey.new()
	other.keycode = KEY_F5
	assert_false(_scene.call("_blocked_debug_key", other), "F5 — не отладка")
	_scene.set("debug_keys", true)
	var f9: InputEventKey = InputEventKey.new()
	f9.keycode = KEY_F9
	assert_false(_scene.call("_blocked_debug_key", f9), "в отладке F9 работает")
