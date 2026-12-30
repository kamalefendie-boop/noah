extends GutTest
## Предметы на поле пробных боёв (#609): один раз, за действие; угли жгут и своих; враги их обходят.

const Forecast = preload("res://scenes/battle_forecast.gd")

var c: Dictionary


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	ArenaSession._props({})
	Combat.no_quiet = false
	TestKit.reset()


func _start(id: String) -> void:
	assert_eq(ArenaSession.set_up(id), [] as Array[String], id)
	ArenaSession.begin(id)
	c = WorldState.combat


## Ной у предмета с заданной стороны, его ход.
func _stand(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	c.erase("subcell")
	if not CombatGrid.same(c):
		c["subcell"] = 0
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = Combat.NOAH_MOVES


func _put(uid: String, world: Vector2i) -> void:
	var at: Vector2i = CombatGrid.from_world(world, c)
	c["units"][uid]["x"] = at.x
	c["units"][uid]["y"] = at.y


func test_every_fight_has_its_things_and_nothing_leaks() -> void:
	var before: Array = Actions.object_cells.keys()
	for f: Dictionary in ArenaSession.fights():
		assert_eq(ArenaSession.set_up(str(f["id"])), [] as Array[String])
		for o: Dictionary in f["objects"]:
			assert_true(Actions.object_cells.has(o["id"]), str(o["id"]))
			assert_eq(str(WorldState.objects[o["id"]]), str(o["state"]))
			assert_true(Combat.field_actions_data.has(o["id"]))
			assert_true(Rules.in_zone(Actions.object_cells[o["id"]], str(f["fight"]["zone"])), "предмет внутри поля боя")
			var near: bool = false
			for d: Vector2i in WorldState.DIRS:
				near = near or Grid.is_walkable(Actions.object_cells[o["id"]] + d)
			assert_true(near, "к предмету можно подойти: %s" % o["id"])
	ArenaSession.leave()
	assert_eq(Actions.object_cells.keys(), before, "в игру предметы боёв не попадают")


func test_cask_forecast_follows_all_eight_pushes_and_stops_at_walls() -> void:
	_start("duel")
	var cell: Vector2i = Actions.object_cells["arena_cask"]
	var graph := CombatGrid.graph(c)
	var at := CombatGrid.from_world(cell,c)
	var solid: Array[Vector2i] = []
	for y: int in range(-5,6):
		for x: int in range(-5,6):
			var p := at + Vector2i(x,y)
			if graph.is_point_solid(p):
				solid.append(p)
			graph.set_point_solid(p,CombatGrid.world(p,c) == cell)
	var base := Vector3(cell.x+.5,0.,cell.y+.5)
	for d: Vector2i in WorldState.DIRS:
		var stand := at-d*2
		var push := CombatGrid.center(stand,c).direction_to(base)
		var wet := Combat.field_cells("arena_cask","tip",stand)
		assert_gt(wet.size(),1,str(d))
		for tile: Vector2i in wet:
			assert_true(CombatGrid.walkable(tile,c))
			assert_gt((CombatGrid.center(tile,c)-base).dot(push),0.,str(d))
	for y: int in range(-5,6):
		graph.set_point_solid(at+Vector2i(1,y),true)
	assert_true(Combat.field_cells("arena_cask","tip",at-Vector2i(2,0)).is_empty())
	var blocked := at-Vector2i(2,0)
	CombatGrid.move_noah(c,blocked)
	var fa := Forecast.field_at(at)
	assert_false(fa.is_empty())
	assert_false(bool(fa.get("near",true)))
	assert_eq(Forecast.field_stand(fa,{blocked:[]}),Vector2i(-1,-1))
	var side := at-Vector2i(0,2)
	assert_eq(Forecast.field_stand(fa,{blocked:[],side:[side]}),side)
	var old: String = WorldState.objects.arena_cask
	Combat.noah_use("arena_cask","tip")
	assert_eq(WorldState.objects.arena_cask,old)
	assert_false(c.acted)
	assert_false(c.has("oil_tip"))
	for y: int in range(-5,6):
		for x: int in range(-5,6):
			var p := at + Vector2i(x,y)
			graph.set_point_solid(p,solid.has(p))
	var edge := Vector2i.ZERO
	var rim := CombatGrid.from_world(edge,c)
	assert_true(Combat._cask_pour(c,edge,rim+Vector2i(2,2)).is_empty())


func test_tip_uses_the_forecast_and_fire_uses_only_the_connected_oil() -> void:
	_start("duel")
	var cell: Vector2i = Actions.object_cells["arena_cask"]
	_stand(cell+Vector2i(-1,1))
	var from := CombatGrid.noah(c)
	var wet := Combat.field_cells("arena_cask","tip",from)
	assert_false(wet.is_empty())
	if wet.is_empty():
		return
	assert_false(wet.has(from))
	assert_false(CombatSchema.combat(c).has("oil_tip"))
	var unit: Dictionary = c["units"]["a_duel"]
	unit.x = wet[-1].x
	unit.y = wet[-1].y
	World.submit("cuse:arena_cask,tip")
	World.step()
	assert_eq(WorldState.objects["arena_cask"],"empty")
	assert_false(Combat.down(c,"a_duel"), "на месте сохраняет опору")
	assert_false(Combat.slipped(c,"a_duel"))
	assert_eq(c["oil"].size(), wet.size())
	for point: Vector2i in wet:
		assert_true(Combat.oil_at(c,point))
	assert_false(Combat.oil_at(c,from))
	var saved := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(saved.get("oil_tip"),[wet[0].x,wet[0].y])
	_stand(cell+Vector2i(1,0))
	assert_eq(Combat.cask_cells(saved,cell,Vector2i(saved.oil_tip[0],saved.oil_tip[1])),wet)
	CombatFire.burn(c,CombatFire.spread(c,[wet[0]] as Array[Vector2i]))
	assert_true(c["oil"].is_empty())
	assert_false(Combat.embers_at(c,from))
	for point: Vector2i in wet:
		assert_true(Combat.embers_at(c,point))
	assert_eq(c.oil_fire.tiles.size(),wet.size())
	assert_eq(CombatSchema.combat(JSON.parse_string(JSON.stringify(c))).oil_fire,c.oil_fire)


func test_tip_does_not_trip_a_fighter_in_another_puddle() -> void:
	_start("duel")
	var cell: Vector2i = Actions.object_cells["arena_cask"]
	_stand(cell+Vector2i(-1,1))
	var other := Combat.pos(c,"a_duel")
	c["oil"] = [[other.x,other.y]]
	Combat.noah_use("arena_cask","tip")
	assert_eq(WorldState.objects["arena_cask"],"empty")
	assert_false(Combat.down(c,"a_duel"))
	assert_true(Combat.oil_at(c,other))


func test_flame_at_the_mouth_ignites_the_forecast_and_leaves_the_rear_dry() -> void:
	_start("duel")
	var cell: Vector2i = Actions.object_cells["arena_cask"]
	_stand(cell+Vector2i(-1,1))
	var from := CombatGrid.noah(c)
	var wet := Combat.field_cells("arena_cask","tip",from)
	assert_false(wet.is_empty())
	if wet.is_empty():
		return
	c["embers"] = [[wet[0].x,wet[0].y, int(c.turn)+3]]
	Combat.noah_use("arena_cask","tip")
	assert_eq(WorldState.objects["arena_cask"],"empty")
	assert_true(c.oil.is_empty())
	assert_eq(c.embers.size(),wet.size())
	for tile: Vector2i in wet:
		assert_true(Combat.embers_at(c,tile))
	assert_false(Combat.embers_at(c,from))


func test_kicked_brazier_burns_away_from_noah_once() -> void:
	_start("chief")
	var brazier: Vector2i = Actions.object_cells["arena_brazier"]
	_stand(brazier + Vector2i(-1, 0))
	_put("a_c1", brazier + Vector2i(1, 0))
	var under: Array[Vector2i] = Combat.field_cells("arena_brazier", "kick", CombatGrid.noah(c))
	var spare: Array[Vector2i] = under.filter(func(cell: Vector2i) -> bool: return cell != Combat.pos(c, "a_c1"))
	c["units"]["a_m1"]["x"] = spare[-1].x
	c["units"]["a_m1"]["y"] = spare[-1].y
	var hurt: int = int(c["units"]["a_c1"]["wounds"])
	var own: int = int(c["units"]["a_m1"]["wounds"])
	World.submit("cuse:arena_brazier,kick")
	World.step()
	assert_eq(str(WorldState.objects["arena_brazier"]), "tipped")
	assert_true(bool(c["acted"]))
	assert_eq(int(c["units"]["a_c1"]["wounds"]), hurt + 1)
	assert_eq(int(c["units"]["a_m1"]["wounds"]), own + 1, "своих тоже жжёт")
	assert_eq(WorldState.noah_wounds, 0, "от Ноя угли летят прочь")
	assert_false(Combat.embers_at(c, CombatGrid.noah(c)))
	var hot: Vector2i = Vector2i(int(c["embers"][0][0]), int(c["embers"][0][1]))
	assert_true(Combat.occupied(c, "a_chief").has(hot), "враг по углям не пойдёт")
	assert_false(Combat.occupied(c, Combat.NOAH).has(hot), "Ной может")
	var back: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(back["embers"], c["embers"], "сохранение помнит угли")
	c["turn"] = int(c["turn"]) + Combat.EMBER_TURNS
	Combat.begin_turn(c)
	assert_false(c.has("embers"), "погасли")
	c["acted"] = false
	assert_true(Combat.field_actions().filter(func(a: Dictionary) -> bool: return a["object"] == "arena_brazier").is_empty(), "второй раз нечего пинать")


func test_noah_burns_himself_when_he_steps_in() -> void:
	_start("duel")
	var me: Vector2i = CombatGrid.noah(c)
	c["embers"] = [[me.x, me.y - 1, 9]]
	assert_true(bool(Forecast.movement([me + Vector2i(0, -1)] as Array[Vector2i])["embers"]), "предупреждение до шага")
	World.submit("cmove:%d,%d" % [me.x, me.y - 1])
	World.step()
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES)


