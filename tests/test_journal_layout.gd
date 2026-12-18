extends GutTest
## Журнал перекрывает лагерь на каждой вкладке и не меняет состояние скрытых элементов.

const SETTINGS_PATH: String = "user://test_journal_settings.json"

var _window: SubViewport
var _scene: Node3D
var _hud: Hud


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_window = SubViewport.new()
	_window.size = Vector2i(1152, 648)
	_window.own_world_3d = true
	add_child_autofree(_window)
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_window.add_child(_scene)
	_hud = _scene.get("_hud")
	Clock.running = false


func after_each() -> void:
	LoopManager.booted = false
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _key(code: Key) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.pressed = true
	_window.push_input(key, true)


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		_window.push_input(click, true)
		assert_true(_window.is_input_handled(), "подложка перехватывает щелчок")


func test_tabs_hide_field_and_block_clicks_then_restore_mode() -> void:
	var face: TextureRect = _scene.get("_noah_face")
	var errand: Label = _scene.get("_errand_label")
	var start: int = WorldState.step
	await get_tree().process_frame
	# До открытия журнала первый кадр может повернуть Ноя к курсору.
	for cmd: String in World.queue:
		assert_true(cmd.begins_with("look:"), cmd)
	World.apply_queued()
	assert_true(World.queue.is_empty())
	assert_true(face.is_visible_in_tree())
	assert_true(_scene.bar._gear.is_visible_in_tree())
	assert_false(_hud.inventory.is_visible_in_tree(), "без второй строки инвентаря")
	for close: Key in [KEY_J, KEY_ESCAPE]:
		_key(KEY_J)
		assert_true(_hud.journal.visible)
		for page: String in ["Память", "Ной", "Управление", "Память"]:
			_hud.show_journal_page(page)
			await get_tree().process_frame
			assert_true(Clock.paused)
			assert_almost_eq(_hud.journal.get_rect().get_center().x, 576.0, 1.0)
			assert_false(face.is_visible_in_tree())
			assert_false(errand.is_visible_in_tree())
			assert_false(_hud.inventory.is_visible_in_tree())
			assert_false(_scene.bar._gear.is_visible_in_tree())
			assert_false(_hud.buttons_box.is_visible_in_tree())
			var before: String = WorldState.fingerprint()
			_click(face.get_global_rect().get_center())
			_click(Vector2(8, 8))
			assert_eq((_hud._journal_tabs.get_pressed_button() as Button).text, page)
			assert_true(World.queue.is_empty())
			assert_eq(WorldState.fingerprint(), before)
			assert_eq(WorldState.step, start)
		_key(close)
		assert_false(_hud.journal.visible)
		assert_true(face.is_visible_in_tree())
		assert_true(_scene.bar._gear.is_visible_in_tree())
		assert_false(_hud.inventory.is_visible_in_tree(), "без второй строки инвентаря")
		assert_true(_hud.buttons_box.is_visible_in_tree())
		assert_false(_hud._precise_btn.is_visible_in_tree())


func test_journal_restores_combat_strip_and_unchanged_turn_order() -> void:
	Combat.no_quiet = true
	Combat.start("goblin_ravine")
	_scene._on_ticked()
	var order: Array[Dictionary] = Combat.queue_view()
	assert_true(_hud.turn_strip.is_visible_in_tree())
	for page: String in ["Память", "Ной", "Управление"]:
		_hud.show_journal_page(page)
		_hud.refresh()
		assert_false(_hud.turn_strip.is_visible_in_tree())
	_key(KEY_ESCAPE)
	assert_true(_hud.turn_strip.is_visible_in_tree())
	assert_eq(Combat.queue_view(), order)
	Combat.no_quiet = false


func test_short_memory_and_scrolled_history_survive_tab_switch() -> void:
	_hud.show_journal_page("Память")
	await get_tree().process_frame
	var short_size: Vector2 = _hud.journal.size
	assert_false(_hud.journal_text.get_parsed_text().contains("Факты"))
	assert_false(_hud.journal_text.get_parsed_text().contains("Записи"))
	assert_string_contains(_hud.journal_text.get_parsed_text(), "Зацепки")
	for i: int in range(40):
		Head.chains.append(["a:pour_wine@sivy", "e:sivy_horst_brawl_d2"])
	_hud.refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gt(_hud.journal.size.y, short_size.y)
	assert_string_contains(_hud.journal_text.get_parsed_text(), Knowledge.chain_line(Head.chains[0]))
	_hud._journal_memory.scroll_vertical = 120
	var scroll: int = _hud._journal_memory.scroll_vertical
	assert_gt(scroll, 0)
	_hud.show_journal_page("Управление")
	await get_tree().process_frame
	for toggle: CheckButton in [_hud.pause_page.wasd, _hud.pause_page.slow, _hud.pause_page.calm]:
		assert_lt(toggle.size.x, _hud.pause_page.size.x / 2)
		assert_ne(toggle.focus_mode, Control.FOCUS_NONE)
	_key(KEY_J)
	await get_tree().process_frame
	assert_true(_hud._journal_memory.is_visible_in_tree())
	assert_eq(_hud._journal_memory.scroll_vertical, scroll)
	assert_eq(Head.chains.size(), 40)
