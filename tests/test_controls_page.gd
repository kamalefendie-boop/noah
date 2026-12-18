extends GutTest
## Страница «Управление» (#86): клавиши по группам, одна команда — одна строка, клавиша — плашкой;
## назначенная клавиша точного броска подставляется; переключатели и рисунок ран — с состоянием словом.

const SETTINGS_PATH: String = "user://test_controls_page_settings.json"
var _scene: Node3D
var _hud: Hud
var _page: PausePage


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_hud = _scene.get("_hud")
	_page = _hud.pause_page
	_hud.show_journal_page("Управление")  # настройки и клавиши (из меню паузы, #324)


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


## Клавиши — раздел «Управление» страницы настроек (#328).
func _box() -> VBoxContainer:
	return _page.sections["Управление"] as VBoxContainer


## Все строки «клавиши → действие» страницы.
func _rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for grid: Node in _box().get_children():
		if not grid is GridContainer:
			continue
		var cells: Array[Node] = grid.get_children()
		assert_eq(cells.size() % 2, 0, "в сетке пары «клавиша — действие»")
		for i: int in range(0, cells.size(), 2):
			rows.append({"keys": _page.key_texts(cells[i] as HBoxContainer), "action": (cells[i + 1] as Label).text})
	return rows


func test_pause_opens_on_controls_page() -> void:
	assert_true(_hud.journal.visible and _page.visible)


func test_groups_follow_context_in_order() -> void:
	var titles: Array[String] = []
	for child: Node in _box().get_children():
		if child is Label:
			titles.append((child as Label).text)
	var last: int = -1
	for title: String in ["Общее", "Ходьба и камера", "Люди и действия", "Повтор", "Бой", "Клавиши"]:
		var at: int = titles.find(title)
		assert_gt(at, last, "группа «%s» на своём месте" % title)
		last = at


func test_each_command_is_its_own_line_with_key_apart_from_action() -> void:
	var rows: Array[Dictionary] = _rows()
	assert_gt(rows.size(), 15)
	var all_keys: Array[String] = []
	for row: Dictionary in rows:
		var keys: PackedStringArray = row["keys"]
		assert_false(keys.is_empty(), "у строки «%s» есть клавиша" % row["action"])
		assert_false(str(row["action"]).contains("·"), "одна команда в строке: %s" % row["action"])
		for key: String in keys:
			assert_false(str(row["action"]).begins_with(key + " —"), "клавиша не повторяется в тексте действия")
			all_keys.append(key)
	# Сверка с реализацией: камера (camera_follow.gd), ожидание, повтор пути, меню персонажа, бой (main.gd).
	for key: String in ["Esc", "J", "Alt", "ЛКМ", "Shift", "Ctrl", "W A S D", "Колесо", "Средняя кнопка", "Home",
			"Enter", "1–5", "Z", "R", "Q", "F", "Пробел"]:
		assert_has(all_keys, key)


func test_precise_throw_shows_the_assigned_key() -> void:
	assert_eq(Array(_page.key_texts(_page.precise_key_cell())), [OS.get_keycode_string(Settings.precise_keycode())])
	_page.precise.pressed.emit()
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_T
	_scene._input(key)
	assert_eq(Array(_page.key_texts(_page.precise_key_cell())), ["T"], "после переназначения — новая клавиша")


func test_toggles_say_their_state_in_words() -> void:
	assert_true(_page.wasd.text.ends_with("выкл"))
	_page.wasd.button_pressed = true
	assert_true(_page.wasd.text.ends_with("вкл") and not _page.wasd.text.ends_with("выкл"))
	_key(KEY_F6)  # переключение клавишей на открытой паузе
	assert_false(_page.wasd.button_pressed)
	assert_true(_page.wasd.text.ends_with("выкл"))
	for toggle: CheckButton in [_page.slow, _page.calm, _page.forgiving]:
		assert_true(toggle.text.ends_with("выкл"))
		assert_ne(toggle.focus_mode, Control.FOCUS_NONE, "переключатель доступен с клавиатуры")


func test_wound_choice_marks_the_selected_one_in_words() -> void:
	assert_string_contains(_page.wound_slashes.text, "выбрано")
	assert_false(_page.wound_drops.text.contains("выбрано"))
	_page.wound_drops.button_pressed = true
	_page.wound_drops.pressed.emit()
	assert_string_contains(_page.wound_drops.text, "выбрано")
	assert_false(_page.wound_slashes.text.contains("выбрано"))
	assert_true(Settings.wound_drops)


func test_long_page_scrolls_to_settings_and_closing_sends_no_command() -> void:
	_page.show_section("Интерфейс")  # логи — в разделе «Интерфейс» (#328)
	await get_tree().process_frame
	await get_tree().process_frame
	_page.ensure_control_visible(_page.logs)
	await get_tree().process_frame
	assert_true(_page.get_global_rect().grow(1).encloses(_page.logs.get_global_rect()), "до логов можно докрутить")
	World.clear_queue()
	_key(KEY_ESCAPE)
	assert_false(_hud.journal.visible, "Esc закрывает паузу")
	assert_eq(World.queue.size(), 0, "закрытие не шлёт команд")
