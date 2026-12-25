extends GutTest
## Отмена шага в бою (#648): место, шаги и взгляд — как до хода, а бой, память Ноя и запись жизни не
## отличают отменённый ход от несделанного. Каждая причина запрета — своим тестом.

const FIGHT: String = "test_fight"
const HERE: Vector2i = Vector2i(9, 18)


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	Combat.no_quiet = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.no_quiet = false
	Grid.build()  # кусты и стены тестов — только здесь
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _goblin(id: String, cell: Vector2i, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": [cell.x, cell.y], "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


## Бой на метровых клетках: Ной ходит первым. Планы врагов сняты, чтобы они могли обернуться на шум.
func _fight(units: Array, dir: int = 0) -> Dictionary:
	WorldState.combat = {}
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = dir
	WorldState.noah_heading = dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary], "subdivision": 1}
	Combat.start(FIGHT)
	assert_true(Combat.is_noah_turn())
	return WorldState.combat


## Враг далеко впереди, лицом от Ноя: Ной его видит, а он Ноя — нет.
func _calm() -> Dictionary:
	return _fight([_goblin("g", Vector2i(15, 18), 0)])


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _go(dx: int, dy: int = 0) -> void:
	var at: Vector2i = CombatGrid.noah() + Vector2i(dx, dy)
	_do("cmove:%d,%d" % [at.x, at.y])


## Всё, чем отменённый ход мог бы отличаться от несделанного.
func _all() -> Dictionary:
	return {"fight": Combat.fingerprint(), "world": WorldState.fingerprint(), "state": WorldState.snapshot(),
			"head": Head.to_dict(), "record": Recorder.to_dict()}


func _assert_closed(why: String) -> void:
	assert_false(CombatUndo.can_undo(), "отменить нельзя")
	assert_eq(CombatUndo.reason(), why)
	var was: Dictionary = _all()
	assert_false(CombatUndo.undo())
	assert_eq_deep(_all(), was)


# --- отмена -------------------------------------------------------------------

func test_undo_returns_place_steps_and_gaze() -> void:
	_calm()
	_do("look:1")
	var fight: Dictionary = WorldState.combat
	var was: Dictionary = _all()
	assert_false(CombatUndo.can_undo(), "ещё не сходил")
	assert_eq(CombatUndo.reason(), "")
	_go(1, 1)
	assert_ne(Combat.fingerprint(), was["fight"])
	assert_true(CombatUndo.can_undo())
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)
	assert_eq(CombatGrid.noah(), HERE)
	assert_eq(WorldState.noah_dir, 1, "взгляд прежний")
	assert_eq(WorldState.noah_heading, 0, "и тело")
	assert_true(is_same(WorldState.combat, fight), "интерфейс узнаёт бой по ссылке")
	assert_false(CombatUndo.can_undo(), "второй раз отменять нечего")


func test_undo_takes_back_the_whole_walk_of_the_turn() -> void:
	_calm()
	var was: Dictionary = _all()
	_go(1)
	_do("look:1")
	_do("sneak:on")
	_go(0, 1)
	_do("cface:0")
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_a_walk_there_and_back_still_gives_the_steps_back() -> void:
	_calm()
	var was: Dictionary = _all()
	_go(1)
	_go(-1)
	assert_eq(CombatGrid.noah(), HERE)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_a_step_that_did_not_happen_is_nothing_to_undo() -> void:
	_calm()
	_go(30)
	assert_false(CombatUndo.can_undo())
	assert_eq(CombatUndo.reason(), "")


func test_undone_turn_is_not_in_the_replay() -> void:
	_calm()
	_go(0, 1)
	_do("cend")
	TestKit.steps(40)
	var honest: Dictionary = _all()
	before_each()
	_calm()
	_go(1)
	_go(0, -1)
	assert_true(CombatUndo.undo())
	_go(0, 1)
	_do("cend")
	TestKit.steps(40)
	assert_eq_deep(_all(), honest)
	for entry: Array in Recorder.commands:
		assert_false(str(entry[2]) == "cmove:10,18", "отменённого шага в записи нет")


