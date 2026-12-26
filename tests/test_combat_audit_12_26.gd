extends GutTest
## Находки аудита боя 26.12.2026 (#679): толкнутый в преграду не бьёт, уворот от двоих, огонь по своим, погоня,
## лучник вплотную, замах по соседу, удар за поворот боком, смерть от углей.
const FIGHT: String = "test_audit_26"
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


func _fight(units: Array, ours: Array[String] = []) -> void:
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": units, "ours": ours, "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	c["noah_force"] = CombatForce.FULL
	for u: Dictionary in units:
		(c["units"][u["id"]]["seen"] as Dictionary)[Combat.NOAH] = [HERE.x, HERE.y]


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


## Чужой ход: бойцы бьют по очереди order.
func _others(order: Array) -> void:
	c["queue"] = [Combat.NOAH] + order
	c["qi"] = 1
	c["phase"] = "others"
	for uid: String in order:
		c["units"][uid]["plan"] = {"way": "strike", "target": Combat.NOAH, "cell": [0, 0]}
	Combat.run_queue(c, WorldState.step)


# --- толчок -----------------------------------------------------------------------

func test_the_pushed_one_and_the_one_he_hit_miss_their_next_blow() -> void:
	_fight([_foe("g", Vector2i(10, 18)), _foe("h", Vector2i(11, 18))])
	var plan: Dictionary = CombatPush.outcome(c, "g")
	assert_true(bool(plan["lost"]), "видно до щелчка")
	_do("cpush:g")
	for uid: String in ["g", "h"]:
		assert_eq(int(c["units"][uid]["lost"]), 1, uid)
	_others(["g", "h"])
	assert_false(CombatDodge.is_asking(), "никто не бьёт")
	assert_eq(WorldState.noah_wounds, 0)
	for uid: String in ["g", "h"]:
		assert_eq(int(c["units"][uid]["lost"]), 0, "через ход — снова боец: " + uid)


func test_an_empty_cell_or_oil_behind_costs_him_no_blow() -> void:
	_fight([_foe("g", Vector2i(10, 18))])
	assert_false(bool(CombatPush.outcome(c, "g")["lost"]))
	c["oil"] = [[11, 18]]
	assert_false(bool(CombatPush.outcome(c, "g")["lost"]), "в масле он падает, это другое")
	c["oil"] = []
	c["embers"] = [[11, 18, 9]]
	assert_true(bool(CombatPush.outcome(c, "g")["lost"]), "огонь — преграда")


# --- уворот от двоих ----------------------------------------------------------------

## Обещание экрана — красная клетка — сходится с тем, что сделает второй: по всем клеткам и расстановкам.
func test_the_red_cells_are_where_the_second_can_not_be_dodged() -> void:
	for second: Vector2i in [Vector2i(9, 17), Vector2i(9, 19), Vector2i(10, 17), Vector2i(8, 18), Vector2i(7, 18)]:
		_fight([_foe("a", Vector2i(10, 18)), _foe("b", second)])
		_others(["a", "b"])
		assert_eq(CombatDodge.striker(), "a")
		var world: Dictionary = WorldState.snapshot()
		var said: Dictionary = {}
		for cell: Vector2i in CombatDodge.cells(c, "a"):
			said[cell] = Combat.noah_sees("b") and BattleReach.danger_after(cell) != ""
		for cell: Vector2i in said:
			WorldState.restore(world)
			c = WorldState.combat
			var saw: bool = Combat.noah_sees("b")
			CombatDodge.resolve("%d,%d" % [cell.x, cell.y], WorldState.step)
			if not saw:
				continue  # о том, кого не видно, экран молчит
			var stabbed: bool = WorldState.noah_wounds > 0 and not CombatDodge.is_asking()
			assert_eq(stabbed, said[cell], "второй %s, клетка %s" % [second, cell])
		DeathMark.clear()
		TestKit.reset()


