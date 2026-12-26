extends GutTest
## Ной в конце хода сам встаёт лицом к врагам, победа не ждёт кнопки, четыре бага боя (#678).
const FIGHT: String = "test_stance"
const HERE: Vector2i = Vector2i(9, 18)
const EAST: int = 0
const WEST: int = 4
var c: Dictionary


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Combat.no_quiet = false
	Combat.combats.erase(FIGHT)
	TestKit.reset()


func _foe(id: String, cell: Vector2i, extra: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"id": id, "name": id, "kind": "goblin", "wounds_max": 5, "armor": "none", "ai": "melee",
			"cause": "goblin_arrow", "side": "enemy", "cell": [cell.x, cell.y], "dir": WEST}
	out.merge(extra, true)
	return out


func _fight(units: Array, heading: int = EAST) -> void:
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = heading
	WorldState.noah_heading = heading
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": units, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	c["noah_force"] = CombatForce.FULL
	for u: Dictionary in units:
		(c["units"][u["id"]]["seen"] as Dictionary)[Combat.NOAH] = [HERE.x, HERE.y]
		c["units"][u["id"]]["plan"] = {"way": "strike", "target": Combat.NOAH, "cell": [0, 0]}


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _act(uid: String, way: String = "strike") -> void:
	CombatOpen.clear(c, uid)
	c["units"][uid]["reacted"] = false
	c["units"][uid]["plan"] = {"way": way, "target": Combat.NOAH, "cell": [0, 0]}
	Combat.actor = uid
	CombatAI.act(c, uid)
	Combat.actor = ""


# --- стойка ---------------------------------------------------------------------

func test_noah_turns_to_the_one_behind() -> void:
	_fight([_foe("g", Vector2i(6, 18), {"dir": EAST})])
	assert_eq(CombatStrikes.side_of(HERE, WorldState.noah_heading, Vector2i(6, 18)), "back")
	_do("cend")
	assert_true(CombatDodge.is_asking(), "видит удар и может уйти")
	assert_eq(WorldState.noah_wounds, 0)


## Сбоку мало: враг сделает шаг и окажется за спиной. Уже спереди или не достанет — сторону выбрал игрок.
func test_puts_the_enemy_in_front_and_no_more() -> void:
	_fight([_foe("g", Vector2i(12, 18))])
	var foes: Array[String] = ["g"]
	for heading: int in 8:
		var dir: int = CombatNoah.stance(c, HERE, heading, foes)
		assert_eq(CombatStrikes.side_of(HERE, dir, Vector2i(12, 18)), "front", str(heading))
	assert_eq(CombatNoah.stance(c, HERE, 1, foes), 1, "и так спереди")
	Combat.place_unit(c, "g", Vector2i(24, 18))
	assert_eq(CombatNoah.stance(c, HERE, WEST, foes), WEST, "в этот ход не достанет")


## Стоящий перед лицом ударит за поворот — Ной не повернётся, пока тот может ответить.
func test_does_not_turn_away_from_the_one_in_front() -> void:
	_fight([_foe("front", Vector2i(10, 18)), _foe("back", Vector2i(8, 18), {"dir": EAST})])
	var foes: Array[String] = ["front", "back"]
	assert_eq(CombatNoah.stance(c, HERE, EAST, foes), EAST)
	CombatOpen.expose(c, "front", "missed")
	var dir: int = CombatNoah.stance(c, HERE, EAST, foes)
	assert_ne(dir, EAST, "открытый вслед не бьёт")
	for uid: String in foes:
		assert_ne(CombatStrikes.side_of(HERE, dir, Combat.pos(c, uid)), "back", uid)


## Ближний важнее дальнего: спиной — к тому, кто в этот ход не достанет.
func test_the_near_one_matters_more() -> void:
	_fight([_foe("near", Vector2i(7, 18), {"dir": EAST}), _foe("far", Vector2i(24, 18))])
	var dir: int = CombatNoah.stance(c, HERE, EAST, ["near", "far"] as Array[String])
	assert_ne(CombatStrikes.side_of(HERE, dir, Vector2i(7, 18)), "back")