func test_undo_returns_noah_into_hiding() -> void:
	var c: Dictionary = _calm()
	WorldState.hidden = true
	c["ambush"] = true
	var was: Dictionary = _all()
	_go(1)
	assert_false(WorldState.hidden)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


## Страховка: шаг задел в мире то, о чём отмена не знает, — мир возвращается из снимка целиком.
func test_undo_returns_the_whole_world() -> void:
	var c: Dictionary = _calm()
	var was: Dictionary = _all()
	_go(1)
	WorldState.flags["something_new"] = true
	WorldState.counters["something_new"] = 3
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)
	assert_true(is_same(WorldState.combat, c))
	_go(1)
	assert_true(CombatUndo.can_undo(), "и бой идёт дальше")


func test_the_next_turn_has_nothing_to_undo() -> void:
	var c: Dictionary = _calm()
	_go(0, 1)
	_do("cend")
	for i: int in range(60):
		if Combat.is_noah_turn():
			break
		World.step()
	assert_true(Combat.is_noah_turn())
	assert_eq(int(c["turn"]), 2)
	assert_false(CombatUndo.can_undo())
	assert_eq(CombatUndo.reason(), "")


func test_a_loaded_game_has_nothing_to_undo() -> void:
	_calm()
	_go(1)
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	assert_false(CombatUndo.can_undo())
	var was: Dictionary = _all()
	_go(1)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_passive_noah_keeps_no_snapshots() -> void:
	_calm()
	RunState.simulating = true
	Combat.command("cmove", "10,18", WorldState.step)
	RunState.simulating = false
	assert_false(CombatUndo.can_undo())


# --- Ной увидел новое -----------------------------------------------------------

func test_a_new_fighter_closes_the_undo() -> void:
	_fight([_goblin("g", Vector2i(15, 18), 0), _goblin("back", Vector2i(3, 18), 4)])
	assert_false(Combat.noah_sees("back"))
	_go(1)
	assert_true(CombatUndo.can_undo())
	_go(-1)
	assert_true(Combat.noah_sees("back"))
	_assert_closed(CombatUndo.SAW)


func test_looking_around_after_the_step_closes_it_too() -> void:
	_fight([_goblin("g", Vector2i(15, 18), 0), _goblin("side", Vector2i(10, 12), 6)])
	_go(1)
	assert_false(Combat.noah_sees("side"))
	assert_true(CombatUndo.can_undo())
	_do("look:6")
	assert_true(Combat.noah_sees("side"))
	_assert_closed(CombatUndo.SAW)


func test_a_fighter_seen_this_turn_is_not_new() -> void:
	_fight([_goblin("g", Vector2i(15, 18), 0), _goblin("side", Vector2i(9, 13), 6)])
	_do("look:6")
	assert_true(Combat.noah_sees("side"))
	_do("look:0")
	assert_false(Combat.noah_sees("side"))
	_go(0, -1)
	assert_true(Combat.noah_sees("side"))
	assert_true(CombatUndo.can_undo(), "видел его до шага")


func test_a_new_thing_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	c["knives"].append([6, 18])
	_go(1)
	assert_true(CombatUndo.can_undo())
	_go(-1)
	_assert_closed(CombatUndo.SAW)
	_go(1)
	_go(-1)
	assert_true(CombatUndo.can_undo(), "второй раз этот нож не новый")


func test_a_new_thing_of_the_camp_closes_the_undo() -> void:
	_calm()
	WorldState.ground.append([6, 18, "stone"])
	_go(-1)
	_assert_closed(CombatUndo.SAW)


func test_a_new_trace_closes_the_undo() -> void:
	_calm()
	Responses.record("wounded", {"who": "noah", "cell": "6,18"})
	assert_false(WorldTraces.current().is_empty())
	_go(-1)
	_assert_closed(CombatUndo.SAW)


