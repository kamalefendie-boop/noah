extends GutTest
## Уворот (#641): удар по Ною ждёт ответа. Цены, отказы, открытый бьющий, чужое тело под замахом, повтор и загрузка.
const FIGHT: String = "test_fight_dodge"
const EAST: int = 0
const WEST: int = 4
const HERE: Vector2i = Vector2i(9, 18)
var c: Dictionary


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func _foe(id: String, cell: Array, extra: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"id": id, "name": id, "kind": "goblin", "wounds_max": 3, "armor": "none", "ai": "melee",
			"cause": "goblin_arrow", "side": "enemy", "cell": cell, "dir": WEST}
	out.merge(extra, true)
	return out


## Ной лицом на восток, враг g рядом с востока; удар идёт в чужой ход.
func _fight(extra: Dictionary = {}, more: Array = []) -> void:
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": [_foe("g", [10, 18], extra)] + more, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	c["noah_force"] = CombatForce.FULL
	assert_true(Combat.is_noah_turn())


func _blow(uid: String = "g") -> void:
	c["phase"] = "others"
	c["qi"] = (c["queue"] as Array).size()
	CombatStrikes.strike(c, uid, Combat.NOAH)


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _free() -> Vector2i:
	return CombatDodge.cells(c, CombatDodge.striker())[0]


# --- ответ ------------------------------------------------------------------------

func test_the_blow_waits_and_a_paid_step_saves() -> void:
	_fight()
	_blow()
	assert_true(CombatDodge.is_asking())
	assert_true(Combat.waits_for_noah())
	assert_eq(WorldState.noah_wounds, 0, "ещё не ударили")
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_eq(CombatGrid.noah(c), to)
	assert_eq(WorldState.noah_wounds, 0)
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["dodge_new"], "незнакомый — дороже")
	assert_eq(CombatOpen.state(c, "g"), "", "и врага не открывает")
	assert_eq(WorldState.noah_heading, Rules.dir_towards(to, Vector2i(10, 18)), "лицом к врагу")


## Знаки до ответа (#732): уйдёт последними силами — откроется; примет удар — умрёт.
func test_the_last_dodge_and_the_deadly_blow_are_told() -> void:
	_fight()
	_blow()
	assert_false(CombatDodge.drains(c, "g"))
	assert_false(CombatDodge.kills(c, "g"), "целый Ной обычный удар переживёт")
	c["noah_force"] = CombatForce.N["dodge_new"]
	assert_true(CombatDodge.drains(c, "g"))
	WorldState.noah_wounds = Combat.WOUND_HALVES
	assert_true(CombatDodge.kills(c, "g"), "раненый — нет")
	WorldState.noah_wounds = 0
	c["units"]["g"]["damage"] = 2
	assert_true(CombatDodge.kills(c, "g"), "очень сильный убивает с одного удара")
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_eq(CombatOpen.state(c, Combat.NOAH), "spent", "так и вышло")


func test_refusing_takes_the_blow_for_free() -> void:
	_fight()
	_blow()
	_do("cdodge:no")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES)
	assert_eq(CombatForce.left(c), CombatForce.FULL)
	assert_eq(CombatGrid.noah(c), HERE)


func test_a_known_blow_is_cheaper_and_opens_the_striker() -> void:
	_fight()
	CombatDodge.learn(c, "g", true)
	_blow()
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["dodge_known"])
	assert_eq(CombatOpen.state(c, "g"), "missed")
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "открыт — две раны")


func test_a_blow_once_seen_is_known_in_the_next_life() -> void:
	_fight()
	assert_false(CombatDodge.known(c, "g"))
	_blow()
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_false(CombatDodge.known(c, "g"), "увидел, но цел — в этой жизни ещё не знает")
	Head.total_lives += 1
	Head.combat_memory = CombatSchema.memory(JSON.parse_string(JSON.stringify(Head.combat_memory)))
	WorldState.combat = {}
	WorldState.noah_wounds = 0
	_fight()
	assert_true(CombatDodge.known(c, "g"))
	assert_eq(CombatDodge.cost(c, "g"), CombatForce.N["dodge_known"])
	c["units"]["g"]["weapon"] = "heavy"
	assert_false(CombatDodge.known(c, "g"), "другим оружием — заново")


func test_a_wound_teaches_at_once_and_for_every_fight() -> void:
	_fight()
	_blow()
	_do("cdodge:no")
	assert_true(CombatDodge.known(c, "g"), "ранил — запомнил")
	c["id"] = "another_fight"
	assert_true(CombatDodge.known(c, "g"), "и в другом бою")
	CombatDodge.learn(c, "g")
	assert_true(CombatDodge.known(c, "g"), "увидел снова — не забыл")


func test_the_guarded_first_fight_teaches_no_blows() -> void:
	_fight()
	c["noah_guard"] = "g"
	CombatDodge.learn(c, "g", true)
	assert_false(CombatDodge.known(c, "g"))


func test_a_wrong_cell_keeps_the_question() -> void:
	_fight()
	_blow()
	for bad: String in ["cdodge:10,18", "cdodge:30,30", "cdodge:", "cmove:8,18", "cend"]:
		_do(bad)
		assert_true(CombatDodge.is_asking(), bad)
	assert_eq(CombatForce.left(c), CombatForce.FULL)


# --- когда не спрашивают ------------------------------------------------------------