## Два копья с двух сторон: к кому ни встань лицом, замаха другого не увидеть.
func test_between_two_spears_the_cell_is_red() -> void:
	var spear: Dictionary = {"reach": 2, "style": "keep_distance", "moves": 0}
	_fight([_foe("a", Vector2i(9, 19)), _foe("b", Vector2i(7, 16), spear), _foe("d", Vector2i(11, 16), spear)])
	WorldState.noah_heading = 2
	WorldState.noah_dir = 2
	_others(["a", "b", "d"])
	assert_eq(CombatDodge.striker(), "a")
	var cell: Vector2i = Vector2i(9, 17)
	assert_true(CombatDodge.cells(c, "a").has(cell))
	WorldState.noah_dir = 6  # оглянулся: обоих видно
	assert_true(Combat.noah_sees("b") and Combat.noah_sees("d"))
	assert_eq(BattleReach.danger_after(cell), "unseen")
	c["units"]["d"]["lost"] = 1
	assert_eq(BattleReach.danger_after(cell), "", "остался один — к нему лицом")


func test_after_a_dodge_noah_watches_the_one_who_has_yet_to_strike() -> void:
	_fight([_foe("a", Vector2i(10, 18)), _foe("b", Vector2i(9, 17))])
	_others(["a", "b"])
	_do("cdodge:9,19")
	assert_true(CombatDodge.is_asking(), "второй тоже спрашивает")
	assert_eq(CombatDodge.striker(), "b")
	assert_ne(CombatStrikes.side_of(CombatGrid.noah(c), WorldState.noah_heading, Combat.pos(c, "b")), "back")


# --- погоня -------------------------------------------------------------------------

func test_the_edge_of_the_field_binds_only_from_inside() -> void:
	_fight([_foe("g", Vector2i(10, 18))])
	var inside: int = CombatDodge.cells(c, "g").size()
	assert_gt(inside, 0)
	c["zone"] = "ford"
	assert_eq(CombatDodge.cells(c, "g").size(), inside, "за краем — уходит куда угодно")
	assert_true(CombatDodge.asks(c, "g"))


# --- лучник, замах по соседу, поворот ---------------------------------------------------

func test_an_archer_next_to_noah_lets_him_go() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"ai": "ranged", "range": 6})])
	assert_false(CombatStrikes.can_react(c, "a"))
	_do("cmove:7,18")
	assert_eq(CombatGrid.noah(c), Vector2i(7, 18))
	assert_eq(WorldState.noah_wounds, 0)


func _sweeper() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy", "blows": ["sweep"]}),
			_foe("m", Vector2i(9, 17), {"kind": "human", "side": Combat.OURS})])
	c["phase"] = "others"
	c["qi"] = (c["queue"] as Array).size()
	assert_true(CombatBlows.grazes_noah(c, "a", "m"))
	Combat.actor = "a"
	CombatStrikes.strike(c, "a", "m")
	Combat.actor = ""


func test_a_swing_at_a_neighbour_asks_noah_too() -> void:
	_sweeper()
	assert_true(CombatDodge.is_asking())
	assert_eq(int(c["units"]["m"]["wounds"]), 0, "замах ещё не пришёл")
	assert_eq(CombatDodge.target_of(CombatSchema.combat(c)), "m", "переживает сохранение")
	var cells: Array[Vector2i] = CombatDodge.cells(c, "a")
	for cell: Vector2i in CombatBlows.swing(c, "a", Vector2i(9, 17)):
		assert_false(cells.has(cell), "не под тот же замах")
	_do("cdodge:%d,%d" % [cells[0].x, cells[0].y])
	assert_eq(WorldState.noah_wounds, 0)
	assert_gt(int(c["units"]["m"]["wounds"]), 0, "сосед своё получил")
	assert_eq(CombatOpen.state(c, "a"), "", "он не промахнулся")


func test_a_swing_at_a_neighbour_taken_wounds_both() -> void:
	_sweeper()
	_do("cdodge:no")
	assert_gt(WorldState.noah_wounds, 0)
	assert_gt(int(c["units"]["m"]["wounds"]), 0)
	assert_false(c.has("blow"))


