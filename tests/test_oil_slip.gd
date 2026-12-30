extends GutTest

const Forecast = preload("res://scenes/battle_forecast.gd")
const ENEMY := "a_duel"
const FIRST := Vector2i(86,112)
const NEXT := Vector2i(85,112)
var c: Dictionary


func before_each() -> void:
	TestKit.reset(12345,true)
	assert_eq(ArenaSession.set_up("duel"),[] as Array[String])
	ArenaSession.begin("duel")
	World.submit("cmove:81,112")
	World.step()
	c = WorldState.combat
	c.units[ENEMY].x = FIRST.x
	c.units[ENEMY].y = FIRST.y
	c.units[ENEMY].dir = 4
	World.submit("cuse:arena_cask,tip")
	World.step()
	assert_true(Combat.slick(c,FIRST))
	assert_true(Combat.slick(c,NEXT))


func after_each() -> void:
	ArenaSession._props({})
	Combat.no_quiet = false
	TestKit.reset()


func test_stand_run_stop_save_load_and_get_back_up() -> void:
	assert_false(Combat.down(c,ENEMY))
	assert_false(c.has("oil_slips"))
	Combat.walk(c,ENEMY,[NEXT,NEXT+Vector2i.LEFT],3)
	assert_eq(Combat.pos(c,ENEMY),NEXT)
	assert_true(Combat.slipped(c,ENEMY))
	assert_eq(c.get("oil_slips",{}).get(ENEMY),4)
	var saved := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_true(Combat.slipped(saved,ENEMY))
	Combat.walk(saved,ENEMY,[FIRST],3)
	assert_eq(Combat.pos(saved,ENEMY),NEXT)
	CombatAI._act(saved,ENEMY,false)
	assert_false(Combat.down(saved,ENEMY))
	assert_false(saved.has("oil_slips"))
	assert_eq(Combat.pos(saved,ENEMY),NEXT)


func test_one_step_requires_two_points_and_turns_are_risky_only_if_weight_is_on_oil() -> void:
	Combat.walk(c,ENEMY,[NEXT],1)
	assert_eq(Combat.pos(c,ENEMY),FIRST)
	Combat.walk(c,ENEMY,[NEXT],2)
	assert_eq(Combat.pos(c,ENEMY),NEXT)
	assert_false(Combat.down(c,ENEMY))
	assert_eq(Combat.footing(c,FIRST,NEXT,5,false),2)
	assert_eq(Combat.footing(c,FIRST,NEXT,6,false),-1)
	assert_eq(Combat.footing(c,FIRST,NEXT,0,false),-1)
	assert_eq(Combat.footing(c,FIRST+Vector2i.RIGHT,FIRST,0,false),2)
	assert_eq(Combat.footing(c,FIRST,FIRST+Vector2i.RIGHT,0,true),-1)
	Combat.walk(c,ENEMY,[FIRST],2)
	assert_true(Combat.slipped(c,ENEMY))


func _place_noah() -> void:
	c.units[ENEMY].x = 90
	CombatGrid.move_noah(c,FIRST)
	WorldState.noah_heading = 4
	c.phase = "noah"
	c.acted = false
	c.moves = 6


func test_noah_and_forecast_agree_on_price_dash_and_careful_step() -> void:
	_place_noah()
	c.moves = 1
	c.noah_force = 0
	assert_false(Forecast.routes().has(NEXT))
	assert_true(Forecast.dash_path(NEXT).is_empty())
	CombatNoah._noah_move(NEXT)
	assert_eq(CombatGrid.noah(c),FIRST)
	c.noah_force = CombatForce.FULL
	assert_eq(Forecast.dash_path(NEXT),[NEXT] as Array[Vector2i])
	var forecast := Forecast.movement([NEXT])
	assert_eq(forecast.cost,2)
	assert_eq(forecast.dashes,1)
	assert_false(forecast.oil)
	c.moves = 2
	assert_true(Forecast.routes().has(NEXT))
	CombatNoah._noah_move(NEXT)
	assert_eq(CombatGrid.noah(c),NEXT)
	assert_eq(c.moves,0)
	assert_false(Combat.down(c,Combat.NOAH))


func test_noah_falls_on_a_run_and_cannot_attack_or_move_until_recovery() -> void:
	_place_noah()
	var to := NEXT+Vector2i.LEFT
	var way := CombatNoah.path_for_noah(to)
	assert_gt(way.size(),1)
	var forecast := Forecast.movement(way)
	assert_true(forecast.oil)
	assert_eq(forecast.steps.size(),1)
	CombatNoah._noah_move(to)
	assert_true(Combat.slipped(c,Combat.NOAH))
	assert_eq(CombatGrid.noah(c),forecast.steps[0])
	assert_eq(c.moves,0)
	assert_true(Combat.noah_turn_spent())
	assert_false(Combat.action_ready(c))
	assert_true(Combat.field_actions().is_empty())
	assert_true(Combat.slipped(CombatSchema.combat(JSON.parse_string(JSON.stringify(c))),Combat.NOAH))


