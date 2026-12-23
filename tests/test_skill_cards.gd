extends GutTest
## Раздача в интерфейсе тестовой арки: номера, текст, фокус и выбор.

var _viewport: SubViewport
var _row: SkillCards


func before_each() -> void:
	TestKit.reset()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1152, 648)
	add_child_autofree(_viewport)
	_row = SkillCards.new()
	_row.setup(ThemeDB.fallback_font, _art)
	_row.anchor_left = 0.15
	_row.anchor_right = 0.85
	_row.anchor_top = 0.16
	_row.anchor_bottom = 0.90
	_viewport.add_child(_row)


func _art(skill: String, face_down: bool, cracked: bool, _width: float) -> Control:
	var art: CardArt = CardArt.new()
	art.tex = CardArt.card_texture("back" if face_down else skill)
	art.rank = -1 if face_down else Head.skill_rank(skill)
	if cracked:
		art.add_child(CrackOverlay.new())
	return art


func _column(index: int) -> SkillCards.Column:
	return _row.get_child(index) as SkillCards.Column


func _motion(point: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = point
	_viewport.push_input(event, true)


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		_viewport.push_input(event, true)


func _deal() -> Array[Dictionary]:
	return [
		{"skill": "throwing", "closed": false, "blot": false},
		{"skill": "cooking", "closed": true, "blot": false},
		{"skill": "stealth", "closed": false, "blot": true},
	]


func test_numbered_back_then_open_blind_and_cracked() -> void:
	var entries: Array[Dictionary] = _deal()
	_row.start_deal(entries.size())
	for index: int in range(entries.size()):
		var column: SkillCards.Column = _column(index)
		assert_eq((column.art.get_node("number") as Label).text, str(index + 1))
		assert_eq((column.art as CardArt).tex, CardArt.card_texture("back"))
		assert_eq(column._text.get_child_count(), 0)
		assert_false(_row.can_pick(index))
	_row.reveal(entries, 1)
	assert_eq((_column(0).art as CardArt).tex, CardArt.card_texture("throwing"))
	assert_eq((_column(0)._text.get_child(0) as Label).text, str(Development.skills["throwing"]["name"]))
	assert_eq(_column(0).take.text, "Взять")
	assert_true(_row.can_pick(0))
	assert_false(_row.can_pick(1))
	_row.reveal(entries, 3)
	assert_eq((_column(1).art as CardArt).tex, CardArt.card_texture("back"))
	assert_eq((_column(1).art as CardArt).rank, -1)
	assert_eq(_column(1)._text.get_child_count(), 1)
	assert_eq((_column(1)._text.get_child(0) as Label).text, "Закрыта. Только вслепую.")
	assert_eq(_column(1).take.text, "Взять вслепую")
	assert_true(_row.can_pick(1))
	assert_true(_column(2).art.get_child(0) is CrackOverlay, "треснутая — с трещиной")
	assert_eq((_column(2)._text.get_child(0) as Label).text, "Треснута. Не взять.")
	assert_false(_row.can_pick(2))
	assert_false(_row.can_pick(-1))
	assert_false(_row.can_pick(3))


func test_focus_survives_flips_and_hover_highlights_one_column() -> void:
	var entries: Array[Dictionary] = _deal()
	_row.start_deal(entries.size())
	_row.reveal(entries, 1)
	var button: Button = _column(0).take
	button.grab_focus()
	await wait_process_frames(3)
	assert_true(button.has_focus())
	assert_true(_column(0)._active)
	_motion(_column(1).art.get_global_rect().get_center())
	assert_false(_column(0)._active)
	assert_true(_column(1)._active, "наведение действует на всю колонку")
	_row.reveal(entries, 2)
	await wait_process_frames(2)
	assert_eq(_column(0).take, button)
	assert_true(button.has_focus())
	assert_true(_column(1)._active)
	_motion(_column(1).take.get_global_rect().get_center())
	assert_true(_column(1)._active, "дочерняя кнопка остаётся частью колонки")
	_row.reveal(entries, 3)
	_motion(Vector2(5.0, 5.0))
	assert_true(_column(0)._active, "после ухода мыши колонку определяет фокус")
	assert_false(_column(1)._active)
	assert_false(_column(2)._active)


func test_fixed_art_and_accessible_buttons_with_long_text_at_both_resolutions() -> void:
	Head.skill_deal.assign(_deal())
	Head.skill_deal[2]["blot"] = false
	_row.start_deal(Head.skill_deal.size())
	_row.reveal(Head.skill_deal, 3)
	var effect: RichTextLabel = _column(0)._text.get_child(1) as RichTextLabel
	effect.text = effect.text.repeat(25)
	for resolution: Vector2i in [Vector2i(1152, 648), Vector2i(1920, 1080)]:
		_viewport.size = resolution
		await wait_process_frames(4)
		var first: SkillCards.Column = _column(0)
		assert_eq(first.art.size, Vector2(SkillCards.ART_WIDTH, ceilf(SkillCards.ART_HEIGHT)))
		assert_true(first.description.get_v_scroll_bar().is_visible_in_tree())
		for index: int in range(3):
			var button: Button = _column(index).take
			assert_eq(button.position.y, first.take.position.y, "кнопки на одной линии")
			assert_lt(button.get_global_rect().end.y, float(resolution.y) - 24.0,
					"строка повтора под кнопками")
		var wheel: InputEventMouseButton = InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.position = first.description.get_global_rect().get_center()
		wheel.pressed = true
		first.description.scroll_vertical = 0
		await wait_process_frames(2)
		_viewport.push_input(wheel, true)
		await wait_process_frames(2)
		assert_gt(first.description.scroll_vertical, 0)


func test_click_sends_the_column_number_to_choice() -> void:
	Head.skill_points = 1
	Head.skill_deal.assign(_deal())
	_row.start_deal(Head.skill_deal.size())
	_row.reveal(Head.skill_deal, 3)
	_row.picked.connect(func(index: int) -> void: Development.choose_card(index))
	await wait_process_frames(3)
	var blind: Button = _column(1).take
	_motion(blind.get_global_rect().get_center())
	_click(blind.get_global_rect().get_center())
	assert_eq(Head.skill_rank("cooking"), 1)
	assert_eq(Head.skill_rank("throwing"), 0)
	assert_true(Head.skill_deal.is_empty())


func test_loaded_deal_starts_face_down_and_reopens_the_same_cards() -> void:
	Head.skill_points = 1
	Head.skill_deal.assign(_deal())
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.skill_deal, _deal())
	_row.start_deal(Head.skill_deal.size())
	for index: int in range(Head.skill_deal.size()):
		assert_eq((_column(index).art as CardArt).tex, CardArt.card_texture("back"))
		assert_false(_row.can_pick(index))
	_row.reveal(Head.skill_deal, 3)
	assert_true(_row.can_pick(0))
	assert_true(_row.can_pick(1))
	assert_false(_row.can_pick(2))


