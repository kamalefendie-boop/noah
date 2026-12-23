extends GutTest
## Кадр пролога, не зависящий от частоты обновления, и связь с интерфейсом лагеря.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	Thoughts.clear()


func test_visit_holds_then_returns_to_moving_noah() -> void:
	var shot: PrologueView = PrologueView.new()
	var home: Vector3 = Vector3(10.5, 0, 4.5)
	var cell: Vector2i = Vector2i(18, 4)
	var target: Vector3 = WorldView.cell_center(cell)
	shot.lesson = {"seconds": 2.0}
	shot.point = {"kind": "cell", "cell": cell}
	assert_eq(shot.frame(home, 5.0), home, "сама камера никуда не едет")
	shot.go()
	assert_true(shot.showing())
	assert_eq(shot.frame(home, 0.0), home)
	assert_almost_eq(shot.frame(home, PrologueView.TRAVEL * 0.5).x, (home.x + target.x) / 2, 0.001)
	assert_eq(shot.frame(home, PrologueView.TRAVEL * 0.5), target)
	home.x += 1.0
	assert_eq(shot.frame(home, 1.9), target)
	assert_eq(shot.frame(home, PrologueView.TRAVEL + 0.2), home)
	assert_false(shot.showing())
	shot.go()
	shot.frame(home, PrologueView.TRAVEL + 0.1)
	shot.release()
	assert_ne(shot.frame(home, PrologueView.TRAVEL * 0.5), target, "пошёл — кадр не держим")
	shot.frame(home, PrologueView.TRAVEL)
	assert_false(shot.showing())


## Дошёл — точка переходит с места на кнопку, ушёл — снова на место.
func test_point_moves_from_place_to_button_and_back() -> void:
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = "d1 05:00"
	ArcData.overlay["start.json"] = start
	LoopManager.new_game(12345)
	var shot: PrologueView = PrologueView.new()
	var here: Vector2i = WorldState.noah_cell()
	var cell: Vector2i = here + Vector2i(2, 0)
	var id: String = "b:pick:" + Actions.STONE_ITEM
	ArcData.overlay["prologue.json"] = {"focus": [{"id": "stone", "cell": [cell.x, cell.y], "button": id,
			"light": Actions.STONE_ITEM, "done": ["item:" + Actions.STONE_ITEM]}]}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	WorldState.ground = [[cell.x, cell.y, Actions.STONE_ITEM]]
	shot.refresh()
	assert_eq(shot.point.get("kind"), "cell")
	assert_eq(shot.button, "")
	assert_eq(shot.light, Actions.STONE_ITEM)
	WorldState.noah_x += 2
	shot.refresh()
	assert_eq(shot.button, id)
	shot.pressed("b:hide")
	assert_eq(shot.button, id)
	shot.pressed(id)
	assert_eq(shot.button, "", "нажал — кнопка гаснет сразу")
	WorldState.noah_x -= 2
	shot.refresh()
	assert_eq(shot.point.get("kind"), "cell", "ушёл, не сделав, — ведём обратно")


func test_one_item_lit_across_refresh_and_alt_keeps_its_own_material() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	WorldState.ground = [[12, 8, Actions.STONE_ITEM], [13, 8, Actions.STONE_ITEM]]
	view.focus_light(Actions.STONE_ITEM, Vector2i(12, 8))
	view.refresh()
	var target: MeshInstance3D = view._loose.get_child(-2)
	var neighbour: MeshInstance3D = view._loose.get_child(-1)
	assert_not_null(target.material_overlay)
	assert_null(neighbour.material_overlay)
	view.inspect_all = true
	view._update_highlights()
	view.focus_light("", Vector2i.ZERO)
	assert_null(target.material_overlay)
	assert_true(view._item_material.emission_enabled)


func test_focus_converges_on_the_real_button_and_does_not_touch_the_world() -> void:
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = "d1 05:00"
	ArcData.overlay["start.json"] = start
	ArcData.overlay["prologue.json"] = {"focus": [{"id": "test", "if": [], "text": "Возьми камень",
			"cell": start["noah"], "button": "b:stone", "light": "guard_spear", "done": ["wounded"]}]}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	await wait_process_frames(2)
	Clock.running = false
	assert_true(Prologue.active())
	assert_string_contains(camp._hud_text(), "пролог")
	assert_eq(camp._return_words(), "")
	WorldState.give_item(Actions.STONE_ITEM)
	var hud: Hud = camp._hud
	hud._refresh_buttons()
	var count: int = hud.buttons_box.get_child_count()
	var focus: TutorialFocus = null
	for child: Node in camp.get_children():
		if child is TutorialFocus:
			focus = child
	assert_not_null(focus)
	var home: Vector3 = camp._camera.position
	var before: String = WorldState.fingerprint()
	camp._prologue.refresh()
	camp._process(0.2)
	focus._process(0.1)
	assert_eq(WorldState.fingerprint(), before)
	assert_eq(camp._camera.position, home, "сама камера к задаче не уезжает (#503)")
	assert_true(focus.plate.visible)
	assert_eq(focus.plate.text, "Возьми камень")
	assert_eq(hud.buttons_box.get_child_count(), count)
	assert_eq(hud._focus_button, "b:stone")
	var row: int = hud._buttons.find_custom(func(e: Dictionary) -> bool: return e["id"] == "b:stone")
	assert_eq(focus._rect, (hud.buttons_box.get_child(row) as Control).get_global_rect(), "рамка — на самой кнопке")
	assert_gt(focus._frame().size.x, focus._rect.size.x + 100.0, "сходится издалека")
	focus._process(TutorialFocus.CONVERGE + 0.1)
	assert_lt(focus._frame().size.x, focus._rect.size.x + 20.0)
	var target: MeshInstance3D = camp._view._object_bodies["guard_spear"]
	assert_not_null(target.material_overlay, "вещь подсвечена")
	hud.press_button_id("b:stone")
	assert_eq(hud._focus_button, "")
	WorldState.noah_wounds = 1
	Prologue.collect()
	camp._prologue.refresh()
	focus._process(0.01)
	assert_string_contains(focus.plate.text, "✓", "сделал — отметка сразу")
	Head.life = 2
	camp._process(0.01)
	focus._process(0.01)
	assert_false(focus.plate.visible)
	assert_false(focus._shade.visible)
	assert_null(target.material_overlay)