func test_a_new_body_closes_the_undo() -> void:
	_calm()
	FallenState.of().bodies.append({"battle": "old", "uid": "x", "npc": "", "x": 6, "y": 18, "dir": 0, "knives": []})
	_go(-1)
	_assert_closed(CombatUndo.SAW)


func test_a_bush_checked_for_an_old_enemy_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	Grid._bushes[Vector2i(9, 14)] = true
	Head.bush_memory[FIGHT + ":g"] = {"battle": FIGHT, "uid": "g", "x": 9, "y": 14, "dir": 0, "life": Head.total_lives - 1,
			"kind": "goblin", "ai": "melee", "grid": CombatGrid.kind(c)}
	assert_false(Combat.noah_sees_cell(c, Vector2i(9, 14)))
	_go(0, -1)
	assert_eq(int(Head.bush_memory[FIGHT + ":g"]["life"]), Head.total_lives, "проверил: никого")
	_assert_closed(CombatUndo.SAW)


# --- его заметили, враг среагировал -----------------------------------------------

func test_being_noticed_closes_the_undo() -> void:
	var c: Dictionary = _fight([_goblin("g", Vector2i(15, 16), 2)])
	c["units"]["g"]["dir"] = 2  # смотрит вниз, мимо Ноя; занят, на шаги не обернётся
	c["units"]["g"]["plan"] = {"way": "move", "target": Combat.NOAH, "cell": [15, 17]}
	assert_true(Combat.noah_sees("g"))
	_go(1)
	assert_false(Combat.sees(c, "g", Combat.NOAH))
	assert_true(CombatUndo.can_undo())
	_go(2)
	assert_true(Combat.sees(c, "g", Combat.NOAH), "вошёл в его конус")
	_assert_closed(CombatUndo.NOTICED)


func test_an_enemy_who_already_watched_noah_does_not_close_it() -> void:
	_fight([_goblin("g", Vector2i(15, 18), 4)])
	assert_true(Combat.sees(WorldState.combat, "g", Combat.NOAH))
	var was: Dictionary = _all()
	_go(0, 1)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_a_blow_closes_the_undo() -> void:
	var c: Dictionary = _fight([_goblin("g", HERE + Vector2i(1, 0), 4)])
	_go(-2)
	assert_true(bool(c["units"]["g"]["reacted"]), "ударил вслед")
	World.submit("cdodge:no")
	World.step()
	_assert_closed(CombatUndo.REACTED)


func test_an_enemy_who_turned_to_the_steps_closes_the_undo() -> void:
	var c: Dictionary = _fight([_goblin("g", Vector2i(12, 18), 0)])
	c["units"]["g"]["plan"] = {}
	_go(1)
	assert_eq(int(c["units"]["g"]["dir"]), 4, "обернулся на шаги")
	_assert_closed(CombatUndo.REACTED)


func test_a_chase_closes_the_undo() -> void:
	var c: Dictionary = _fight([_goblin("g", Vector2i(15, 18), 4)])
	c["zone"] = "forest_edge"  # Ной уже за краем этого места
	assert_true(Combat.noah_outside(c))
	_go(0, 1)
	assert_eq(int(c["chase"]), 1)
	_assert_closed(CombatUndo.REACTED)


# --- масло, дым, огонь, шорох ---------------------------------------------------------

func test_oil_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	c["oil"].append([10, 18])
	_go(1)
	_assert_closed(CombatUndo.GROUND)


func test_smoke_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	c["smoke"].append([10, 18, 9])
	_go(1)
	_assert_closed(CombatUndo.GROUND)


func test_fire_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	c["embers"] = [[10, 18, 9]]
	_go(1)
	assert_gt(WorldState.noah_wounds, 0)
	_assert_closed(CombatUndo.GROUND)


func test_a_rustling_bush_closes_the_undo() -> void:
	_calm()
	Grid._bushes[Vector2i(10, 18)] = true
	_go(1)
	_assert_closed(CombatUndo.NOISE)


