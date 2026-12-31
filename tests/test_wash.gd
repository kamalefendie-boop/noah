extends GutTest
const Strike = preload("res://impact/strike.gd")
const Plate = preload("res://impact/shield.gd")
const Wash = preload("res://wash/effects.gd")


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")


func before_each() -> void:
	TestKit.reset()


func test_pool_shapes_cycle_between_lives_and_repeat_on_replay() -> void:
	for life: int in range(1, 7):
		assert_eq(Wash.pool_outline(life), (life - 1) % 3)


func test_surface() -> void:
	assert_true(Wash.surface_ok("mud", false, false))
	assert_true(Wash.surface_ok("", true, false))
	for kind: String in ["water", "boards", "gravel", "grass"]:
		assert_false(Wash.surface_ok(kind, true, false))
	assert_false(Wash.surface_ok("", true, true))
	assert_false(Wash.surface_ok("", false, false))


func test_fields_are_stable_separate_and_read_only() -> void:
	var fires: Array[Vector3] = [Vector3(1.5, 0., 1.5)]
	var c := {"oil":[[1, 1],[1, 1],[3, 1]], "smoke":[[3, 1, 12]]}
	var before := c.duplicate(true)
	var a := Wash.collect(c, fires, 1.04)
	assert_eq(a.size(), 3)
	assert_eq(a, Wash.collect(c, fires, 1.04))
	assert_true(a.has("oil/1/1/1"))
	assert_true(a.has("oil/3/1/0"))
	assert_true(a.has("smoke/3/1/0"))
	assert_eq(c, before)
	assert_true(Wash.collect({}, fires, 1.04).is_empty())


func test_spill_uses_only_slippery_cells_and_keeps_the_three_liquids_apart() -> void:
	TestKit.reset(12345, true)
	assert_eq(ArenaSession.set_up("duel"), [] as Array[String])
	var c := {"subdivision": 4, "oil": [[3, 4]]}
	var expected: Dictionary[Vector2i, Color] = {Vector2i(3, 4): Wash.Painted.OIL}
	var colors := {"edge_tar": Wash.Painted.TAR, "wine_barrel": Wash.Painted.WINE, "arena_cask": Wash.Painted.OIL}
	for id: String in colors:
		var at := CombatGrid.from_world(Actions.object_cells[id], c)
		WorldState.objects[id] = "empty"
		for tile: Vector2i in [at + Vector2i.LEFT, at + Vector2i.UP]:
			c.oil.append([tile.x, tile.y])
			expected[tile] = colors[id]
	var before := c.duplicate(true)
	assert_eq(Wash.spill_cells(c), expected, "не заливаем бочку и сухие клетки")
	assert_eq(c, before)
	c.oil.clear()
	assert_true(Wash.spill_cells(c).is_empty(), "пустые бочки сами луж не создают")
	ArenaSession.leave()
	TestKit.reset()


func test_spill_follows_the_grid_joins_new_cells_and_disappears_on_fire() -> void:
	var wash := Wash.new()
	add_child_autofree(wash)
	wash.set_process(false)
	var c := {"subdivision": 4, "oil": [[4, 5]], "turn": 1, "units": {}, "noah": false, "ended": false}
	wash.sync(c)
	var face: MeshInstance3D = wash.areas["oil/4/5/0"]
	var mat: ShaderMaterial = face.material_override
	assert_eq((face.mesh as PlaneMesh).size, Vector2.ONE * CombatGrid.size(c))
	var pos := CombatGrid.center(Vector2i(4, 5), c)
	assert_eq(Vector2(face.position.x, face.position.z), Vector2(pos.x, pos.z))
	assert_eq(mat.get_shader_parameter("edges"), Vector4.ZERO)
	c.oil.append([5, 5])
	wash.sync(c)
	assert_same(wash.areas["oil/4/5/0"], face)
	assert_eq(mat.get_shader_parameter("edges"), Vector4(0, 1, 0, 0))
	CombatFire.burn(c, CombatFire.spread(c, [Vector2i(4, 5)]))
	assert_eq(c.embers.size(), 2)
	assert_true(Wash.spill_cells(c).is_empty())
	var burning := Wash.collect(c, [], 0.)
	assert_eq(burning.size(), 2)
	for cell: Vector2i in [Vector2i(4, 5), Vector2i(5, 5)]:
		assert_has(burning, "embers/%d/%d/0" % [cell.x, cell.y])
	wash.sync({})
	assert_true(wash.areas.is_empty())
	assert_true(face.is_queued_for_deletion())