func test_camp_cards_match_keys_and_click_then_restore_the_field() -> void:
	_row.hide()
	_viewport.own_world_3d = true
	assert_true(LoopManager.save())
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_viewport.add_child(camp)
	Clock.running = false
	var hud: Hud = camp.get("_hud")
	var errand: Label = camp.get("_errand_label")
	for choice: int in range(4):
		var index: int = choice % 3
		_viewport.size = Vector2i(1152, 648) if choice < 2 else Vector2i(1920, 1080)
		Head.skill_points = 1
		Development.deal("debug")
		var skill: String = str(Head.skill_deal[index]["skill"])
		var rank: int = Head.skill_rank(skill)
		hud.refresh()
		camp._update_player_view()
		assert_true(hud.skill_panel.visible)
		assert_false(hud.buttons_box.visible)
		assert_false(errand.visible)
		assert_false(camp.bar._gear.is_visible_in_tree())
		assert_false(hud._skill_cards.can_pick(index))
		hud._cards_shown = 3
		hud._refresh_skills()
		await wait_process_frames(3)
		var column: SkillCards.Column = hud._skill_cards.get_child(index)
		assert_eq((column.art.get_node("number") as Label).text, str(index + 1))
		assert_true(hud.skill_panel.get_global_rect().encloses(column.take.get_global_rect()))
		if choice == 3:
			var point: Vector2 = column.take.get_global_rect().get_center()
			_motion(point)
			_click(point)
		else:
			var event: InputEventKey = InputEventKey.new()
			event.keycode = [KEY_1, KEY_2, KEY_3][index]
			event.pressed = true
			_viewport.push_input(event, true)
		camp._update_player_view()
		assert_eq(Head.skill_rank(skill), rank + 1)
		assert_false(hud.skill_panel.visible)
		assert_false(hud._skill_shade.visible)
		assert_true((camp.get("_messages") as VBoxContainer).visible, "мысль доступна сразу после выбора")
		assert_true(camp.bar._gear.is_visible_in_tree(), "после выбора сразу видны предметы")
		assert_false(hud.inventory.visible, "нет дублирующей строки")
		assert_true(hud.buttons_box.visible)
		assert_true(errand.visible)
	LoopManager.booted = false
	Thoughts.clear()


func test_panel_fits_the_large_window_without_stretching_the_columns() -> void:
	var panel: PanelContainer = PanelContainer.new()
	_viewport.add_child(panel)
	panel.anchor_left = 0.15
	panel.anchor_right = 0.85
	panel.anchor_top = 0.03
	panel.anchor_bottom = 0.92
	SkillCards.fit_panel(panel, Vector2(_viewport.size))
	await wait_process_frames(2)
	assert_eq(panel.offset_top, 0.0)
	assert_eq(panel.offset_right, 0.0)
	_viewport.size = Vector2i(1920, 1080)
	SkillCards.fit_panel(panel, Vector2(_viewport.size))
	await wait_process_frames(2)
	assert_almost_eq(panel.size.x, 850.0, 1.0)
	assert_almost_eq(panel.size.y, 660.0, 1.0)
	assert_almost_eq(panel.get_rect().get_center().x, 960.0, 1.0)
