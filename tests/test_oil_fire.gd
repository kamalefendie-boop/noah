extends GutTest

const Wash = preload("res://wash/effects.gd")
const Signs = preload("res://scenes/environment_signs.gd")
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


func test_flame_keeps_the_surface_and_never_turns_smoke_or_loose_coals_into_oil() -> void:
	var cold := Wash.collect(c,[CombatGrid.center(FIRST)],4.)
	var brush := Wash.spill_cells(c)
	var dry := CombatGrid.noah(c)
	var distant := Vector2i(93,112)
	c.oil.append([distant.x,distant.y])
	c.smoke.append([FIRST.x,FIRST.y,int(c.turn)+1])
	CombatFire.burn(c,CombatFire.spread(c,[NEXT] as Array[Vector2i]),NEXT)
	assert_eq(c.oil_fire.x,NEXT.x)
	assert_eq(c.oil_fire.y,NEXT.y)
	assert_eq(c.oil_fire.tiles.size(),brush.size())
	assert_false(Combat.embers_at(c,dry))
	assert_true(Combat.oil_at(c,distant))
	assert_false(Combat.embers_at(c,distant))
	assert_false(Combat.slick(c,NEXT))
	var saved := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	var hot := Wash.collect(saved,[],0.)
	assert_true(hot.has("smoke/86/112/0"))
	for tile: Vector2i in brush:
		var key := "oil/%d/%d/0" % [tile.x,tile.y]
		assert_true(Combat.embers_at(saved,tile))
		assert_true(cold.has(key))
		assert_true(hot.has(key))
		assert_false(hot.has("embers/%d/%d/0" % [tile.x,tile.y]))
	CombatFire.burn(c,[dry])
	assert_eq(c.oil_fire,saved.oil_fire)
	assert_true(Wash.collect(c,[],0.).has("embers/%d/%d/0" % [dry.x,dry.y]))
	c.turn = c.oil_fire.until
	Combat.begin_turn(c)
	assert_false(c.has("oil_fire"))
	assert_false(Combat.embers_at(c,NEXT))
	assert_false(Wash.spill_cells(c).has(NEXT))
	c.oil.append([NEXT.x,NEXT.y])
	assert_false(Combat.slick(c,NEXT),"новый бросок не принадлежит сгоревшей бочке")
	assert_false(Combat.slick(CombatSchema.combat(JSON.parse_string(JSON.stringify(c))),NEXT))


func test_unrelated_flame_does_not_ignite_the_surface() -> void:
	CombatFire.burn(c,[Vector2i(90,112)])
	assert_false(c.has("oil_fire"))
	assert_true(Combat.slick(c,FIRST))
	assert_false(Combat.embers_at(c,FIRST))


func test_death_holds_the_burning_cask_until_the_old_view_is_released() -> void:
	CombatFire.burn(c,CombatFire.spread(c,[NEXT] as Array[Vector2i]),NEXT)
	var view := WorldView.new()
	autofree(view)
	var signs := Signs.new()
	view.add_child(signs)
	var body := MeshInstance3D.new()
	view.add_child(body)
	var model := Node3D.new()
	model.name = "State"
	body.add_child(model)
	signs._bodies[Combat.ARENA_CASK] = body
	signs._shown[Combat.ARENA_CASK] = "empty"
	signs._kinds[Combat.ARENA_CASK] = "cask"
	view.held = true
	WorldState.objects[Combat.ARENA_CASK] = "full"
	signs._process(.016)
	assert_same(body.get_node("State"),model)
	assert_eq(signs._shown[Combat.ARENA_CASK],"empty")
	assert_false(model.is_queued_for_deletion())