func test_original_art_and_no_headless_drawing() -> void:
	for id: String in ["footprints", "breath_loop", "smoke_loop", "fire_loop", "oil_puddle", "blood_pool", "ink_death"]:
		var art := InkFx.effect(id)
		for f: String in art.files:
			assert_gt(InkFx.frames_of(f), 0)
	assert_eq(InkFx.frames_of("fx_footprints_a"), 6)
	var stage := WorldView.new()
	add_child_autofree(stage)
	assert_null(stage.wash)
	assert_null(InkFx.ground(stage, "footprints", Vector3.ZERO, "track", 1))
	assert_null(InkFx.fly(stage, "smoke_loop", Vector3.ZERO, Vector3.ZERO, "ash"))


func test_variant_after_adding_more_areas() -> void:
	var fires: Array[Vector3] = []
	var old := Wash.collect({"oil":[[64,88]]}, fires, 1.0)
	var expanded := Wash.collect({"oil":[[63,86],[64,88]]}, fires, 1.0)
	assert_eq(old["oil/64/88/0"], expanded["oil/64/88/0"])
	assert_false(Wash.hot(Vector3.ZERO, fires, 10.))
	assert_false(Wash.surface_ok("mud", true, true))


func test_ground_cannot_loop_and_speed_must_be_positive() -> void:
	var config: Dictionary = ArcData.load_json(InkFx.FILE).duplicate(true)
	config.effects.footprints.loop = true
	config.effects.breath_loop.fps = 0
	ArcData.overlay[InkFx.FILE] = config
	var errors := InkFx.check()
	ArcData.overlay.erase(InkFx.FILE)
	InkFx.check()
	assert_eq(errors.size(), 2)


func test_end_of_fall_does_not_restart_the_guard() -> void:
	var id := "goblin_ravine"
	var original: Dictionary = Combat.combats[id]
	var info := original.duplicate(true)
	info.attacker = Combat.NOAH
	info.units = info.units.filter(func(u: Dictionary) -> bool: return u.id == "g_cutter")
	info.units[0].cell = [5,36]
	info.units[0].dir = 0
	Combat.combats[id] = info
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start(id)
	var view := WorldView.new()
	add_child_autofree(view)
	view.refresh()
	var victim: PersonFigure = view._units.g_cutter.figure
	view._play.assign([{"k":"hit","who":"noah","target":"g_cutter","fx":"blood","killed":true}])
	view._play_i = 0
	view._advance_play(0.)
	# В новой боевой системе перед атакой есть извлечение и разворот.
	for i: int in 120:
		if view.motion.event.get("k","") == "hit" and view.motion.contact > 0.: break
		victim._anim.advance(1./60.)
		view._advance_play(1./60.)
	assert_eq(view.motion.event.get("k",""), "hit")
	assert_gt(view.motion.contact,0.)
	view.motion.duration = maxf(view.motion.duration, 2.4)
	view._advance_play(view.motion.contact + .01)
	# На прежней отметке 1,3 с гоблин ещё оседает. Проверяем и эту
	# фазу, и первый кадр после конца выбранного варианта падения.
	var duration: float = PersonFigure.FallPose.SECONDS[victim.fall.clip_name]
	victim._anim.advance(1.3)
	view._process(.01)
	assert_true(victim._anim.is_playing())
	assert_eq(StringName(victim._anim.assigned_animation), victim.fall.clip_name)
	assert_true(view._units.g_cutter.node.is_visible_in_tree())
	victim._anim.advance(duration - 1.3 + 1./60.)
	view._process(.01)
	assert_true(view.motion.landed)
	assert_false(victim._anim.is_playing())
	assert_eq(StringName(victim._anim.assigned_animation), victim.fall.clip_name)
	view._process(.01)
	assert_false(victim._anim.is_playing())
	assert_eq(StringName(victim._anim.assigned_animation), victim.fall.clip_name)
	victim.freeze_fall({})
	assert_true(victim._dead)
	Combat.combats[id] = original
	WorldState.combat = {}
	Combat.showing = false