func test_sneaking_through_a_bush_does_not() -> void:
	_calm()
	Grid._bushes[Vector2i(10, 18)] = true
	_do("sneak:on")
	var was: Dictionary = _all()
	_go(1)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


# --- траты ------------------------------------------------------------------------------

func test_a_picked_knife_closes_the_undo() -> void:
	var c: Dictionary = _calm()
	c["knives"].append([11, 18])
	_go(1)
	assert_true(CombatUndo.can_undo())
	_do("cpick:11,18")
	assert_eq(int(WorldState.items["knives"]), 5)
	_assert_closed(CombatUndo.SPENT)


func test_a_stab_closes_the_undo_and_later_steps_return_to_it() -> void:
	_fight([_goblin("g", Vector2i(12, 18), 0, {"wounds_max": 9})])
	_do("sneak:on")
	_go(2)
	assert_true(CombatUndo.can_undo())
	_do("cstab:g")
	_assert_closed(CombatUndo.SPENT)
	var was: Dictionary = _all()
	_go(0, 1)
	if CombatUndo.can_undo():
		assert_true(CombatUndo.undo())
		assert_eq_deep(_all(), was)
	assert_true(bool(WorldState.combat["acted"]), "удар остался")


func test_a_throw_closes_the_undo() -> void:
	_fight([_goblin("g", Vector2i(13, 18), 0, {"wounds_max": 9})])
	_do("sneak:on")
	_go(1)
	assert_true(CombatUndo.can_undo())
	_do("cthrow:g,body,hit")
	assert_eq(int(WorldState.items["knives"]), 3)
	_assert_closed(CombatUndo.SPENT)


func test_a_dash_closes_the_undo_but_not_its_steps() -> void:
	_calm()
	_go(1)
	_do("cdash")
	_assert_closed(CombatUndo.SPENT)
	var was: Dictionary = _all()
	_go(0, 1)
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_a_refused_order_spends_nothing() -> void:
	_calm()
	var was: Dictionary = _all()
	_go(1)
	_do("cstab:g")
	_do("cpick:3,3")
	assert_true(CombatUndo.undo())
	assert_eq_deep(_all(), was)


func test_another_order_between_the_steps_closes_the_undo() -> void:
	_calm()
	_go(1)
	Recorder.record(WorldState.step, "action:b:link")
	assert_false(CombatUndo.can_undo(), "чужую команду из записи не выбросить")


# --- настоящий бой ------------------------------------------------------------------------

func _ravine() -> void:
	before_each()
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	Combat.start("goblin_ravine")


func _wait_for_noah() -> void:
	for k: int in range(80):
		if Combat.is_noah_turn() or not Combat.is_active():
			return
		if Combat.is_grab():
			_do("cgrab:free")
		else:
			World.step()


## Сетка 0,75 м, живые враги, кусты и стены: куда бы Ной ни сходил, отмена возвращает всё как было, а нет её —
## причина названа. Второй ход — после ответа врагов: у них уже есть раны, память и усталость.
func test_every_step_of_a_real_fight_leaves_no_trace() -> void:
	var undone: int = 0
	var closed: Dictionary = {}
	for turn: int in range(2):
		var i: int = 0
		var fresh: bool = false
		var cells: Array = []
		while true:
			if not fresh:  # отменённые шаги — с одного и того же места; закрылась — бой заново
				_ravine()
				if turn == 1:
					_do("cend")
					_wait_for_noah()
				_do("sneak:on" if i % 2 == 0 else "sneak:off")
				cells = CombatNoah.noah_reach().keys()
				cells.sort()
				fresh = true
			if i >= cells.size():
				break
			var was: Dictionary = _all()
			_do("cmove:%d,%d" % [cells[i].x, cells[i].y])
			i += 1
			if CombatUndo.can_undo():
				assert_true(CombatUndo.undo())
				if _all() != was:
					assert_eq_deep(_all(), was)
				undone += 1
				continue
			fresh = false
			if Combat.is_noah_turn():
				assert_true(CombatUndo.REASONS.has(CombatUndo.reason()), CombatUndo.reason())
				closed[CombatUndo.reason()] = int(closed.get(CombatUndo.reason(), 0)) + 1
	gut.p("отменено %d, закрылось: %s" % [undone, closed])
	assert_gt(undone, 10)
	assert_gt(closed.size(), 0)


