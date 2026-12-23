extends GutTest
## Ошибки, найденные проходом по всей игре 23 декабря 2026 (#545).

const SETTINGS_PATH: String = "user://test_bug_hunt_settings.json"
const Bar = preload("res://scenes/exploration/bar.gd")
const Motion = preload("res://scenes/levels/camp_motion.gd")
var _scene: Node3D
var _hud: Hud
var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_hud = _scene.get("_hud")
	_view = _scene.get("_view")


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func _open_talk() -> void:
	for did: String in Dialogues.dialogues:
		var who: String = str(Dialogues.dialogues[did]["who"])
		var at: Vector2i = WorldState.person_cell(who)
		for d: Vector2i in WorldState.DIRS:
			if Grid.is_walkable(at + d) and Occupancy.holder(at + d) == "":
				WorldState.noah_x = at.x + d.x
				WorldState.noah_y = at.y + d.y
				WorldState.npcs[who]["states"]["awake"] = 1
				World.submit("talk:" + did)
				World.step()
				if Dialogues.is_open():
					_scene._on_ticked()
					return


func _fight() -> void:
	for id: String in Combat.combats:
		var units: Array = Combat.combats[id]["units"]
		if units.is_empty():
			continue
		var c: Array = units[0]["cell"]
		for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2)]:
			var at: Vector2i = Vector2i(int(c[0]), int(c[1])) + d
			if Grid.is_walkable(at):
				WorldState.noah_x = at.x
				WorldState.noah_y = at.y
				WorldState.path = []
				Combat.no_quiet = true
				Combat.start(id)
				if Combat.is_active():
					return


func test_settings_open_from_pause_in_a_conversation() -> void:
	_open_talk()
	assert_true(Dialogues.is_open(), "разговор открыт")
	var pause: PauseMenu = _scene.get("_pause")
	_key(KEY_ESCAPE)
	assert_true(pause.visible)
	pause.settings_button.pressed.emit()
	assert_true(_hud.pause_page.is_visible_in_tree(), "настройки открылись")
	assert_gt(_hud.journal.get_index(), _hud.dialogue.get_index(), "журнал поверх разговора")
	assert_gt(_hud.journal.get_index(), _hud.skill_panel.get_index(), "и поверх карт")
	_key(KEY_ESCAPE)
	assert_true(pause.visible, "Esc — назад в паузу")
	_key(KEY_ESCAPE)
	assert_false(pause.visible)
	assert_true(Dialogues.is_open(), "разговор продолжается")


func test_digits_do_not_answer_under_the_journal() -> void:
	_open_talk()
	assert_true(Dialogues.is_open())
	_key(KEY_J)
	assert_true(_hud.journal.visible)
	World.clear_queue()
	var before: int = Recorder.commands.size()
	_key(KEY_1)
	_key(KEY_SPACE)
	assert_eq(World.queue.size(), 0)
	assert_eq(Recorder.commands.size(), before)


func test_sneak_key_works_at_once_after_the_freeze() -> void:
	WorldState.noah_frozen_until = WorldState.step + 40
	_key(KEY_CTRL)
	World.step()
	assert_false(WorldState.sneak, "застывший Ной команду не принял")
	while WorldState.noah_frozen():
		World.step()
	_key(KEY_CTRL)
	World.step()
	assert_true(WorldState.sneak, "первое же нажатие включает")
	_key(KEY_CTRL)
	_key(KEY_CTRL)
	World.step()
	assert_true(WorldState.sneak, "два нажатия за один шаг отменяют друг друга")


func test_turn_key_is_silent_under_the_journal() -> void:
	_fight()
	assert_true(Combat.is_active())
	for i: int in 200:
		if Combat.is_noah_turn():
			break
		World.step()
	assert_true(Combat.is_noah_turn())
	_scene._on_ticked()
	_view._play_i = _view._play.size()
	_view.motion.stop()
	_view._drawing.clear()
	_view._walk.clear()
	assert_false(_scene._playing(), "показ кончился")
	_key(KEY_J)
	assert_true(_hud.journal.visible)
	World.clear_queue()
	var before: int = Recorder.commands.size()
	_key(KEY_F)
	assert_eq(World.queue.size(), 0)
	assert_eq(Recorder.commands.size(), before)


