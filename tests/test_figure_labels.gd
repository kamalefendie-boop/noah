extends GutTest
## Имена в мире зависят от попадания указателя в одну видимую фигуру.
const SETTINGS_PATH: String = "user://test_wound_style.json"
const FIGHT: String = "test_figure_labels"
const HERE: Vector2i = Vector2i(22, 18)
var screen: SubViewport
var camp: Node3D
var view: WorldView
var camera: Camera3D


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	LoopManager.save()
	screen = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	screen.handle_input_locally = true
	add_child(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	screen.add_child(camp)
	Clock.running = false
	TestKit.start_at(ArcData.first_point_id())
	view = camp.get("_view")
	camera = camp.get("_camera")
	WorldState.path.clear()
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	view._update_noah()
	view._update_people()
	camera.position = view.noah.position + camera.global_basis.z * camp.CAMERA_DISTANCE
	camera.force_update_transform()


func after_each() -> void:
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	screen.free()
	Clock.running = false
	LoopManager.booted = false
	Combat.combats.erase(FIGHT)
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)
	Hud.debug = false


func _point(pixel: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	screen.push_input(motion, true)
	camp._update_look()
	view._process(0.0)


func _person(id: String, delta: Vector2i) -> Label3D:
	var npc: Dictionary = WorldState.npcs[id]
	npc["x"] = HERE.x + delta.x
	npc["y"] = HERE.y + delta.y
	npc["out"] = ""
	npc["path"] = []
	view._update_people()
	return view._people[id]["label"]


func _pixel(actor: Dictionary) -> Vector2:
	return camera.unproject_position((actor["body"] as MeshInstance3D).global_position)


func test_one_name_even_with_alt_then_none_after_departure_or_loss_of_sight() -> void:
	var first: Label3D = _person("yon", Vector2i(1, 1))
	var second: Label3D = _person("sivy", Vector2i(2, 0))
	view.inspect_all = true
	_point(_pixel(view._people["yon"]))
	assert_string_contains(first.text, ArcData.npc_name("yon"))
	assert_false(second.text.contains(ArcData.npc_name("sivy")))
	_point(_pixel(view._people["sivy"]))
	assert_false(first.text.contains(ArcData.npc_name("yon")))
	assert_string_contains(second.text, ArcData.npc_name("sivy"))
	_point(Vector2(800, 435))
	assert_false(second.text.contains(ArcData.npc_name("sivy")))
	_point(_pixel(view._people["sivy"]))
	WorldState.noah_dir = 4
	view._process(0.0)
	assert_false(second.is_visible_in_tree())
	assert_false(second.text.contains(ArcData.npc_name("sivy")))


func test_attention_and_body_do_not_reveal_a_name() -> void:
	var label: Label3D = _person("yon", Vector2i(1, 1))
	WorldState.npcs["yon"]["chase"] = 1
	var marks: Array[Dictionary] = view.attention_marks(camera, screen.get_visible_rect())
	assert_eq(marks.size(), 1)
	assert_eq(marks[0]["mark"], "!")
	_point(_pixel(view._people["yon"]))
	var rects: Array[Rect2] = view._figure_labels._occupied
	assert_false(rects[0].intersects(rects.back()))
	WorldState.npcs["yon"]["out"] = "dead"
	view.inspect_all = true
	_point(Vector2(800, 435))
	assert_eq(label.text, "тело")
	_point(_pixel(view._people["yon"]))
	assert_string_contains(label.text, ArcData.npc_name("yon"))
	assert_string_contains(label.text, "тело")


func test_hovered_name_clears_speech_and_returns_after_it_fades() -> void:
	var label: Label3D = _person("yon", Vector2i(2, 0))
	var pixel: Vector2 = _pixel(view._people["yon"])
	_point(pixel)
	var before: Rect2 = view._figure_labels._occupied.back()
	camp._show_subtitle("Поговорим позже.", "yon")
	camp._update_edge_people()
	_point(pixel)
	var line: Rect2 = camp._subtitle.get_global_rect()
	assert_true(line.has_area())
	assert_true(before.intersects(line))
	assert_string_contains(label.text, ArcData.npc_name("yon"))
	var name_rect: Rect2 = view._figure_labels._occupied.back()
	assert_false(name_rect.intersects(line))
	camp._subtitle.clear()
	_point(pixel)
	assert_eq(view._figure_labels._occupied.back(), before)
	assert_string_contains(label.text, ArcData.npc_name("yon"))


func test_interface_and_modal_window_clear_name_without_moving_cursor() -> void:
	var label: Label3D = _person("yon", Vector2i(1, 1))
	WorldState.npcs["yon"]["wounds"] = 1
	var pixel: Vector2 = _pixel(view._people["yon"])
	_point(pixel)
	assert_string_contains(label.text, ArcData.npc_name("yon"))
	assert_true(view._figure_labels._wounds.visible)
	var blocker: Control = Control.new()
	blocker.position = pixel - Vector2(20, 20)
	blocker.size = Vector2(40, 40)
	screen.add_child(blocker)
	_point(pixel)
	assert_same(screen.gui_get_hovered_control(), blocker)
	assert_false(view._figure_labels._wounds.visible)
	assert_false(label.text.contains(ArcData.npc_name("yon")))
	blocker.hide()
	_point(pixel)
	assert_string_contains(label.text, ArcData.npc_name("yon"))
	camp._hud.toggle_journal()
	camp._process(0.0)
	view._process(0.0)
	assert_eq(view.hover_cell, Vector2i(-1, -1))
	assert_false(label.text.contains(ArcData.npc_name("yon")))
	camp._hud.toggle_journal()


func _fight() -> void:
	Combat.no_quiet = true
	var units: Array[Dictionary] = []
	for i: int in range(2):
		units.append({"id": "unit%d" % i, "name": ["Старший дозорный", "Младший дозорный"][i],
				"kind": "goblin", "cell": [23 + i, 19 - i], "dir": 4, "armor": "none",
				"wounds_max": 4, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1})
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah",
			"units": units, "ours": [] as Array[String], "on_win": [] as Array[Dictionary],
			"on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	WorldState.combat["units"]["unit0"]["wounds"] = 1
	view.inspect_all = true  # имена и слова в бою — по Alt (#548)
	view._update_units()


func test_active_and_quiet_units_update_between_turns() -> void:
	_fight()
	var first: Label3D = view._units["unit0"]["label"]
	var second: Label3D = view._units["unit1"]["label"]
	for quiet: bool in [false, true]:
		if quiet:
			WorldState.quiet_combat = WorldState.combat
			WorldState.combat = {}
			view._update_units()
		view.inspect_all = true
		_point(_pixel(view._units["unit0"]))
		assert_string_contains(first.text, "Старший дозорный")
		assert_eq(first.text, "Старший дозорный", "Раны показаны только значками")
		assert_false(first.text.contains("1/4"))
		assert_true(first.is_visible_in_tree())
		assert_true(view._figure_labels._wounds.is_visible_in_tree())
		assert_eq(view._figure_labels._wounds.count, 1)
		assert_eq(second.text, "")
		_point(_pixel(view._units["unit1"]))
		assert_false(first.is_visible_in_tree(), "Без наведения нет ни счётчика, ни засечек")
		assert_false(view._figure_labels._wounds.visible)
		assert_string_contains(second.text, "Младший дозорный")
		_point(Vector2(800, 435))
		assert_eq(second.text, "")
		assert_false(view._figure_labels._wounds.visible)
		assert_false(first.is_visible_in_tree())
		Hud.debug = true
		view._process(0.0)
		assert_string_contains(first.text, "Старший дозорный")
		assert_string_contains(second.text, "Младший дозорный")
		Hud.debug = false
	var body: MeshInstance3D = view._units["unit0"]["body"]
	WorldState.quiet_combat = {}
	view._update_units()
	assert_false(view._pickable.has(body))


func _click_setting(button: Button) -> void:
	var center: Vector2 = button.get_global_rect().get_center()
	_point(center)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.global_position = center
		event.pressed = down
		screen.push_input(event, true)


func test_wound_style_in_pause_persists_and_changes_the_same_target() -> void:
	_fight()
	WorldState.combat["units"]["unit0"]["wounds"] = 2
	var actor: Dictionary = view._units["unit0"]
	_point(_pixel(actor))
	var marks: WorldView.FigureLabels.WoundMarks = view._figure_labels._wounds
	assert_false(marks.drops)
	assert_eq(marks.count, 2)
	for drops: bool in [true, false]:
		camp._hud.show_journal_page("Настройки")
		var page: PausePage = camp._hud.pause_page
		page.show_section("Интерфейс")  # рисунок ран — в разделе «Интерфейс» (#328)
		await get_tree().process_frame
		await get_tree().process_frame
		var button: Button = page.wound_drops if drops else page.wound_slashes
		# Клавиши теперь по группам (#86), настройки ниже — докручиваем, как игрок.
		page.ensure_control_visible(button)
		await get_tree().process_frame
		assert_true(page.get_global_rect().encloses(button.get_global_rect()))
		_click_setting(button)
		assert_eq(page.wound_drops.button_pressed, drops)
		assert_eq(page.wound_slashes.button_pressed, not drops)
		Settings.load_from(SETTINGS_PATH)
		assert_eq(Settings.wound_drops, drops)
		page.refresh()
		assert_true(button.button_pressed)
		camp._hud.toggle_journal()
		view.inspect_all = true
		_point(_pixel(actor))
		assert_true(marks.visible)
		assert_eq(marks.drops, drops)
		assert_eq(marks.count, 2)
		assert_eq((actor["label"] as Label3D).text, "Старший дозорный")
		_point(Vector2(800, 435))
		assert_false(marks.visible)


func test_wounds_follow_only_the_pointed_person_and_clear_under_windows() -> void:
	var label: Label3D = _person("yon", Vector2i(1, 1))
	WorldState.npcs["yon"]["wounds"] = 2
	var pixel: Vector2 = _pixel(view._people["yon"])
	_point(pixel)
	var marks: WorldView.FigureLabels.WoundMarks = view._figure_labels._wounds
	assert_true(marks.visible)
	assert_eq(marks.count, 2)
	assert_true(label.visible)
	WorldState.npcs["yon"]["wounds"] = 1
	view._process(0.0)
	assert_eq(marks.count, 1)
	view.inspect_all = true
	_point(Vector2(800, 435))
	assert_false(marks.visible)
	_point(pixel)
	assert_true(marks.visible)
	camp._hud.toggle_journal()
	camp._process(0.0)
	view._process(0.0)
	assert_false(marks.visible)
	camp._hud.toggle_journal()
	_point(pixel)
	WorldState.npcs["yon"]["out"] = "dead"
	view._process(0.0)
	assert_false(marks.visible)


func test_marks_change_target_and_stay_below_the_feet_at_every_zoom() -> void:
	_fight()
	WorldState.combat["units"]["unit1"]["wounds"] = 2
	for zoom: float in [7.0, 8.5, 10.0, 11.5, 13.0]:
		camera.size = zoom
		for i: int in range(2):
			var actor: Dictionary = view._units["unit%d" % i]
			_point(_pixel(actor))
			var marks: WorldView.FigureLabels.WoundMarks = view._figure_labels._wounds
			assert_true(marks.visible)
			assert_eq(marks.count, i + 1)
			var bounds: Rect2 = view._figure_labels._bounds(actor["body"])
			assert_almost_eq(marks.position.x, bounds.get_center().x, 1.0)
			assert_gt(marks.position.y, bounds.end.y)
			assert_true(screen.get_visible_rect().has_point(marks.position))
	view.hide()
	assert_false(view._figure_labels._wounds.is_visible_in_tree())


func test_intent_keeps_warning_without_naming_another_figure() -> void:
	_fight()
	Combat.shown_for = CombatMemory._shown_key(WorldState.combat)
	Combat.shown = {"unit0": {"value": "guard:unit1", "seen": 2}, "unit1": {"value": "strike:unit0", "seen": 1}}
	var guard: Label3D = view._units["unit0"]["intent"]
	var other: Label3D = view._units["unit1"]["intent"]
	_point(_pixel(view._units["unit1"]))
	assert_string_contains(guard.text, "прикроет Ноя")
	assert_string_contains(guard.text, "••")
	assert_false(guard.text.contains("Младший дозорный"))
	assert_string_contains(other.text, "ударит")
	assert_false(other.text.contains("Старший дозорный"))
	_point(Vector2(800, 435))
	assert_string_contains(guard.text, "прикроет Ноя")
	assert_eq(other.text, "")
	# Без Alt — те же знаки без слов (#548).
	view.inspect_all = false
	view._update_units()
	assert_false(guard.text.contains("прикроет"))
	assert_string_contains(guard.text, "••")


func test_adjacent_labels_and_words_clear_figures_at_all_zooms() -> void:
	_fight()
	WorldState.combat["units"]["unit1"]["wounds"] = 2
	view.float_word("unit0", "заметил")
	view.float_word("unit1", "заметил")
	for zoom: float in [7.0, 8.5, 10.0, 11.5, 13.0]:
		camera.size = zoom
		for edge: float in [0.0, 0.43, -0.43]:
			var pixel: Vector2 = _pixel(view._units["unit1"])
			camera.h_offset += (pixel.x - (0.5 + edge) * screen.size.x) * zoom / screen.size.y
			camera.force_update_transform()
			_point(_pixel(view._units["unit1"]))
			var rects: Array[Rect2] = view._figure_labels._occupied
			assert_string_contains(view._units["unit1"]["label"].text, "Младший дозорный")
			# В центре видны Ной, обе фигуры, имя, засечки и два всплывающих слова.
			if edge == 0.0:
				assert_gte(rects.size(), 7)
			var n: int = 1
			for actor: Dictionary in view._units.values():
				if view._figure_labels._bounds(actor["body"]).intersects(screen.get_visible_rect()):
					n += 1
			for i: int in range(n, rects.size()):
				assert_true(screen.get_visible_rect().encloses(rects[i]))
				for j: int in range(i):
					assert_false(rects[i].intersects(rects[j]), "%s, %s: %s, %s" % [zoom, edge, rects[i], rects[j]])


func test_raised_head_pushes_the_sign_up_and_lowering_is_gradual() -> void:
	for zoom: float in [7.,11.,13.]:
		var px := 900./zoom
		var up := WorldView.FigureLabels.head_margin(300., 290., px, 0., .016)
		assert_almost_eq(300. - px * up, 290. - .30 * px, .001)
		var down := WorldView.FigureLabels.head_margin(300., 350., px, up, .016)
		assert_gt(down,0.)
		assert_lt(down,up)
		assert_eq(WorldView.FigureLabels.head_margin(300., 350., px, down, 1.), 0.)


func test_chief_intent_clears_the_raised_falchion_at_both_zooms() -> void:
	var figure := PersonFigure.new()
	figure._key = "goblin_chief"
	var actor := {"figure": figure, "intent_glyph": {"code": "intent_strike"}}
	var labels := WorldView.FigureLabels.new()
	labels._screen = screen.get_visible_rect().grow(-8.)
	var bounds := Rect2(540., 270., 72., 144.)
	for zoom: float in [7., 13.]:
		labels._pixels = screen.size.y / zoom
		labels._occupied.clear()
		labels._occupied.append(bounds)
		labels._glyph_rows.clear()
		labels._place_glyphs(actor, bounds)
		assert_eq(labels._glyph_rows.size(), 1)
		var badge: Rect2 = labels.occupied_rects().back()
		# Верх клинка в проекции игрового замаха относительно капсулы вожака.
		var blade_y := bounds.position.y - .75 * labels._pixels
		# Даже на 1152×648 за внешней кромкой обводки остаются два пикселя.
		assert_gte(blade_y - (badge.end.y + .75), 2.)
		assert_almost_eq(badge.get_center().x, bounds.get_center().x, .01)
