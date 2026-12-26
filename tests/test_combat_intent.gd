extends GutTest
## Бой слушается (#511): щелчок во время показа не пропадает, на щелчок есть ответ, ход кончается сам.
var screen: SubViewport
var camp: Node3D
var auto_end: bool


func before_each() -> void:
	auto_end = Settings.auto_end_turn
	TestKit.reset()
	Thoughts.clear()
	LoopManager.save()
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.own_world_3d = true
	add_child(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	screen.add_child(camp)
	Clock.running = false
	Combat.no_quiet = true
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	camp._on_ticked()
	var stage: WorldView = camp.view()
	for figure: PersonFigure in stage._drawing:
		if figure.drawing():
			figure._anim.advance(figure._anim.current_animation_length)
	stage._advance_play(.0)
	camp._sync_combat_playback()
	assert_false(stage.is_playing())
	await wait_process_frames(2)


func after_each() -> void:
	screen.free()
	Settings.auto_end_turn = auto_end
	Engine.time_scale = 1.0
	Clock.running = false
	LoopManager.booted = false
	Combat.no_quiet = false
	SessionLog.stop()
	Thoughts.clear()


func _click(cell: Vector2i) -> void:
	camp._click(camp._camera.unproject_position(CombatGrid.center(cell)), false, "body")


func _until_shown() -> void:
	for i: int in 900:
		await get_tree().process_frame
		if not camp._playing() and not camp._intent.waiting():
			return


func test_click_during_noahs_walk_is_carried_out_after_it() -> void:
	var here: Vector2i = CombatGrid.noah()
	_click(here + Vector2i.DOWN)
	assert_true(camp._playing(), "Ной идёт")
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN)
	_click(here + Vector2i.DOWN * 2)
	assert_true(camp._intent.waiting(), "щелчок запомнен")
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN, "мир пока прежний")
	await _until_shown()
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN * 2)
	assert_eq(camp._intent.note(), "", "дошёл — без отказа")
	assert_false(camp._intent.waiting())


func test_wound_on_screen_cancels_the_waiting_click() -> void:
	camp._intent.hold(CombatIntent.Kind.MOVE, CombatGrid.noah() + Vector2i.DOWN)
	camp._on_contact("g_cutter", "g_spear", "blood", Vector3.ZERO)
	assert_true(camp._intent.waiting(), "чужая рана не мешает")
	camp._on_contact("g_cutter", Combat.NOAH, "blood", Vector3.ZERO)
	assert_false(camp._intent.waiting())
	assert_ne(camp._intent.note(), "")


func test_space_ends_the_turn_after_noahs_own_step() -> void:
	var turn: int = int(WorldState.combat["turn"])
	_click(CombatGrid.noah() + Vector2i.DOWN)
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	camp._unhandled_input(space)
	assert_eq(camp._intent.kind, CombatIntent.Kind.END)
	assert_eq(int(WorldState.combat["turn"]), turn)
	await _until_shown()
	assert_true(WorldState.combat.is_empty() or int(WorldState.combat["turn"]) > turn or not Combat.is_noah_turn() or camp._playing())


func test_refused_click_says_why() -> void:
	var here: Vector2i = CombatGrid.noah()
	camp._step_to(here + Vector2i.DOWN * 5)
	assert_eq(CombatGrid.noah(), here)
	assert_ne(camp._intent.note(), "")
	camp._step_to(here + Vector2i.DOWN)
	assert_eq(camp._intent.note(), "", "дошёл — без слов")


func test_approach_walks_and_then_stabs() -> void:
	var c: Dictionary = WorldState.combat
	var here: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "g_cutter", here + Vector2i(-2, 1))
	c.units.g_cutter["dir"] = 4
	c.units.g_cutter["armor"] = "none"
	c.units.g_cutter["reacted"] = true
	Combat.show_serial += 1
	camp._on_ticked()
	await _until_shown()
	await wait_process_frames(2)
	assert_true(camp._approach("g_cutter"))
	assert_ne(CombatGrid.noah(), here, "подошёл")
	assert_false(bool(c["acted"]), "удар — когда дойдёт")
	await _until_shown()
	assert_true(bool(c["acted"]))
	assert_gt(int(c.units.g_cutter["wounds"]), 0)


