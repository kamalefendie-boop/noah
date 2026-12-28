extends GutTest
## Замок обучения (#700): нажать можно только туда, куда показывает точка внимания, и щелчок там делает её дело.
## Подсказать нечего — ввод свободен.

var camp: Node3D
var focus: TutorialFocus


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	Thoughts.clear()
	WorldState.combat = {}


func _open(lesson: Dictionary) -> void:
	TestKit.reset()
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = "d1 05:00"
	ArcData.overlay["start.json"] = start
	lesson.merge({"id": "test", "cell": _near(), "text": "Дело", "done": ["wounded"]})
	ArcData.overlay["prologue.json"] = {"focus": [lesson]}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	await wait_process_frames(2)
	Clock.running = false
	focus = camp.tutorial
	_look()


func _look(seconds: float = 0.1) -> void:
	camp._prologue.refresh()
	camp._process(0.05)
	focus._process(seconds)


func _press(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e, true)


## Свободная клетка в трёх шагах от Ноя.
func _near() -> Array:
	var from: Array = ArcData.start()["noah"]
	var here: Vector2i = Vector2i(int(from[0]), int(from[1]))
	for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		if Grid.astar.region.has_point(here + d) and Grid.is_walkable(here + d):
			return [here.x + d.x, here.y + d.y]
	return from


func test_only_the_lit_place_takes_a_click() -> void:
	await _open({"button": "b:stone"})
	assert_eq(focus._point["kind"], "cell")
	assert_true(focus.locked())
	var box: Rect2 = focus.window()
	World.clear_queue()
	for at: Vector2 in [box.position - Vector2(60, 60), box.end + Vector2(60, 60), Vector2(5, 5)]:
		_press(at)
		_press(at, MOUSE_BUTTON_RIGHT)
	for code: Key in [KEY_J, KEY_Z, KEY_CTRL, KEY_1, KEY_R, KEY_ENTER, KEY_SPACE]:
		_key(code)
	assert_eq(World.queue.size(), 0, "мимо — ничего")
	assert_false((camp._hud as Hud).journal.visible)
	_press(box.position + box.size * Vector2(0.95, 0.5))
	var goal: Vector2i = focus._point["cell"]
	assert_eq(World.queue, ["move:%d,%d" % [goal.x, goal.y]] as Array[String], "и с края окна — ровно туда")


func test_dark_while_a_press_is_wanted_and_light_while_noah_walks() -> void:
	await _open({"button": "b:stone"})
	_look(3.0)
	assert_almost_eq(focus._dark, TutorialFocus.DARK, 0.001)
	_look(5.0)
	assert_almost_eq(focus._dark, TutorialFocus.DARK, 0.001, "темнота не уходит сама")
	WorldState.path = [WorldState.noah_cell() + Vector2i(1, 0)] as Array[Vector2i]
	_look(1.0)
	assert_eq(focus._dark, 0.0, "пошёл — светло")
	assert_true(focus.locked(), "но нажимать по-прежнему некуда, кроме места")


func test_the_key_of_the_lit_button_works_and_escape_always() -> void:
	await _open({"button": "b:stone", "sneak": true})
	assert_eq(focus._point["id"], "sneak")
	World.clear_queue()
	_key(KEY_Z)
	assert_eq(World.queue.size(), 0)
	_key(KEY_CTRL)
	assert_eq(World.queue, ["sneak:on"] as Array[String])
	_key(KEY_ESCAPE)
	assert_true(camp._pause.visible, "пауза — всегда")
	assert_false(focus.locked(), "в паузе всё нажимается")


func test_nothing_to_show_frees_the_player() -> void:
	await _open({"button": "b:stone"})
	camp._prologue.point = {"kind": "button", "id": "b:hide", "npc": "", "cell": WorldState.noah_cell(), "words": "Нажми"}
	focus._process(TutorialFocus.LOST * 0.5)
	assert_true(focus.locked(), "миг — ещё не потеря")
	focus._process(TutorialFocus.LOST)
	assert_false(focus.locked(), "кнопки нет — ввод свободен")


func test_noahs_thought_stays_lit() -> void:
	await _open({"button": "b:stone"})
	assert_eq(focus._reading(), Rect2())
	Thoughts.push("sleep_warning", "Сейчас упаду.")
	_look()
	await wait_process_frames(2)
	var line: Label = camp._thought
	assert_true(line.is_visible_in_tree())
	var lit: Rect2 = focus._reading()
	assert_true(lit.has_area())
	assert_lt(lit.size.x, line.get_global_rect().size.x, "светлы слова, а не вся полоса")
