extends GutTest

const Motion = preload("res://scenes/field_motion.gd")
const Tip = preload("res://scenes/field_tip.gd")
const Awning = preload("res://scenes/field_awning.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
const STATES: Dictionary = {"brazier":["lit","tipped"], "stew":["full","spilled"],
		"guy_rope":["tight","cut"], "ford_rope":["tight","cut"]}


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	await wait_process_frames(2)
	TestKit.reset()


func _make(kind: String, state: String) -> FieldProp:
	WorldState.objects[kind] = state
	var prop := FieldProp.new()
	add_child_autofree(prop)
	prop.setup({"visual":kind, "id":kind, "cell":[0,0], "combat_actions":[{"rect":[1,0,4,5]}]})
	prop.set_process(false)
	return prop


func test_only_transition_animates_and_reload_never_restarts() -> void:
	for kind: String in STATES:
		var item: FieldProp = _make(kind, STATES[kind][0])
		assert_null(item._motion)
		WorldState.objects[kind] = STATES[kind][1]
		item._process(.12)
		assert_not_null(item._motion, kind)
		item._process(.1)
		assert_almost_eq(item._motion.elapsed, .22, .001)
		item._restored({"reason":"load"})
		assert_null(item._motion)
		var loaded: FieldProp = _make(kind, STATES[kind][1])
		loaded._process(.1)
		assert_null(loaded._motion, kind)
		assert_eq(item.get_child_count(), loaded.get_child_count())
		WorldState.objects[kind] = STATES[kind][0]
		item._process(.01)
		assert_null(item._motion)
		item.hide()
		WorldState.objects[kind] = STATES[kind][1]
		item._process(.01)
		assert_null(item._motion)


func test_fall_follows_embers_and_does_not_move_cell() -> void:
	var item: FieldProp = _make("brazier","lit")
	item.position = CombatGrid.center(Vector2i(5,5))
	var origin: Vector3 = item.position
	var bowl: MeshInstance3D = item.get_child(0)
	WorldState.combat["embers"] = [[5,9]]
	WorldState.objects.brazier = "tipped"
	item._process(Motion.SPILL_START)
	assert_gt(item.get_child(0).basis.y.z, .25)
	assert_true(item.get_child(0).get_node("Hot").visible)
	assert_not_null(item._glow)
	WorldState.combat["embers"] = []
	item._process(Tip.IMPACT-Tip.SPILL_START)
	assert_false(item.get_child(0).get_node("Hot").visible)
	item._process(.8)
	assert_null(item._motion)
	assert_null(item._glow)
	assert_eq(item.position, origin)
	assert_eq(bowl,item.get_child(0))
	assert_gt(bowl.basis.y.dot(Vector3.BACK),.90)
	assert_ne(bowl.mesh,Kit._meshes["brazier_tipped"])
	assert_ne(bowl.mesh,Kit._meshes["brazier"])
	var final: Transform3D = bowl.transform
	WorldState.combat["embers"] = [[5,9]]
	item._restored({})
	assert_true(item.get_child(0).transform.is_equal_approx(final))
	assert_null(item._motion)
	WorldState.combat.clear()


func test_pour_tips_body_and_leaves_hearth_in_place() -> void:
	var item: FieldProp = _make("stew","full")
	WorldState.combat["embers"] = []
	item.position = CombatGrid.center(CombatGrid.noah()) + Vector3.BACK
	WorldState.objects.stew = "spilled"
	item._process(.25)
	var pot: Painted = item.get_child(0)
	var hearth: Node3D = pot.find_child("Hearth", true, false)
	var body: Node3D = pot.find_child("Body", true, false)
	assert_lt(body.basis.y.x, -.1)
	assert_true(hearth.global_basis.is_equal_approx(Basis.IDENTITY))
	assert_true(pot.basis.x.is_equal_approx(Vector3.FORWARD))
	assert_false(item.get_child(1).visible)
	assert_gt(item._motion._jet.mesh.get_surface_count(), 0)
	item._process(Motion.Kettle.HIT-.25+.01)
	assert_false(pot.fill.visible)
	assert_false(pot.find_child("Ember",true,false).visible)
	assert_false(item.get_child(1).visible)
	item._process(Motion.Kettle.LAND - Motion.Kettle.HIT)
	assert_true(item.get_child(1).visible)
	assert_lt(item.get_child(1).scale.x, 1.)
	item._process(1.)
	assert_null(item._motion)
	assert_almost_eq(body.basis.y.y,Painted.TIPPED.basis.y.y,.001)
	assert_lt(body.position.x,0.)
	assert_almost_eq(item.get_child(1).position.z, 1.02, .001)
	WorldState.combat.clear()


func test_cloth_and_both_ropes_release_only_local_materials() -> void:
	for kind: String in ["ford_rope","guy_rope"]:
		var prop: FieldProp = _make(kind,"tight")
		var first: MeshInstance3D = prop.get_child(0)
		var shared: Material = first.get_surface_override_material(0)
		WorldState.objects[kind] = "cut"
		prop._process(.32)
		var coatings: Array[ShaderMaterial] = prop._motion._coats if kind == "ford_rope" else prop._awning.coats
		assert_gte(coatings.size(), 2)
		for coat: ShaderMaterial in coatings:
			assert_ne(coat, shared)
			assert_almost_eq(float(coat.get_shader_parameter("seconds")), .32, .001)
		prop._process(2.)
		assert_null(prop._motion)
		assert_eq(prop.get_child(0).get_surface_override_material(0), shared)
		if kind == "guy_rope":
			assert_eq(prop._awning.size,Vector2(5.,4.))
			assert_eq(prop._awning.front,Vector3(.5,0.,-.5))
			assert_eq(prop._awning.cloth.mesh,Kit._meshes["fallen_canvas"])
			assert_almost_eq(prop._awning.mast.basis.y.y,.024,.002)
		else:
			assert_eq(prop.get_child_count(), 4)
			assert_eq(first,prop.get_child(0))
			var far: Node3D = prop.get_child(1)
			for i: int in [2,3]:
				var part: MeshInstance3D = prop.get_child(i)
				assert_eq(part.mesh, Kit._meshes["ford_rope"])
				assert_true(part.basis.x.is_equal_approx(far.position))
				assert_eq(part.get_surface_override_material(0).get_shader_parameter("seconds"),Motion.FORD_REST)
			prop._restored({})
			assert_null(prop._motion)
			assert_eq(prop.get_child_count(), 4)
			assert_eq(prop.get_child(2).get_surface_override_material(0).get_shader_parameter("kind"),3)
			assert_eq(prop.get_child(3).get_surface_override_material(0).get_shader_parameter("kind"),6)


func test_cut_tether_leaves_post_and_short_end() -> void:
	var prop:=_make("tether","tied")
	assert_null(prop._motion)
	assert_eq(prop.get_child_count(),2)
	WorldState.objects.tether="cut"
	prop._process(.09)
	assert_not_null(prop._motion)
	assert_eq(prop.get_child_count(),3)
	assert_true(prop._motion._coats.size()>=2)
	prop._process(.68)
	assert_null(prop._motion)
	assert_eq(prop.get_child_count(),2)
	assert_eq(prop.get_child(1).mesh, Kit._meshes["ford_cut"])
	prop._restored({})
	assert_null(prop._motion)
	assert_eq(prop.get_child_count(),2)


func test_tripod_foot_and_rim_stay_grounded_without_sliding() -> void:
	for angle: int in range(0,360,15):
		var fall := Tip.new(deg_to_rad(angle))
		assert_gt(fall.angle,1.1)
		assert_lt(fall.angle,1.8)
		var error := 0.
		var drift := 0.
		for tick: int in 76:
			var time := tick/60.
			var at := fall.pose(time)
			var limit := INF
			for point: Vector2 in fall._profile:
				var p := at * (fall.direction*point.x + Vector3.UP*point.y)
				limit = minf(limit,p.y)
			error = maxf(error,absf(limit))
			if time>.05 and time<Tip.IMPACT:
				var toe := at * (fall.direction*fall.foot.x + Vector3.UP*fall.foot.y)
				drift = maxf(drift,absf(toe.dot(fall.direction)-fall.foot.x))
		assert_lt(error,.003,"выход из грунта или погружение, угол %d" % angle)
		assert_lt(drift,.001,"сдвиг опоры, угол %d" % angle)
		assert_lt(fall.lip(Tip.IMPACT).y,.11)
		assert_gt(fall.lip(.2).y,fall.lip(.4).y)


func test_fabric_and_post_occupy_opposite_sides_of_hem() -> void:
	var item := _make("guy_rope","tight")
	for rect: Rect2 in [Rect2(-.5,1.5,3,3),Rect2(-4,-.5,3,4),Rect2(1,-1,4,5),Rect2(-2,-5,4,4)]:
		item._rect = rect
		item._build()
		var tent := item._awning
		var pivot := tent.mast.position
		var fixed := tent.fixed.transform
		var start := tent.cloth.transform
		var min_gap := INF
		for tick: int in 60:
			tent.pose(tick/30.)
			for h: float in [0.,1.,2.12]:
				var p := tent.mast.transform * (Vector3.UP*h)
				min_gap = minf(min_gap,(tent.front-p).dot(tent.across))
		assert_gte(min_gap,.10)
		assert_eq(tent.mast.position,pivot)
		assert_eq(tent.fixed.transform,fixed)
		assert_eq(tent.cloth.transform,start)
		var final := tent.mast.transform
		item._shown = "cut"
		item._build()
		assert_true(item._awning.mast.transform.is_equal_approx(final))
		assert_eq(item._awning.cloth.transform,start)
		assert_eq(item._awning.coats[0].get_shader_parameter("seconds"),Awning.REST)
		item._shown = "tight"


func test_serving_leaves_the_ladle_and_vegetables_on_the_ground() -> void:
	var item := _make("stew","full")
	var pot: Painted = item.get_child(0)
	var whole := pot.fill.mesh
	WorldState.objects.stew = "spilled"
	item._process(.25)
	var spoon: MeshInstance3D = pot.get_node("Ladle")
	var roots: MeshInstance3D = pot.get_node("Roots")
	for surface: int in whole.get_surface_count():
		var total := 0
		for part: MeshInstance3D in [spoon,roots,pot.fill]:
			var count: int = (part.mesh as ArrayMesh).surface_get_array_index_len(surface)
			assert_gt(count,0)
			total += count
		assert_eq(total,(whole as ArrayMesh).surface_get_array_index_len(surface))
	var air := spoon.transform * Motion.Serving.SPOON
	item._process(1.0)
	assert_gt(air.y,.60)
	var rest := spoon.transform * Motion.Serving.SPOON
	assert_almost_eq(rest.y,.042,.001)
	assert_gt(absf(rest.z),.45)
	var end := roots.transform
	var last := spoon.transform
	item._restored({})
	assert_true(item.get_child(0).get_node("Ladle").transform.is_equal_approx(last))
	assert_true(item.get_child(0).get_node("Roots").transform.is_equal_approx(end))


func test_full_kettle_uses_water_and_does_not_spawn_food_or_a_second_cloud() -> void:
	var item := _make("stew","full")
	item.setup({"visual":"stew","id":"stew","cell":[3,3],"combat_actions":[{"id":"tip","state":"spilled","area":"smoke"}]})
	assert_true(item._boiling)
	var pot: Painted = item.get_child(0)
	assert_not_null(pot.fill.get_active_material(0))
	assert_false(pot.find_child("Fill",true,false).visible)
	WorldState.objects.stew = "spilled"
	item._process(.23)
	assert_null(item._motion._serving)
	assert_true(item._motion._broth.get_shader_parameter("boiling"))
	var plane: Vector3 = pot.fill.get_active_material(0).get_shader_parameter("section")
	assert_almost_eq(plane.z,.69*plane.x-.326*plane.y+.012,.001)
	assert_eq(pot.fill.scale,Vector3.ONE)
	assert_true(pot.fill.basis.y.is_equal_approx(Vector3.UP))
	item._process(1.0)
	assert_false(pot.has_node("Roots"))
	assert_false(pot.has_node("Ladle"))
	assert_not_null(item.get_child(1).get_active_material(0))
	assert_false(pot.fill.visible)
	item._restored({})
	assert_null(item._motion)
	assert_false(item.get_child(0).has_node("Ladle"))
	# Дожидаемся выгрузки обоих старых котлов, пока GUT ловит ошибки рендера.
	await wait_process_frames(2)
	assert_null(item._motion)


func test_brazier_follows_push_even_if_old_embers_or_oil_are_behind_noah() -> void:
	var pos := Vector3(10.5,0.,10.5)
	var battle := {"units":{},"subdivision":1,"embers":[[7,10,4],[8,10,4],[10,14,4],[11,10,5]]}
	for d: Vector2i in WorldState.DIRS:
		WorldState.noah_x = 10-d.x
		WorldState.noah_y = 10-d.y
		var facing := Tip.heading(pos,battle,true)
		var forward := Vector3(d.x,.0,d.y).normalized()
		assert_true(Vector3.LEFT.rotated(Vector3.UP,facing).is_equal_approx(forward))
		var bowl := Tip.new(facing)
		assert_gt(forward.dot(bowl.lip(.36)),.4)
	var first := Tip.heading(pos,battle,false)
	battle.embers.reverse()
	assert_almost_eq(Tip.heading(pos,battle,false),first,.001)
	assert_eq(Tip.heading(pos,{},false),0.)


func test_spout_follows_the_lowest_rim_for_all_push_directions() -> void:
	var sample := Vector3.ZERO
	for i: int in 8:
		var item := _make("stew","full")
		var pot: Painted = item.get_child(0)
		item._yaw = PI*.25*i
		item._motion = Motion.new()
		item._tip_stew(pot)
		item._motion.advance(.205)
		var spout: Vector3 = item._motion._broth.get_shader_parameter("lip")
		var liquid := pot.fill.position+Vector3.UP*.628
		if i == 0:
			sample = spout - item._motion._body.position
		assert_true(sample.is_equal_approx(spout - item._motion._body.position))
		assert_lt(spout.x,liquid.x)
		assert_almost_eq(spout.z,0.,.001)
		assert_true((pot.basis * spout).dot(-pot.basis.x) > .39)
		var path := item._motion._kettle
		var end := path.tilt(path.angle(Motion.Kettle.REST))*Transform3D(path.spin,Vector3.ZERO)
		item._motion.advance(Motion.Kettle.REST)
		assert_true(item._motion._body.transform.is_equal_approx(end))


func test_kettle_rolls_on_its_feet_without_spinning_or_floating() -> void:
	# Здесь достаточно исходной геометрии котла. Подготовка материалов,
	# движение в сцене и совпадение с конечной позой проверены выше.
	var model := Painted.MODELS["stew_cauldron"].instantiate() as Node3D
	autofree(model)
	var body := model.find_child("Body",true,false) as MeshInstance3D
	for i: int in 8:
		var yaw := i*PI*.25
		var kettle := Motion.Kettle.new(body,yaw)
		var worst := .0
		var speed := .0
		var last := .0
		var prev_x := .0
		for f: int in 61:
			var now := f*Motion.Kettle.HIT/60.
			var turn := kettle.angle(now)
			var tilt := kettle.tilt(turn)
			var h := INF
			for p: Vector2 in kettle._profile:
				h = minf(h,(tilt*Vector3(-p.x,p.y,0.)).y)
			worst = maxf(worst,absf(h+kettle._floor))
			assert_lte(tilt.origin.x,prev_x+.0001)
			prev_x = tilt.origin.x
			assert_gte(turn,last)
			if f == 15: speed = turn-last
			if f == 60: assert_gt(turn-last,speed*2.)
			last = turn
		assert_lt(worst,.001)
		var end := kettle.tilt(kettle.angle(Motion.Kettle.REST))*Transform3D(kettle.spin,Vector3.ZERO)
		var axis := Basis(Vector3.UP,yaw)*Vector3.BACK
		assert_true((Basis(Vector3.UP,yaw)*end.basis*axis).is_equal_approx(axis))



func test_impact_timing_and_rest_do_not_depend_on_frame_rate() -> void:
	var hit := Tip.new(PI*.25)
	var first := hit.pose(Tip.IMPACT*.25).basis.y.angle_to(Vector3.UP)
	var tail := hit.pose(Tip.IMPACT*.75).basis.y.angle_to(Vector3.UP)
	assert_gt(hit.angle-tail,first*1.8)
	for rate: int in [15,30,60,120]:
		for kind: String in ["brazier","stew"]:
			var item: FieldProp = _make(kind,STATES[kind][0])
			WorldState.objects[kind] = STATES[kind][1]
			var time := .0
			var previous := .0
			var impact := .0
			var expected := Tip.IMPACT if kind == "brazier" else Motion.Kettle.HIT
			var stop := Tip.REST if kind == "brazier" else Motion.Kettle.REST
			while time < stop+.1:
				item._process(1./rate)
				time += 1./rate
				var part: Node3D = item.get_child(0) if kind=="brazier" else item.get_child(0).find_child("Body",true,false)
				var angle := part.basis.y.angle_to(Vector3.UP)
				if impact == .0 and item._motion != null:
					# Жаровня опирается на обод до пика отскока, а котёл
					# в момент контакта сразу меняет направление вращения.
					if kind=="brazier" and angle >= item._motion._tip.angle-.00001:
						impact = time
					elif kind=="stew" and angle < previous:
						impact = time-1./rate
				previous = angle
				if item._motion == null: break
			assert_almost_eq(impact,expected,1./rate+.001)
			assert_almost_eq(time,stop,1./rate+.001)
			assert_null(item._motion)


func test_held_last_frame_keeps_the_old_life_until_the_view_is_released() -> void:
	var item := _make("brazier","lit")
	WorldState.objects.brazier = "tipped"
	item._process(.38)
	var bowl := item.get_child(0) as MeshInstance3D
	var saved := bowl.transform
	var stage := WorldView.new()
	autofree(stage)
	item._view = stage
	stage.held = true
	item._process(.16)
	assert_true(bowl.transform.is_equal_approx(saved),"удержанный кадр продолжил падение")
	WorldState.objects.brazier = "lit"
	item._restored({"reason":"death"})
	item._process(.05)
	assert_same(bowl,item.get_child(0),"в старом кадре уже другая жизнь")
	stage.held = false
	item._process(.05)
	assert_eq(item._shown,"lit")
	assert_null(item._motion)
	assert_not_null(item._glow)
	assert_true(item.get_child(0).transform.is_equal_approx(Transform3D.IDENTITY))
	item._view = null


func test_tether_does_not_point_at_an_unseen_or_missing_captive() -> void:
	var prop := _make("tether","tied")
	var line := prop.get_child(1) as MeshInstance3D
	assert_false(line.visible,"отрезок в пустую клетку")
	line.visible = true
	line.rotation.y = .42
	prop._process(.01)
	assert_false(line.visible,"сохранилась привязка к предыдущей цели")
	assert_true(prop.get_child(0).visible)
	line.show()
	line.scale.x = 1.38
	var at := line.transform
	WorldState.objects.tether = "cut"
	prop._process(.01)
	assert_same(prop.get_child(1),line)
	assert_true(line.transform.is_equal_approx(at))
	prop._process(.75)
	assert_null(prop._motion)
	assert_eq(prop.get_child_count(),2)


func test_fast_replay_never_leaves_a_live_motion_behind() -> void:
	assert_false(Replay.active)
	for kind: String in STATES:
		var item := _make(kind,STATES[kind][0])
		Replay.active = true
		WorldState.objects[kind] = STATES[kind][1]
		item._process(1./60.)
		assert_eq(item._shown,STATES[kind][1])
		assert_null(item._motion,"ускоренный показ уже разложил эффекты: "+kind)
		Replay.active = false
		item._process(.02)
		assert_null(item._motion,kind)
		WorldState.objects[kind] = STATES[kind][0]
		item._process(.02)
		WorldState.objects[kind] = STATES[kind][1]
		item._process(.17)
		assert_not_null(item._motion)
		Replay.active = true
		item._process(.01)
		assert_null(item._motion,"переход на повтор в середине движения: "+kind)
		Replay.active = false
		item._process(.02)
		assert_null(item._motion)
		if kind == "brazier":
			assert_null(item._glow)
			assert_false(item.get_child(0).get_node("Hot").visible)
		if kind == "stew":
			assert_false(item.get_child(0).fill.visible)
			assert_true(item.get_child(1).visible)


func test_first_spill_waits_for_tilt_and_floor_contact() -> void:
	for degrees: int in range(0,360,45):
		var fall := Tip.new(deg_to_rad(degrees))
		assert_gt(rad_to_deg(fall.pose(Tip.SPILL_START).basis.y.angle_to(Vector3.UP)),40.)
		assert_lt(Tip.SPILL_START,Tip.IMPACT)
	var prop := _make("stew","full")
	prop.setup({"visual":"stew","id":"stew","cell":[3,3],"combat_actions":[{"id":"tip","state":"spilled","area":"smoke"}]})
	WorldState.objects.stew = "spilled"
	const K = Motion.Kettle
	prop._process(K.POUR-.01)
	var pour := prop._motion
	assert_false(pour._jet.visible)
	assert_false(pour._puddle.visible)
	assert_null(pour._splash)
	assert_gt(rad_to_deg(pour._kettle.angle(K.POUR)),40.)
	prop._process(.02)
	assert_true(pour._jet.visible)
	prop._process(K.LAND-K.POUR-.02)
	assert_false(pour._puddle.visible)
	assert_null(pour._splash)
	prop._process(.02)
	assert_true(pour._puddle.visible)
	assert_eq(pour._splash != null,InkFx.can_show() and not Settings.calm_flashback_on())
	var first := pour._kettle.packet(K.POUR,K.LAND)
	assert_almost_eq(first.y,.029,.001)
	assert_almost_eq(pour._puddle.position.x,first.x,.06)
	var a := pour._kettle.packet(.57,.64)
	var b := pour._kettle.packet(.77,.84)
	assert_gt(a.w,b.w)
	assert_gt(pour._kettle.lip(.57).x-a.x,pour._kettle.lip(.77).x-b.x)
	assert_true(pour._kettle.stream(.69)[0].w>0.)
	assert_almost_eq(pour._kettle.stream(K.END_STREAM)[-1].w,0.,.0001)
	prop._process(K.REST)
	assert_null(prop._motion)


func test_steam_covers_the_full_smoke_area_and_preserves_old_clouds() -> void:
	var prop := FieldProp.new()
	autofree(prop)
	var at := Vector2i(8,8)
	var combat := {"subdivision":4}
	var areas := {}
	var spots := CombatGrid.area(at,combat)
	for spot: Vector2i in Array(spots) + [at+Vector2i(10,0)]:
		var cloud := Node3D.new()
		add_child_autofree(cloud)
		areas["smoke/%d/%d/0" % [spot.x,spot.y]] = cloud
	var old: Node3D = areas["smoke/7/7/0"]
	prop._earlier[old.get_instance_id()] = true
	prop._catch_steam(areas,at,combat)
	assert_eq(prop._steam.size(),spots.size()-1)
	assert_false(prop._steam.has(old))
	assert_false(prop._steam.has(areas["smoke/18/8/0"]))
	assert_eq(prop._steam[areas["smoke/8/8/0"]],Motion.Kettle.LAND)
	assert_gt(prop._steam[areas["smoke/9/9/0"]],Motion.Kettle.LAND)
	prop._time_steam(Motion.Kettle.LAND-.01)
	assert_true(old.visible)
	var center: Node3D = areas["smoke/8/8/0"]
	assert_false(center.visible)
	assert_eq(center.process_mode,Node.PROCESS_MODE_DISABLED)
	prop._time_steam(Motion.Kettle.LAND)
	assert_true(center.visible)
	assert_eq(center.process_mode,Node.PROCESS_MODE_INHERIT)
	assert_false(areas["smoke/9/9/0"].visible)
	prop._release_steam()
	for cloud: Node3D in areas.values():
		assert_true(cloud.visible)
		assert_eq(cloud.process_mode,Node.PROCESS_MODE_INHERIT)


func test_rain_cools_each_coal_only_after_its_first_landing() -> void:
	const Ash = preload("res://wash/cinders.gd")
	var bit := {"delay":.02,"span":.35,"salt":.4,"spin":2.,"spark":false}
	var later := bit.duplicate()
	later.delay += .22
	assert_eq(Ash.ember_data(bit,.30,1.).a,0.)
	assert_almost_eq(Ash.ember_data(bit,.54,1.).a,.5,.01)
	assert_eq(Ash.ember_data(later,.54,1.).a,0.)
	assert_eq(Ash.ember_data(bit,2.46,1.).a,1.)
	assert_eq(Ash.ember_data(later,2.46,1.).a,1.)