func test_cut_rope_drops_only_those_under_it() -> void:
	_start("protect")
	var guy: Vector2i = Actions.object_cells["arena_guy"]
	_stand(guy + Vector2i(-1, -1))
	_put("a_p1", Vector2i(93, 99))
	_put("a_p2", Vector2i(97, 101))
	World.submit("cuse:arena_guy,cut")
	World.step()
	assert_gt(int(c["units"]["a_p1"]["down"]), 0)
	assert_eq(int(c["units"]["a_p2"]["down"]), 0, "дальше полотнища — стоит")


func test_smoke_blinds_the_archers() -> void:
	_start("archers")
	var fire: Vector2i = Actions.object_cells["arena_smudge"]
	_stand(fire + Vector2i(-1, 0))
	World.submit("cuse:arena_smudge,stir")
	World.step()
	assert_true(Combat.smoke_between(c, Combat.pos(c, "a_bow1"), CombatGrid.noah(c)))


func test_lamp_goes_dark() -> void:
	_start("quiet")
	var lamp: Vector2i = Actions.object_cells["arena_lamp"]
	var beside: Vector2i = lamp + Vector2i(1, 0)
	assert_eq(Senses.light_at(beside), Senses.BRIGHT)
	assert_false(Combat.is_active(), "враги Ноя ещё не заметили")
	WorldState.noah_x = lamp.x - 1
	WorldState.noah_y = lamp.y
	World.submit("action:arena_douse")
	for i: int in 60:
		World.step()
	assert_eq(str(WorldState.objects["arena_lamp"]), "out", "погасить можно и крадучись, до боя")
	assert_lt(Senses.light_at(beside), Senses.BRIGHT)


