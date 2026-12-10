extends GutTest
## Дымовой тест серого лагеря: сцена грузится, время идёт, клик ведёт Ноя,
## F9 откатывает мир и пересобирает вид. Пишет только в тестовое сохранение.

var _scene: Node3D


func before_each() -> void:
	TestKit.reset()
	_scene = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func test_scene_boots_and_time_runs() -> void:
	assert_true(Clock.running)
	assert_eq(LoopManager.save_path, TestKit.SAVE_PATH)
	var start: int = WorldState.step
	await wait_seconds(0.5)
	assert_gt(WorldState.step, start, "время идёт само")


func test_f9_rolls_world_back_and_rebuilds_view() -> void:
	var view_before: Node = _scene.get("_view")
	Hud.debug = true  # отладочные клавиши — только в режиме отладки (аудит, К21)
	World.submit("move:30,30,run")
	await wait_seconds(0.4)
	_key(KEY_F9)
	await wait_seconds(0.3)  # команда применяется в следующем шаге мира (~0,1 с на x1)
	assert_eq(Head.life, 2)
	assert_eq(Head.deaths.size(), 1)
	assert_ne(_scene.get("_view"), view_before, "вид мира пересоздан")
	assert_false(SaveFile.read(TestKit.SAVE_PATH).is_empty(), "смерть записана в файл")


func test_f11_skips_an_hour() -> void:
	var start: int = WorldState.step
	Hud.debug = true
	_key(KEY_F11)
	assert_gte(WorldState.step, start + Clock.STEPS_PER_HOUR)


func test_ctrl_toggles_sneak() -> void:
	_key(KEY_CTRL)
	await wait_seconds(0.3)
	assert_true(WorldState.sneak)
	_key(KEY_CTRL)
	await wait_seconds(0.3)
	assert_false(WorldState.sneak)