func test_ambush_keeps_the_side_the_player_chose() -> void:
	_fight([_foe("g", Vector2i(6, 18), {"dir": EAST})])
	c["ambush"] = true
	assert_eq(CombatNoah.stance(c, HERE, EAST, ["g"] as Array[String]), EAST)
	c["ambush"] = false
	assert_ne(CombatNoah.stance(c, HERE, EAST, ["g"] as Array[String]), EAST)


func test_does_not_turn_to_the_one_hiding() -> void:
	_fight([_foe("g", Vector2i(4, 18), {"dir": EAST})])
	c["units"]["g"]["hidden"] = true
	assert_false(CombatNoah._around(c).has("g"), "затаился — Ной о нём не узнает")


# --- конец хода и боя ---------------------------------------------------------------

func test_forces_hold_the_turn_only_when_they_buy_something() -> void:
	_fight([_foe("g", Vector2i(24, 18))])
	c["acted"] = true
	c["moves"] = 0
	WorldState.items["pockets"] = []
	assert_true(Combat.noah_turn_spent(), "никто не достанет, бить некого")
	Combat.place_unit(c, "g", Vector2i(12, 18))
	assert_false(Combat.noah_turn_spent(), "достанет — рывок ещё нужен")
	c["noah_force"] = 0
	assert_true(Combat.noah_turn_spent())


func test_an_open_enemy_nearby_is_worth_the_second_action() -> void:
	_fight([_foe("g", Vector2i(10, 18), {"moves": 0, "reach": 1})])
	c["acted"] = true
	c["moves"] = 0
	CombatOpen.expose(c, "g", "missed")
	assert_true(CombatNoah.second_worth(c))
	assert_false(Combat.noah_turn_spent())


func test_victory_does_not_wait_for_the_button() -> void:
	_fight([_foe("g", Vector2i(10, 18), {"wounds_max": 1})])
	assert_false(Combat.is_won(c))
	_do("cstab:g")
	assert_true(Combat.is_won(c))


# --- баги --------------------------------------------------------------------------

func test_a_spearman_with_no_way_back_stands_and_faces() -> void:
	_fight([_foe("s", Vector2i(10, 18), {"reach": 2, "style": "keep_distance"})])
	var graph: AStarGrid2D = CombatGrid.graph(c)
	var free: Array[Vector2i] = [HERE, Vector2i(10, 18), Vector2i(10, 17), Vector2i(8, 18), Vector2i(7, 18)]
	var walls: Array[Vector2i] = []
	for y: int in range(12, 25):
		for x: int in range(2, 18):
			if not free.has(Vector2i(x, y)) and not graph.is_point_solid(Vector2i(x, y)):
				walls.append(Vector2i(x, y))
	for w: Vector2i in walls:
		graph.set_point_solid(w, true)
	for i: int in 2:
		c["noah_reacted"] = false
		_act("s")
	for w: Vector2i in walls:
		graph.set_point_solid(w, false)
	assert_eq(Combat.pos(c, "s"), Vector2i(10, 18), "не ходит вокруг Ноя")
	assert_eq(int(c["units"]["s"]["wounds"]), 0, "и не ловит удары вслед")
	assert_eq(int(c["units"]["s"]["dir"]), WEST)


func test_ambush_takes_one_blow_not_two() -> void:
	_fight([_foe("g", Vector2i(13, 18))])
	c["ambush"] = true
	WorldState.hidden = true
	_act("g")
	assert_eq(int(c["units"]["g"]["wounds"]), 1, "нож из засады")
	assert_eq(int(c["units"]["g"]["lost"]), 0, "этот ход он уже потерял")
	assert_false(CombatDodge.is_asking(), "и не ударил")
	Combat.place_unit(c, "g", Vector2i(10, 18))
	_act("g")
	assert_true(CombatDodge.is_asking(), "в следующий бьёт")


func test_cells_next_to_a_spear_are_not_under_it() -> void:
	_fight([_foe("s", Vector2i(12, 18), {"reach": 2, "style": "keep_distance"})])
	Head.reactions_seen["reach"] = 1
	var cells: Array[Vector2i] = CombatMemory.known_threat_cells()
	assert_has(cells, Vector2i(10, 18))
	assert_does_not_have(cells, Vector2i(11, 18))
	for cell: Vector2i in cells:
		assert_true(CombatStrikes.threatens(c, "s", Combat.NOAH, cell), str(cell))