func test_turn_ends_by_itself_only_when_nothing_is_left() -> void:
	var c: Dictionary = WorldState.combat
	Settings.auto_end_turn = true
	c["moves"] = 0
	camp._tick_auto_end(5.0, false)
	assert_true(Combat.is_noah_turn(), "действие ещё есть")
	c["acted"] = true
	camp._tick_auto_end(5.0, false)
	assert_true(Combat.is_noah_turn(), "есть чем заплатить — сам не кончится (#640)")
	c["noah_force"] = 0
	camp._tick_auto_end(0.5, true)
	camp._tick_auto_end(0.5, false)
	assert_true(Combat.is_noah_turn(), "идёт отсчёт")
	assert_true(camp._hud._end_left.visible)
	Settings.auto_end_turn = false
	camp._tick_auto_end(5.0, false)
	assert_false(camp._hud._end_left.visible)
	var turn: int = int(c["turn"])
	Settings.auto_end_turn = true
	camp._tick_auto_end(0.5, false)
	camp._tick_auto_end(1.0, false)
	assert_true(WorldState.combat.is_empty() or int(WorldState.combat["turn"]) != turn or not Combat.is_noah_turn() or camp._playing(), "ход кончился")


## Последний враг выбыл — бой кончается без кнопки, как только доиграл показ, и при выключенной настройке (#678).
func test_victory_ends_the_fight_by_itself() -> void:
	var c: Dictionary = WorldState.combat
	Settings.auto_end_turn = false
	camp._tick_auto_end(5.0, false)
	assert_true(Combat.is_noah_turn(), "враги ещё есть")
	for uid: String in Combat.unit_ids(c):
		if Combat.opponents(c, uid, Combat.NOAH):
			c["units"][uid]["out"] = "dead"
	camp._tick_auto_end(0.1, true)
	assert_true(is_same(WorldState.combat, c), "показ ещё идёт")
	watch_signals(Combat)
	camp._tick_auto_end(0.1, false)
	assert_signal_emitted_with_parameters(Combat, "combat_ended", ["win"])


## Время показа не меняется само: быстрее идёт только чужая драка на своей дорожке (#647).
func test_only_held_space_speeds_the_whole_show() -> void:
	var stage: WorldView = camp.view()
	assert_eq(camp._show_speed(false, false), 1.0)
	stage.motion.event = {"k": "hit", "who": "g_cutter", "target": "g_spear", "slow": false}
	assert_eq(camp._show_speed(true, false), 1.0)
	assert_eq(camp._show_speed(true, true), 1.0)
	stage.motion.event = {}


## Чужой ход: щелчок ждёт его конца и выполняется без ложного отказа.
func test_click_during_the_enemy_turn_waits_for_noahs() -> void:
	var c: Dictionary = WorldState.combat
	var here: Vector2i = CombatGrid.noah()
	for uid: String in Combat.unit_ids(c):
		if uid != "g_cutter":
			c.units[uid]["out"] = "gone"
	Combat.place_unit(c, "g_cutter", here + Vector2i(-3, -3))
	c.units.g_cutter["plan"] = {}
	c.units.g_cutter["seen"] = {}
	camp._submit("cend")
	# Показ как в игре: резчик прошёл клетку. Сам ли он решил идти, здесь не важно.
	if not camp._playing():
		var at: Vector2i = Combat.pos(WorldState.combat, "g_cutter")
		Combat.show_events.assign([{"k": "step", "who": "g_cutter", "cell": at, "dir": 0, "slow": false}])
		Combat.show_from = {"g_cutter": [at.x - 1, at.y, 0]}
		Combat.show_serial += 1
		camp.view()._start_play()
	assert_true(camp._playing(), "идёт показ")
	_click(here + Vector2i.DOWN)
	assert_true(camp._intent.waiting())
	for i: int in 900:
		await get_tree().process_frame
		if not Combat.is_noah_turn() and not camp._playing() and Combat.is_active():
			World.step()
		if not camp._intent.waiting() and not camp._playing():
			break
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN)
	assert_eq(camp._intent.note(), "")