func test_a_blow_for_turning_the_side_can_be_dodged() -> void:
	_fight([_foe("a", Vector2i(10, 18)), _foe("b", Vector2i(9, 16))])
	var seen: int = CombatForce.left(c)
	_do("cface:6")
	assert_true(CombatDodge.is_asking(), "сбоку — ответ есть")
	CombatDodge.learn(c, "a", true)
	assert_false(CombatDodge.opens(c, "a"), "и врага не открывает")
	_do("cdodge:no")
	assert_true(Combat.is_noah_turn())
	assert_eq(CombatForce.left(c), seen)


func test_a_blow_for_turning_the_back_can_not() -> void:
	_fight([_foe("a", Vector2i(10, 18)), _foe("b", Vector2i(9, 16))])
	Combat.turn(c, Combat.NOAH, WEST)
	assert_false(CombatDodge.is_asking(), "в спину — нет")
	assert_gt(WorldState.noah_wounds, 0)
	DeathMark.clear()


func test_the_deed_waits_for_the_answer() -> void:
	_fight([_foe("a", Vector2i(10, 18)), _foe("b", Vector2i(9, 17))])
	c["units"]["b"]["reacted"] = true
	_do("cstab:b")
	assert_true(CombatDodge.is_asking(), "повернулся к b — a бьёт сбоку")
	assert_false(bool(c["acted"]), "действие цело")
	assert_eq(int(c["units"]["b"]["wounds"]), 0)
	_do("cdodge:no")
	_do("cstab:b")
	assert_gt(int(c["units"]["b"]["wounds"]), 0, "принял удар — и бьёт сам")
	assert_true(bool(c["acted"]))


# --- огонь ----------------------------------------------------------------------------

func test_an_ally_burnt_by_noah_is_a_murder() -> void:
	_fight([_foe("a", Vector2i(12, 18)), _foe("m", Vector2i(9, 16), {"kind": "human", "side": Combat.OURS, "wounds_max": 1})])
	WorldState.murders = []
	CombatFire.burn(c, [Vector2i(9, 16)] as Array[Vector2i])
	assert_eq(str(c["units"]["m"]["out"]), "dead")
	assert_eq(WorldState.murders.size(), 1)
	assert_true(bool(WorldState.murders[0]["killed"]))


func test_an_enemy_burnt_is_not() -> void:
	_fight([_foe("a", Vector2i(12, 18), {"wounds_max": 1})])
	WorldState.murders = []
	CombatFire.burn(c, [Vector2i(12, 18)] as Array[Vector2i])
	assert_eq(str(c["units"]["a"]["out"]), "dead")
	assert_eq(WorldState.murders.size(), 0)


func test_embers_have_a_cause_of_their_own() -> void:
	_fight([_foe("a", Vector2i(12, 18))])
	WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX - 1
	CombatStrikes.burn(c, Combat.NOAH)
	assert_eq(DeathMark.cause, Combat.BURN_CAUSE)
	DeathMark.clear()


# --- слова и знаки ----------------------------------------------------------------------

func test_signs_tell_what_the_throw_will_do() -> void:
	_fight([_foe("g", Vector2i(12, 18))])
	WorldState.items["knives"] = 2
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var preview: Node = (load("res://scenes/action_preview.gd") as GDScript).new()
	preview.set("hud", hud)
	hud.throw_item = Combat.KNIFE_ITEM
	assert_eq(_last_sign(preview, "precise"), "open", "точный бросок открывает")
	for id: String in ArcData.items():
		if CombatStrikes.item_effect(id) == "stun":
			hud.throw_item = id
	assert_eq(_last_sign(preview, "body"), "loop", "на стук обернётся, а действие при нём")
	preview.free()


func _last_sign(preview: Node, part: String) -> String:
	var row: Array = preview.call("signs_of", "g", {"action": "throw", "part": part, "zone": -1.0}, {})
	return str((row.back() as Dictionary).get("sign", "life"))
