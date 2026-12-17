extends GutTest
## Проверяем саму панель в окне с тем же масштабированием, что и у игры.
const Camp = preload("res://scenes/main.gd")
const WINDOWS: Array[Vector2i] = [
	Vector2i(1152, 648), Vector2i(1280, 800), Vector2i(1600, 675), Vector2i(1920, 1080)
]

var screen: SubViewport
var hud: Hud


func before_each() -> void:
	TestKit.reset()
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	var none: Array[Dictionary] = []
	Schedules.entries["yon"] = none
	screen = SubViewport.new()
	screen.size = WINDOWS[0]
	add_child_autofree(screen)
	hud = Hud.new()
	screen.add_child(hud)
	World.submit("talk:yon")
	World.step()
	hud.refresh()


func _layout() -> void:
	for i: int in range(5):
		await get_tree().process_frame


## Ответ «сплетни» на первом узле (#279) — последним, сверх ответов узла.
func _gossip() -> int:
	for o: Dictionary in Dialogues.options():
		if str(o["id"]) == Gossip.OPEN:
			return 1
	return 0


func _four_choices() -> void:
	for id: String in ["sivy_drinks_evenings", "dogs_bark_at_night", "goblin_tracks_ford"]:
		Knowledge.learn(id)
	hud.refresh()


func test_short_history_and_choices_fit_after_resize() -> void:
	for count: int in [1, 4]:
		if count == 4:
			_four_choices()
		for res: Vector2i in WINDOWS:
			screen.size = res
			var scale: float = minf(res.x / 1152.0, res.y / 648.0)
			screen.size_2d_override = Vector2i(Vector2(res) / scale)
			screen.size_2d_override_stretch = true
			await _layout()
			var text: RichTextLabel = hud.dialogue_text
			var gap: float = hud.dialogue_options.global_position.y - text.global_position.y - text.get_content_height()
			assert_between(gap, 10.0, 35.0, str(res))
			assert_gte(text.size.y, float(text.get_content_height()), str(res))
			assert_eq(hud.dialogue_options.get_child_count(), count + _gossip())
			var visible_area: Rect2 = hud.dialogue.body.scroll.get_global_rect().grow(1)
			for reply: Button in hud.dialogue_options.get_children():
				assert_true(visible_area.encloses(reply.get_global_rect()), str(res))
				assert_true(hud.dialogue.get_global_rect().encloses(reply.get_global_rect()))
			if count == 4 and res == WINDOWS[0]:
				assert_gt(hud.dialogue_options.get_child(1).size.y, hud.dialogue_options.get_child(0).size.y)


func test_history_follows_new_lines_and_preserves_manual_scroll() -> void:
	_four_choices()
	for i: int in range(20):
		hud.dialogue.history.append("Длинная строка разговора. ".repeat(4))
	hud.refresh()
	await _layout()
	var bar: VScrollBar = hud.dialogue_text.get_v_scroll_bar()
	assert_gt(bar.max_value, bar.page)
	assert_almost_eq(bar.value + bar.page, bar.max_value, 1.0)
	var first: Button = hud.dialogue_options.get_child(0)
	var rect: Rect2 = first.get_global_rect()
	bar.value = 0
	hud.refresh()
	await _layout()
	assert_eq(bar.value, 0.0)
	assert_same(hud.dialogue_options.get_child(0), first)
	assert_eq(first.get_global_rect(), rect)
	hud.dialogue.history.append("Последняя реплика.")
	hud.refresh()
	await _layout()
	assert_almost_eq(bar.value + bar.page, bar.max_value, 1.0)
	assert_eq(first.get_global_rect(), rect)


func test_number_and_mouse_send_same_choices_in_order() -> void:
	var camp: Camp = Camp.new()
	autofree(camp)
	camp._hud = hud
	var sent: Array[String] = []
	hud.command.connect(func(cmd: String) -> void: sent.append(cmd))
	for count: int in [1, 4]:
		if count == 4:
			_four_choices()
			Head.heard["yon:warned:0"] = true
			Head.heard["yon:warned:1"] = true
			hud.refresh()
		await _layout()
		var options: Array[Dictionary] = Dialogues.options()
		assert_eq(options.size(), count + _gossip())
		for i: int in range(count):
			var button: Button = hud.dialogue_options.get_child(i)
			var center: Vector2 = button.get_global_rect().get_center()
			var move: InputEventMouseMotion = InputEventMouseMotion.new()
			move.position = center
			screen.push_input(move, true)
			var key: InputEventKey = InputEventKey.new()
			key.keycode = (KEY_1 + i) as Key
			key.pressed = true
			camp._unhandled_input(key)
			for down: bool in [true, false]:
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = center
				click.pressed = down
				screen.push_input(click, true)
			var expected: String = "say:" + str(options[i]["id"])
			assert_eq(sent, [expected, expected])
			sent.clear()