## Щелчок по модели — это клетка боя, а не клетка мира; смена боя не роняет прежний вид.
func test_pointing_at_the_model_gives_the_battle_cell() -> void:
	var screen: SubViewport = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var a: Node = (load("res://scenes/arena/arena.tscn") as PackedScene).instantiate()
	screen.add_child(a)
	await wait_process_frames(2)
	for id: String in ["duel", "chief"]:
		a.call("play", id)
		await wait_process_frames(3)
	c = WorldState.combat
	var brazier: Vector2i = Actions.object_cells["arena_brazier"]
	_stand(brazier + Vector2i(-1, 0))
	var view: WorldView = a.get("_view")
	var camera: Camera3D = a.get("_camera")
	camera.position = WorldView.cell_center(brazier) + camera.global_basis.z * 60.0
	var hit: FigurePick = view.pick_at(camera, camera.unproject_position(WorldView.cell_center(brazier) + Vector3.UP * 0.5))
	assert_eq(hit.body, view._object_bodies["arena_brazier"])
	assert_eq(CombatGrid.world(hit.cell, c), brazier)
	assert_eq(str(Forecast.field_at(hit.cell).get("object", "")), "arena_brazier")
	a.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)


func test_hover_shows_where_it_lands_and_how_to_reach() -> void:
	_start("chief")
	var brazier: Vector2i = Actions.object_cells["arena_brazier"]
	_stand(brazier + Vector2i(-3, 0))
	var fa: Dictionary = Forecast.field_at(CombatGrid.from_world(brazier, c))
	assert_eq(str(fa["object"]), "arena_brazier")
	assert_false(bool(fa["near"]))
	var stand: Vector2i = Forecast.field_stand(fa, Forecast.routes())
	assert_ne(stand, Vector2i(-1, -1))
	assert_lte(Grid.metres(CombatGrid.world(stand, c), brazier), 1)
	assert_gt(Combat.field_cells("arena_brazier", "kick", stand).size(), 3)
	assert_true(BattleMarksSigns.has(fa["area"]))


const BattleMarksSigns: Dictionary[String, String] = preload("res://scenes/battle_marks.gd").FIELD_SIGNS