func test_wood_metal_and_skin() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var gear := preload("res://scenes/cast_equipment.gd").new()
	gear.name = "Equipment"
	actor.add_child(gear)
	gear.offhand = Node3D.new()
	gear.add_child(gear.offhand)
	gear.offhand.position.z = .38
	gear.offhand.scale = Vector3(.82,.82,1.)
	var front := Vector3(0,0,1.4)
	var hit := Strike.locate(actor,"armor",front,Vector3.ZERO)
	assert_eq(hit.surface,"wood")
	assert_almost_eq(hit.point.z,.528,.001)
	assert_eq(Plate.face(Vector3(.329,.15,.1)).surface,"rim")
	assert_eq(Strike.locate(actor,"armor",-front,Vector3.ZERO).surface,"steel")
	assert_eq(Strike.locate(actor,"blood",front,Vector3.ZERO).surface,"blood")
	gear.offhand.hide()
	assert_eq(Strike.locate(actor,"armor",front,Vector3.ZERO).surface,"steel")

func test_heavy_cut_is_not_a_hammer() -> void:
	assert_eq(Strike.material_for("blunt","heavy_axe"),"blood")
	assert_eq(Strike.material_for("blunt","hammer"),"blunt")
	assert_eq(Strike.material_for("armor","heavy_axe"),"armor")
	assert_eq(Strike.material_for("miss","sword"),"miss")


const Flare := preload("res://wash/flare.gd")


func test_oil_starts_at_the_closest_source_and_keeps_the_battle_cells() -> void:
	var flames: Array[Vector3]=[Vector3(1.,0.,1.),Vector3(8.,0.,6.)]
	assert_eq(Flare.cluster(flames,Vector3(1.,0.,1.4)),0)
	assert_eq(Flare.cluster(flames,Vector3(8.,0.,5.3)),1)
	assert_eq(Flare.cluster([],Vector3.ZERO),-1)
	assert_eq(Flare.envelope(0.,.43),0.)
	assert_gt(Flare.envelope(.17,.32),Flare.envelope(.17,1.4))
	assert_eq(Flare.envelope(.5,1.54),1.)
	var c:Dictionary={"id":"pool","oil":[[1,1],[2,1],[3,1]],"subdivision":4}
	var snapshot:=c.duplicate(true)
	var wanted:=Wash.collect(c,flames,1.55)
	assert_eq(wanted.size(),3)
	assert_eq_deep(c,snapshot)
	assert_true(wanted.has("oil/1/1/1"))
	var stage:=Node3D.new()
	add_child_autofree(stage)
	var light:=Flare.new()
	light.ignite(stage,stage,Vector3.ZERO,"oil",flames,.75)
	assert_eq(stage.get_child_count(),0)
	light.reset()


func test_landing_checks_the_water_at_each_body_part() -> void:
	var wash:=Wash.new()
	var site:=Wash.Basins.new()
	site.bed=Image.create_empty(12,12,false,Image.FORMAT_R8)
	site.bed.fill_rect(Rect2i(0,0,6,12),Color.WHITE)
	site.wet=1.
	wash.basins=site
	assert_gt(wash.landing(Vector3(.42,.18,.42)),.88)
	assert_eq(wash.landing(Vector3(1.54,.18,.42)),0.)
	site.wet=0.
	assert_eq(wash.landing(Vector3(.42,.18,.42)),0.)
	wash.scene_cue.free()
	wash.free()


func test_relight_uses_the_existing_jet_and_last_heat() -> void:
	var flames:=Flare.new()
	var jet:=MeshInstance3D.new()
	var fresh:=Node3D.new()
	add_child_autofree(jet)
	add_child_autofree(fresh)
	flames.spills.append({"key":"oil/6/4/1","node":jet,"group":2,"source":null,
			"heat":0.,"intensity":.37,"t":.86,"dying":.17})
	assert_false(flames.revive(fresh,"oil/6/3/1",2))
	assert_true(flames.revive(fresh,"oil/6/4/1",2))
	assert_eq(flames.spills.size(),1)
	assert_eq(flames.spills[0].dying,0.)
	assert_eq(flames.spills[0].heat,.37)
	assert_eq(flames.spills[0].source,fresh)