func test_combined_warnings_fit_and_overflow_is_scrollable() -> void:
	var panel: DialogueView.DialoguePanel = hud.dialogue.body
	panel.replace_options([])
	var option: Dictionary = {"text": "Длинный ответ. ".repeat(16), "heard": true, "risky": true,
			"impossible": true, "prev": "поверил"}
	for i: int in range(4):
		panel.add_reply(i, option, [DialogueView.CRUEL_MARK, DialogueView.LEVER_NAMES["leverage"]], func() -> void: pass)
	await _layout()
	var last: Button = hud.dialogue_options.get_child(3)
	for mark: String in ["ЖЕСТОКО", "СЛАБОСТЬ", "РИСКОВАННО", "УЖЕ СЛЫШАЛ", "спросит, откуда знаю", "поверил"]:
		assert_string_contains(last.accessibility_name, mark)
	for label: Label in last.get_children():
		assert_true(last.get_global_rect().encloses(label.get_global_rect()))
	assert_gt(panel.choices.size.y, panel.scroll.size.y)
	last.grab_focus()
	await _layout()
	assert_gt(panel.scroll.scroll_vertical, 0)
	assert_gte(panel.history.size.y, float(panel.history.get_content_height()))


func test_current_line_uses_header_and_history_restores_the_speaker() -> void:
	var first: String = str(Dialogues.current_lines()[0]["text"])
	assert_eq(hud.dialogue_name.text, ArcData.npc_name("yon"))
	assert_eq(hud.dialogue_text.get_parsed_text(), first)
	var current: String = hud.dialogue_text.text
	assert_string_contains(current, DialogueView.COLOR_CURRENT)
	_four_choices()
	Head.heard["yon:warned:0"] = true
	Head.heard["yon:warned:1"] = true
	hud.refresh()
	var answer: Button = hud.dialogue_options.get_child(2)
	assert_false(answer.disabled)
	answer.grab_focus()
	hud.refresh()
	assert_same(hud.dialogue_options.get_child(2), answer)
	assert_true(answer.has_focus())
	hud.command.connect(World.submit)
	answer.pressed.emit()
	World.step()
	hud.refresh()
	var lines: Array[Dictionary] = Dialogues.current_lines()
	assert_eq(lines.size(), 2)
	var transcript: String = hud.dialogue_text.get_parsed_text()
	assert_true(transcript.begins_with(hud.dialogue_name.text.to_upper() + " — " + first))
	assert_string_contains(transcript, "НОЙ — ")
	assert_eq(transcript.count(hud.dialogue_name.text.to_upper()), 1)
	assert_true(transcript.ends_with(str(lines[0]["text"]) + "\n" + str(lines[1]["text"])))
	assert_false(hud.dialogue_text.text.contains(current), "Предыдущий узел перешёл в историю")
	assert_string_contains(hud.dialogue_text.text, DialogueView.COLOR_PAST)
	assert_string_contains(hud.dialogue_text.text, DialogueView.COLOR_FAMILIAR)


func test_current_speech_stands_out_even_when_familiar() -> void:
	var past: Color = Color(DialogueView.COLOR_PAST)
	_check_contrast(past, DialogueView.DialoguePanel.BACKGROUND)
	for color: Color in [Color(DialogueView.COLOR_CURRENT), Color(DialogueView.COLOR_FAMILIAR)]:
		assert_gt(color.srgb_to_linear().get_luminance(), past.srgb_to_linear().get_luminance())
	assert_ne(DialogueView.COLOR_CURRENT, DialogueView.COLOR_FAMILIAR)


func test_speaker_changes_keep_attribution() -> void:
	var node: Dictionary = Dialogues.current_node()
	var original: Array = node["lines"]
	var lines: Array[Dictionary] = []
	for who: String in ["yon", "noah", "yon"]:
		lines.append({"who": who, "text": "Реплика"})
	node["lines"] = lines
	Dialogues.node_shown.emit("yon", "start")
	hud.refresh()
	node["lines"] = original
	var text: String = hud.dialogue_text.get_parsed_text()
	assert_true(text.ends_with("НОЙ — Реплика\n\n%s — Реплика" % hud.dialogue_name.text.to_upper()))


func test_contrast_of_reply_states() -> void:
	_four_choices()
	Head.heard["yon:warned:0"] = true
	Head.heard["yon:warned:1"] = true
	hud.refresh()
	await _layout()
	var warning: Button = hud.dialogue_options.get_child(2)
	for tag: String in ["ФАКТ", "РИСКОВАННО", "УЖЕ СЛЫШАЛ"]:
		assert_string_contains(warning.accessibility_name, tag)
	for button: Button in hud.dialogue_options.get_children():
		for state: String in ["normal", "hover", "pressed"]:
			var bg: StyleBoxFlat = button.get_theme_stylebox(state)
			var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
			_check_contrast(button.get_theme_color(key), bg.bg_color)
			for label: Label in button.get_children():
				_check_contrast(label.get_theme_color("font_color"), bg.bg_color)


func _check_contrast(fg: Color, bg: Color) -> void:
	var ratio: float = (fg.srgb_to_linear().get_luminance() + 0.05) / (bg.srgb_to_linear().get_luminance() + 0.05)
	assert_gte(ratio, 4.5)