# --- кнопка и клавиша -------------------------------------------------------------------------

func _key(screen: SubViewport, code: Key, ctrl: bool = false) -> void:
	for pressed: bool in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = code
		key.ctrl_pressed = ctrl
		key.pressed = pressed
		screen.push_input(key, true)


func test_the_button_and_ctrl_z() -> void:
	_ravine()
	WorldState.combat = {}
	LoopManager.save()
	var screen: SubViewport = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	add_child(screen)
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	screen.add_child(camp)
	Clock.running = false
	Combat.no_quiet = true
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	Combat.start("goblin_ravine")
	_do("sneak:on")  # тихо: враг не обернётся
	await wait_process_frames(3)
	var hud: Hud = camp.get("_hud")
	var view: WorldView = camp.call("view")
	for figure: PersonFigure in view._drawing:  # вступление: лучник достаёт лук
		if figure.drawing():
			figure._anim.advance(figure._anim.current_animation_length)
	view._advance_play(0.0)
	camp.call("_sync_combat_playback")
	assert_false(view.is_playing())
	var button: Button = hud.undo_btn
	assert_true(button.is_visible_in_tree())
	assert_true(button.disabled, "ещё не ходил")
	assert_not_null(button.icon)
	assert_eq(button.tooltip_text, "Отменить шаг · Ctrl+Z")
	for other: Button in [hud.end_turn_btn, hud.throw_btn, hud.precise_btn()]:
		assert_false(button.get_global_rect().intersects(other.get_global_rect()), "кнопки не накладываются")
	assert_true(Rect2(Vector2.ZERO, screen.size).encloses(button.get_global_rect()))
	var home: Vector2i = CombatGrid.noah()
	var near: Array = CombatNoah.noah_reach().keys().filter(func(at: Vector2i) -> bool:
		return Rules.dist(at, home) == 1 and Rules.in_zone(CombatGrid.world(at), str(WorldState.combat["zone"])))
	near.sort()
	var to: Vector2i = near[0]
	var order: String = "cmove:%d,%d" % [to.x, to.y]

	camp.call("_submit", order)
	assert_eq(CombatGrid.noah(), to)
	assert_true(view.walking_in_combat())
	assert_false(button.disabled, "можно отменить сразу, пока Ной ещё идёт")
	watch_signals(hud)
	button.pressed.emit()
	assert_signal_emitted(hud, "undone")
	assert_eq(CombatGrid.noah(), home)
	assert_true(button.disabled)
	await wait_process_frames(2)
	assert_false(view.is_playing(), "показ шага оборван")
	assert_almost_eq(view.noah.position, CombatGrid.center(home), Vector3.ONE * 0.01)

	camp.call("_submit", order)
	var record: int = Recorder.commands.size()
	_key(screen, KEY_CTRL, true)
	assert_false(WorldState.sneak, "Ctrl — красться")
	_key(screen, KEY_Z, true)
	assert_eq(CombatGrid.noah(), home, "Ctrl+Z")
	assert_true(WorldState.sneak, "и прежний шаг")
	assert_lt(Recorder.commands.size(), record)

	_key(screen, KEY_CTRL, true)
	_key(screen, KEY_Z, true)
	assert_true(WorldState.sneak, "отменять нечего — Ctrl+Z ничего не меняет")

	camp.call("_submit", order)
	camp.call("_submit", "cdash")
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Отменить шаг · Ctrl+Z\n" + str(CombatUndo.REASONS[CombatUndo.SPENT]))
	_key(screen, KEY_Z, true)
	assert_eq(CombatGrid.noah(), to)
	screen.free()
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	Thoughts.clear()