func test_sneaking_is_already_slow_and_other_oil_stays_separate() -> void:
	_place_noah()
	WorldState.sneak = true
	assert_eq(CombatNoah.path_cost(c,[NEXT]),2)
	CombatNoah._noah_move(NEXT)
	assert_eq(c.moves,4)
	assert_false(Combat.down(c,Combat.NOAH))
	var other := Vector2i(90,112)
	c.oil.append([other.x,other.y])
	assert_false(Combat.slick(c,other))
	c.erase("oil_field")
	assert_true(Combat.slick(c,FIRST),"сохранение только с направлением")
	c.erase("oil_tip")
	assert_false(Combat.slick(c,FIRST))
	assert_false(CombatSchema.combat(c).has("oil_tip"))


func test_push_out_of_oil_loses_footing_and_the_preview_warns() -> void:
	CombatGrid.move_noah(c,NEXT)
	WorldState.noah_heading = 0
	c.phase = "noah"
	c.acted = false
	var out := CombatPush.outcome(c,ENEMY)
	assert_eq(out.to,FIRST+Vector2i.RIGHT)
	assert_false(Combat.oil_at(c,out.to))
	assert_true(out.open)
	CombatPush.noah_push(ENEMY)
	assert_eq(Combat.pos(c,ENEMY),out.to)
	assert_true(Combat.slipped(c,ENEMY))
	assert_eq(c.get("oil_slips",{}).get(ENEMY),0)


func _guard_the_step() -> void:
	_place_noah()
	c.noah_force = CombatForce.FULL
	c.units[ENEMY].x = NEXT.x - 2
	c.units[ENEMY].dir = 0
	c.units[ENEMY].reach = 2
	c.units[ENEMY].reacted = false
	WorldState.noah_dir = 4
	WorldState.noah_wounds = 0


func test_refusing_the_spear_dodge_does_not_erase_the_slippery_step() -> void:
	_guard_the_step()
	CombatNoah._noah_move(NEXT + Vector2i.LEFT)
	assert_eq(CombatGrid.noah(c), NEXT)
	assert_true(c.units[ENEMY].reacted)
	assert_true(CombatDodge.is_asking())
	c = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	WorldState.combat = c
	if CombatDodge.is_asking():
		CombatDodge.resolve("no", WorldState.step)
	assert_true(Combat.slipped(c, Combat.NOAH))
	assert_eq(c.moves, 0)


func test_dodging_to_dry_ground_does_not_carry_the_slip() -> void:
	_guard_the_step()
	CombatNoah._noah_move(NEXT + Vector2i.LEFT)
	assert_true(CombatDodge.is_asking())
	var choices := CombatDodge.cells(c, ENEMY)
	assert_false(choices.is_empty())
	if choices.is_empty():
		return
	var cell := choices[0]
	CombatDodge.resolve("%d,%d" % [cell.x, cell.y], WorldState.step)
	assert_eq(CombatGrid.noah(c), cell)
	assert_false(Combat.slipped(c, Combat.NOAH))
	assert_false(c.has("blow"))


func test_refusing_the_spear_dodge_does_not_skip_a_burn() -> void:
	_guard_the_step()
	c.oil.clear()
	c.erase("oil_field")
	c.erase("oil_tip")
	c.embers = [[NEXT.x, NEXT.y, 8]]
	CombatNoah._noah_move(NEXT)
	assert_eq(CombatGrid.noah(c), NEXT)
	assert_true(c.units[ENEMY].reacted)
	assert_true(CombatDodge.is_asking())
	if CombatDodge.is_asking():
		CombatDodge.resolve("no", WorldState.step)
	assert_eq(WorldState.noah_wounds, 2 * Combat.WOUND_HALVES)


func test_distant_throw_leaves_the_standing_fighter_alone_but_a_direct_hit_still_drops_him() -> void:
	var other := Vector2i(91,112)
	Combat.area(c,"oil",other,"далёкий бросок")
	assert_true(Combat.oil_at(c,other))
	assert_true(Combat.slick(c,FIRST))
	assert_false(Combat.down(c,ENEMY))
	assert_false(c.has("oil_slips"))
	Combat.area(c,"oil",FIRST,"прямое попадание")
	assert_true(Combat.down(c,ENEMY))
	assert_false(Combat.slipped(c,ENEMY),"обычный бросок сохраняет прежнее падение")