func test_no_question_when_there_is_no_way_out() -> void:
	var reasons: Dictionary[String, Callable] = {
		"сил нет": func() -> void: c["noah_force"] = CombatForce.N["dodge_new"] - 1,
		"в спину": func() -> void:
			WorldState.noah_heading = WEST
			WorldState.noah_dir = WEST,
		"держат": func() -> void: c["held"] = {"by": "g"},
		"стрела": func() -> void: c["units"]["g"]["ai"] = "ranged",
		"не видит": func() -> void: WorldState.noah_dir = WEST,
	}
	for why: String in reasons:
		TestKit.reset()
		_fight()
		assert_true(CombatDodge.asks(c, "g"), "сперва можно")
		reasons[why].call()
		assert_false(CombatDodge.asks(c, "g"), why)
		_blow()
		assert_false(CombatDodge.is_asking(), why)
		assert_gt(WorldState.noah_wounds, 0, "%s — удар сразу" % why)


func test_no_question_when_every_cell_is_taken() -> void:
	var ring: Array = []
	for d: Vector2i in WorldState.DIRS:
		if d != Vector2i.RIGHT:
			ring.append(_foe("r%d" % ring.size(), [HERE.x + d.x, HERE.y + d.y]))
	_fight({}, ring)
	assert_eq(CombatDodge.cells(c, "g").size(), 0)
	assert_false(CombatDodge.asks(c, "g"))


func test_oil_and_embers_are_not_offered() -> void:
	_fight()
	var before: Array[Vector2i] = CombatDodge.cells(c, "g")
	c["oil"] = [[before[0].x, before[0].y]]
	c["embers"] = [[before[1].x, before[1].y, 9]]
	assert_eq(CombatDodge.cells(c, "g"), before.slice(2))


# --- тяжёлый замах ----------------------------------------------------------------------

func test_a_heavy_swing_goes_on_and_hits_those_who_stayed() -> void:
	_fight({"weapon": "heavy"}, [_foe("near", [9, 17], {"dir": WEST}), _foe("far", [8, 17])])
	assert_eq(CombatDodge.swing(c, "g").size(), 3)
	assert_false(CombatDodge.cells(c, "g").has(Vector2i(9, 19)), "из-под замаха, а не вдоль него")
	_blow()
	_do("cdodge:8,18")
	assert_eq(CombatGrid.noah(c), Vector2i(8, 18))
	assert_gt(int(c["units"]["near"]["wounds"]), 0, "замах достался своему")
	assert_eq(int(c["units"]["far"]["wounds"]), 0)
	assert_eq(str(c["units"]["near"]["hurt_by"]), "", "своего за это не бьют")


func test_a_light_blow_hits_nobody_else() -> void:
	_fight({}, [_foe("near", [9, 17])])
	assert_eq(CombatDodge.swing(c, "g"), [HERE] as Array[Vector2i])


# --- удар вслед ---------------------------------------------------------------------------

func test_a_parting_blow_asks_too_and_the_turn_goes_on() -> void:
	_fight()
	c["units"]["g"]["seen"][Combat.NOAH] = [HERE.x, HERE.y]
	CombatDodge.learn(c, "g", true)
	_do("cmove:7,18")
	assert_true(CombatDodge.is_asking(), "бьёт вслед")
	assert_true(bool(CombatSchema.combat(c)["blow"]["parting"]), "переживает сохранение")
	assert_eq(CombatGrid.noah(c), HERE, "с места ещё не сошёл")
	var moves: int = int(c["moves"])
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_true(Combat.is_noah_turn(), "ход Ноя продолжается")
	assert_eq(int(c["moves"]), moves, "уворот — не шаг хода")
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["dodge_known"], "цена та же")
	assert_eq(CombatOpen.state(c, "g"), "", "но врага не открывает")
	assert_false(CombatUndo.can_undo())


# --- запись -----------------------------------------------------------------------------------

func test_the_question_survives_a_save_and_the_answer_is_recorded() -> void:
	_fight()
	_blow()
	assert_true(LoopManager.save())
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_true(LoopManager.load_save_data(data))
	assert_true(CombatDodge.is_asking(), "загрузка возвращает к вопросу")
	c = WorldState.combat
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	assert_eq(str(Recorder.commands[-1][2]), "cdodge:%d,%d" % [to.x, to.y])
	assert_false(c.has("blow"))


## Записи движения увороту не положено, пока автор её не подобрал (#669): Ной переходит на клетку, а враг бьёт.
func test_on_screen_noah_leaves_without_a_clip() -> void:
	_fight()
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	view._drawing.clear()
	view.refresh()
	for i: int in 3:
		view._process(0.05)
	_blow()
	var to: Vector2i = _free()
	_do("cdodge:%d,%d" % [to.x, to.y])
	view.refresh()
	assert_true(view.is_playing())
	assert_ne(view.dodging(), Vector3.ZERO)
	var clips: Array[String] = []
	var struck: bool = false
	for i: int in 80:
		view._process(0.05)
		struck = struck or WorldView.Motion.acting((view._units["g"]["figure"] as PersonFigure)._anim)
		if WorldView.Motion.acting(view.figure._noah_anim):
			clips.append(view.figure._noah_anim.current_animation)
	assert_eq(clips, [] as Array[String])
	assert_true(struck, "враг бьёт как бил")
	assert_almost_eq(view.noah.position.x, CombatGrid.center(to).x, 0.05)
	assert_almost_eq(view.noah.position.z, CombatGrid.center(to).z, 0.05)