func test_death_hint_uses_world_cells_in_a_fight() -> void:
	_fight()
	assert_true(Combat.is_active())
	assert_false(CombatGrid.same(), "клетка боя мельче клетки мира")
	var place: Vector2i = Vector2i(20, 20)
	_view._death_lines = {place: "здесь"}
	for spot: Vector2i in CombatGrid.spots(place):
		_view.hover_cell = spot
		assert_eq(_view.hovered_death(), "здесь")
	_view.hover_cell = place
	assert_ne(CombatGrid.world(place), place)
	assert_eq(_view.hovered_death(), "", "те же числа в клетках боя — другое место")


func test_hold_hint_is_written_once() -> void:
	var made: int = 0
	for id: String in Actions.actions:
		var a: Dictionary = Actions.actions[id]
		if str(a["kind"]) != "object" or not ActionKeys.irreversible(id):
			continue
		var c: Vector2i = Actions.object_cells[a["target"]]
		var saved: Array = a["requires"]
		a["requires"] = [] as Array[Dictionary]
		for d: Vector2i in WorldState.DIRS:
			if Grid.is_walkable(c + d):
				WorldState.noah_x = c.x + d.x
				WorldState.noah_y = c.y + d.y
				break
		_hud._refresh_buttons()
		a["requires"] = saved
		for b: Node in _hud.buttons_box.get_children():
			if not b.is_queued_for_deletion() and (b as Button).text.contains("0,6"):
				made += 1
				assert_eq((b as Button).text.count("0,6"), 1, (b as Button).text)
	assert_gt(made, 0, "кнопка с удержанием нашлась")


func test_wait_words_never_touch_the_key() -> void:
	var bar: Bar = Bar.new()
	add_child_autofree(bar)
	var note: Label = Label.new()
	var eye: Control = Control.new()
	bar.add_child(note)
	bar.add_child(eye)
	bar.setup(note, eye)
	bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bar.size = Vector2(1280, 720)
	var b: Button = bar.wait_button
	for words: String in ["Ждать до дела", "Ждать до утра", "Ждать до полудня", "Ждать до вечера", "Ждать до ночи", "Ждать до глубокой ночи"]:
		b.text = words
		b.add_theme_font_size_override("font_size", 15 if words.length() > 16 else 17)
		bar._layout()
		var end: float = b.get_theme_stylebox("normal").content_margin_left + b.get_theme_font("font").get_string_size(words,
				HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		var key: float = b.size.x + bar._wait_key.offset_right - bar._wait_key.get_minimum_size().x
		assert_gt(key - end, 4.0, words)
		assert_false(b.get_rect().intersects(bar._mode.get_rect()), words)
		assert_false(b.get_rect().intersects(bar._gear.get_rect()), words)


## После сна мир ушёл вперёд: фигура сразу на новом месте, а не едет от лежанки.
func test_people_do_not_slide_after_a_skip() -> void:
	var motion: Motion = Motion.new()
	autofree(motion.props)
	var actor: Node3D = Node3D.new()
	add_child_autofree(actor)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = CapsuleMesh.new()
	actor.add_child(body)
	actor.add_child(motion)
	var person: Dictionary = {"node": actor, "body": body}
	motion.mode = "sit"
	motion.weight = 1.0
	motion.initialized = true
	motion.home = Vector2(5.5, 5.5)
	motion.anchor = Transform3D(Basis.IDENTITY, Vector3(5.5, 0, 5.5))
	var npc: Dictionary = {"out": "", "path": [], "goto": [], "activity": "", "x": 20, "y": 5}
	actor.position = Vector3(20.5, 0, 5.5)
	motion.update(person, npc, {}, {}, Vector2.ZERO, 0.05)
	assert_almost_eq(actor.position.x, 20.5, 0.01, "далеко — сразу на месте")
	motion.mode = "sit"
	motion.weight = 1.0
	actor.position = Vector3(6.5, 0, 5.5)
	npc["x"] = 6
	motion.update(person, npc, {}, {}, Vector2.ZERO, 0.05)
	assert_lt(actor.position.x, 6.5, "рядом — обычный плавный переход")
