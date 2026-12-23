extends GutTest
## Кадр пролога, не зависящий от частоты обновления, и связь с интерфейсом лагеря.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	Thoughts.clear()


func test_visit_holds_for_requested_seconds_then_returns_to_moving_noah() -> void:
	var shot: PrologueView = PrologueView.new()
	var home: Vector3 = Vector3(10.5, 0, 4.5)
	var cell: Vector2i = Vector2i(18, 4)
	var target: Vector3 = WorldView.cell_center(cell)
	shot.begin({"cell": cell, "seconds": 2.0, "light": "guard_spear", "button": "b:stone"}, Vector2i(10, 4))
	assert_eq(shot.frame(home, 0.0), home)
	assert_almost_eq(shot.frame(home, PrologueView.TRAVEL * 0.5).x, (home.x + target.x) / 2, 0.001)
	assert_eq(shot.frame(home, PrologueView.TRAVEL * 0.5), target)
	home.x += 1.0
	assert_eq(shot.frame(home, 2.0), target)
	assert_eq(shot.light, "guard_spear")
	assert_eq(shot.frame(home, PrologueView.TRAVEL + 0.01), home)
	assert_false(shot.showing())
	assert_eq(shot.light, "")
	assert_eq(shot.button, "b:stone")
	shot.pressed("b:hide")
	assert_eq(shot.button, "b:stone")
	shot.pressed("b:stone")
	assert_eq(shot.button, "")


func test_button_waits_until_noah_reaches_the_item() -> void:
	LoopManager.new_game(12345)
	var shot: PrologueView = PrologueView.new()
	var here: Vector2i = WorldState.noah_cell()
	var cell: Vector2i = here + Vector2i(2, 0)
	WorldState.ground = [[cell.x, cell.y, Actions.STONE_ITEM]]
	var id: String = "b:pick:" + Actions.STONE_ITEM
	shot.begin({"cell": cell, "seconds": 2.0, "light": Actions.STONE_ITEM, "button": id}, here)
	WorldState.noah_x += 1
	shot.camera_center(Vector3.ZERO, 3.5, true)
	assert_false(Actions.can_start(id))
	assert_eq(shot.button, id, "по дороге к предмету не теряем подсказку")
	WorldState.noah_x += 1
	shot.camera_center(Vector3.ZERO, 0.1, true)
	assert_true(Actions.can_start(id))
	assert_eq(shot.button, id)
	WorldState.noah_x -= 1
	shot.camera_center(Vector3.ZERO, 0.1, true)
	assert_eq(shot.button, "", "ушли с места подбора")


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


func test_click_during_and_after_pan_uses_actual_camera_and_single_button() -> void:
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = "d1 05:00"
	ArcData.overlay["start.json"] = start
	ArcData.overlay["prologue.json"] = {"focus": [{"id": "test", "if": [],
			"object": "guard_spear", "button": "b:stone", "light": "guard_spear"}]}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	assert_eq(errors, [])
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	Clock.running = false
	assert_true(Prologue.active())
	assert_string_contains(camp._hud_text(), "пролог")
	assert_eq(camp._return_words(), "")
	WorldState.give_item(Actions.STONE_ITEM)
	var hud: Hud = camp._hud
	hud._refresh_buttons()
	var count: int = hud.buttons_box.get_child_count()
	var camera: Camera3D = camp._camera
	var view: WorldView = camp._view
	var shot: PrologueView = camp._prologue
	var target: MeshInstance3D = view._object_bodies["guard_spear"]
	camp._process(PrologueView.ESTABLISH)
	assert_false(shot.showing())
	var home: Vector3 = camera.position
	var before: String = WorldState.fingerprint()
	Thoughts.push("guess", "Может быть.")
	camp._process(PrologueView.TRAVEL * 0.5)
	assert_eq(WorldState.fingerprint(), before)
	assert_false(shot.showing(), "сама камера к задаче не уезжает (#503)")
	assert_eq(camera.position, home)
	assert_not_null(target.material_overlay, "цель подсвечена сразу")
	assert_true(shot.offered())
	shot.go()
	camp._process(PrologueView.TRAVEL * 0.5)
	assert_false(camp._thought.visible)
	assert_true(shot.showing())
	assert_ne(camera.position, home)
	assert_not_null(target.material_overlay)
	Thoughts.push("border", "Сюда нельзя.")
	camp._update_thoughts(0.05)
	assert_true(camp._thought.visible)
	assert_eq(hud.buttons_box.get_child_count(), count)
	assert_eq(hud._focus_button, "b:stone")
	var cell: Vector2i = WorldState.noah_cell() + Vector2i.RIGHT
	for i: int in range(2):
		World.clear_queue()
		var pixel: Vector2 = camera.unproject_position(WorldView.cell_center(cell))
		camp._click(pixel, false, "body")
		assert_eq(World.queue, ["move:%d,%d" % [cell.x, cell.y]])
		camp._process(3.5)
	assert_eq(camera.position, home)
	assert_false(shot.showing())
	assert_not_null(target.material_overlay, "подсветка ждёт, пока дело не сделано")
	assert_eq(hud._focus_button, "b:stone")
	hud.press_button_id("b:stone")
	assert_eq(hud._focus_button, "")
	camp._process(0.01)
	assert_null(target.material_overlay)
	shot.begin({"cell": cell, "seconds": 2.0, "light": "", "button": "b:stone"}, WorldState.noah_cell())
	WorldState.noah_x += 1
	shot.camera_center(home, 0.1, true)
	assert_eq(shot.button, "")
	Head.life = 2
	assert_eq(shot.camera_center(home, 0.1, true), home)
	assert_false(shot.showing())
