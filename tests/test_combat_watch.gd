extends GutTest
## Кто метит в Ноя, провожает его взглядом (#732): обойти смотрящего нельзя; зайти за спину можно тому, кто
## занят другим, сбит, выдохся или Ноя не видит. Прогноз — раны, сторона, удары вслед — равен тому, что будет.

const Forecast = preload("res://scenes/battle_forecast.gd")
const FIGHT: String = "test_fight_watch"
const HERE: Vector2i = Vector2i(9, 18)
const FOE: Vector2i = Vector2i(11, 18)
const BEHIND: Vector2i = Vector2i(12, 18)
const WEST: int = 4


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: String in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.no_quiet = false
	Grid.build()
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _unit(id: String, cell: Vector2i, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": [cell.x, cell.y], "dir": dir, "armor": "none",
			"wounds_max": 9, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


## Ной на HERE смотрит на восток; «g» через клетку, лицом к нему и метит в него. Шагов хватает обойти.
func _fight(more: Array = [], extra: Dictionary = {}, target: String = Combat.NOAH) -> Dictionary:
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	Combat.combats[FIGHT] = {"label": "", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": [_unit("g", FOE, WEST, extra)] + more, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	var c: Dictionary = WorldState.combat
	c["moves"] = 8
	c["units"]["g"]["plan"] = {"act": "strike", "target": target}
	c["units"]["g"]["reacted"] = true  # удары вслед — отдельной проверкой
	return c


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _go(cell: Vector2i) -> void:
	_do("cmove:%d,%d" % [cell.x, cell.y])


func _faces(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return CombatStrikes.side_of(Combat.pos(c, uid), Combat.unit_dir(c, uid), CombatGrid.noah(c)) == "front"


## Обойти врага g. Прогноз ран и стороны до щелчка — тот же, что на месте.
func _circle(c: Dictionary, words: String) -> int:
	var told: int = CombatStrikes.noah_blow(c, "g", BEHIND)
	var look: int = CombatWatch.facing(c, "g", BEHIND)
	_go(BEHIND)
	assert_eq(CombatGrid.noah(c), BEHIND, "дошёл: " + words)
	assert_eq(Combat.unit_dir(c, "g"), look, "куда смотрит: " + words)
	assert_eq(CombatStrikes.noah_blow(c, "g"), told, "раны: " + words)
	return told


func test_who_aims_at_noah_cannot_be_circled() -> void:
	var c: Dictionary = _fight()
	assert_eq(_circle(c, "метит в Ноя"), CombatOpen.wounds("light", "none", false))
	assert_true(_faces("g"), "повернулся за Ноем")


func test_front_plate_is_not_circled_either() -> void:
	var c: Dictionary = _fight([], {"armor": "plate", "armor_front": true})
	assert_eq(_circle(c, "латы спереди"), 0)


func test_who_aims_at_another_shows_his_back() -> void:
	var c: Dictionary = _fight([_unit("m", Vector2i(9, 20), 0, {"side": "ours", "kind": "human"})], {}, "m")
	assert_eq(_circle(c, "метит в другого"), CombatOpen.wounds("light", "none", true))


func test_who_is_held_by_another_does_not_turn() -> void:
	var c: Dictionary = _fight([_unit("m", Vector2i(10, 17), 0, {"side": "ours", "kind": "human"})])
	assert_true(CombatStrikes.busy(c, "g", Combat.NOAH))
	assert_eq(_circle(c, "занят рядом стоящим"), CombatOpen.wounds("light", "none", true))


func test_he_does_not_bare_his_back_to_a_spear() -> void:
	# Копейщик на две клетки: повернётся за Ноем — подставит ему спину. Сам он копейщика не достаёт.
	var c: Dictionary = _fight([_unit("m", Vector2i(9, 17), 0, {"side": "ours", "kind": "human", "reach": 2})])
	assert_false(CombatStrikes.busy(c, "g", Combat.NOAH))
	_go(BEHIND)
	var dir: int = Combat.unit_dir(c, "g")
	assert_eq(CombatStrikes.side_of(FOE, dir, Vector2i(9, 17)), "front", "к копью — лицом")


func test_knocked_down_open_or_spent_does_not_follow() -> void:
	for how: Dictionary in [{"down": 1}, {"open": "push"}, {"tired": 99}]:
		var c: Dictionary = _fight()
		(c["units"]["g"] as Dictionary).merge(how, true)
		assert_ne(CombatOpen.state(c, "g"), "", str(how))
		_go(BEHIND)
		assert_eq(CombatGrid.noah(c), BEHIND)
		assert_eq(Combat.unit_dir(c, "g"), WEST, str(how))
		after_each()
		before_each()


func test_a_blow_stopped_by_a_knife_still_leaves_him_watching() -> void:
	var c: Dictionary = _fight()
	c["units"]["g"]["lost"] = 1
	_circle(c, "бросок сбил удар")
	assert_true(_faces("g"))


func test_smoke_hides_the_way_around() -> void:
	var c: Dictionary = _fight()
	c["units"]["g"]["blinded"] = true
	_go(BEHIND)
	assert_eq(Combat.unit_dir(c, "g"), WEST, "потерял Ноя — не повернулся")


func test_unseen_noah_is_not_followed_until_he_steps_into_sight() -> void:
	# «g» спиной к Ною: метит в него по памяти, но пока не видит. Далёкий «far» не даёт бою кончиться.
	var c: Dictionary = _fight([_unit("far", Vector2i(9, 25), 6, {"reacted": true})])
	c["units"]["g"]["dir"] = 0
	_go(Vector2i(10, 18))
	assert_eq(Combat.unit_dir(c, "g"), 0, "со спины не заметил")
	# Обходит в поле зрения: дальше его провожают.
	assert_eq(_look_after(c, Vector2i(13, 18)), Combat.unit_dir(c, "g"))


func _look_after(c: Dictionary, cell: Vector2i) -> int:
	var told: int = CombatWatch.facing(c, "g", cell)
	_go(cell)
	assert_eq(CombatGrid.noah(c), cell)
	return told


func test_every_reachable_cell_is_told_right() -> void:
	# Прогноз стороны и ран — по всей области хода, а не для двух удобных клеток.
	for cell: Vector2i in [Vector2i(10, 17), Vector2i(10, 19), Vector2i(11, 17), Vector2i(11, 19), Vector2i(12, 17), Vector2i(12, 19), BEHIND]:
		var c: Dictionary = _fight([_unit("far", Vector2i(16, 24), WEST)])
		var told: int = CombatStrikes.noah_blow(c, "g", cell)
		assert_eq(_look_after(c, cell), Combat.unit_dir(c, "g"), str(cell))
		assert_eq(CombatStrikes.noah_blow(c, "g"), told, str(cell))
		after_each()
		before_each()


func test_forecast_knows_the_blow_that_follows_around() -> void:
	# С боковой клетки смотрящий на запад Ноя не видит. Теперь он успел повернуться — и ударит уходящего.
	var path: Array[Vector2i] = [Vector2i(10, 16), Vector2i(11, 17), Vector2i(12, 16)]
	var c: Dictionary = _fight()
	c["units"]["g"]["reacted"] = false
	assert_false(CombatStrikes.threatens(c, "g", Combat.NOAH, path[1]), "пока смотрит на запад — не достанет")
	Head.reactions_seen[CombatMemory.weapon_kind(c, "g")] = 1
	assert_eq(Forecast.movement(path)["risks"], {FOE: path[1]}, "удар вслед предсказан")
	_go(path[0])
	_go(path[1])
	assert_false(CombatDodge.is_asking())
	_go(path[2])
	assert_true(CombatDodge.is_asking() or WorldState.noah_wounds > 0, "и он был")


func test_following_does_not_spoil_the_undo() -> void:
	var c: Dictionary = _fight()
	var before: Dictionary = WorldState.snapshot()
	_go(Vector2i(10, 19))
	assert_ne(Combat.unit_dir(c, "g"), WEST, "повернулся")
	assert_true(CombatUndo.can_undo(), "взгляд вслед — не ответ врага")
	assert_true(CombatUndo.undo())
	assert_eq(CombatGrid.noah(), HERE)
	assert_eq(Combat.unit_dir(WorldState.combat, "g"), WEST, "и взгляд вернулся")
	assert_eq(WorldState.snapshot()["combat"]["units"], before["combat"]["units"])


func test_sectors_around_a_watcher_are_all_the_same() -> void:
	var c: Dictionary = _fight()
	for d: Vector2i in WorldState.DIRS:
		if FOE + d != HERE:
			assert_eq(CombatStrikes.noah_blow(c, "g", FOE + d), CombatOpen.wounds("light", "none", false), str(d))
