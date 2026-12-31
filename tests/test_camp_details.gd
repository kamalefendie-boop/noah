extends GutTest

const Details = preload("res://scenes/levels/paint_probe/camp_details.gd")
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const Prop = preload("res://scenes/levels/camp/prop.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Camp = preload("res://scenes/levels/live_camp.gd")
const Traces = preload("res://scenes/afterlife/camp.gd")
const LEVEL: PackedScene = preload("res://scenes/levels/live_camp.tscn")


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	TestKit.reset()
	Thoughts.clear()


func _clearance(point: Vector2, rect: Rect2) -> float:
	return point.distance_to(point.clamp(rect.position,rect.end))


func test_legs_on_rug_supports_and_brazier_on_earth() -> void:
	var bounds := Prop.TABLE_RUG
	for x: float in [-.71,.71]:
		for z: float in [-.34,.34]:
			var foot := Vector2(Prop.TABLE.x+x,Prop.TABLE.z+z)
			assert_true(bounds.grow(-.055).has_point(foot),"Ножка на ткани")
	assert_gt(_clearance(Vector2.ZERO,bounds),.105,"Столб")
	assert_gt(_clearance(Vector2(-1.19,.65),bounds),.041,"Занавесь")
	for i: int in 3:
		var foot := Horst.BRAZIER+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3.)*.25
		assert_gt(_clearance(Vector2(foot.x,foot.z),bounds),.024,"Жаровня")
	var box := Rect2(Horst.CHEST-Vector2(.36,.43),Vector2(.72,.86))
	for i: int in 2:
		assert_gt(_clearance(Horst.BARRELS[i],box),.388-.065*i,"Обруч и ящик")


func test_tent_details_follow_the_household_and_not_spawn_order() -> void:
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_porches/")
	add_child_autofree(game)
	Clock.running = false
	var traces := game.view().get_node("CampTraces") as Traces
	var stage := game.view().get_node("CampBackdrop")
	_check_wheels(stage)
	var room: Variant = stage.horst_ink
	var rug := stage.pavilion.get_node("TableRug") as MeshInstance3D
	var rect := Prop.TABLE_RUG
	assert_eq(Vector2(rug.position.x,rug.position.z),rect.get_center())
	assert_eq(room.ink[rug].get_shader_parameter("rug_bounds"),
			Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	var noon := Clock.time_to_step(2,13,0)
	var night := Clock.time_to_step(2,23,0)
	traces._update_day(noon)
	assert_gt(traces.homes.size(),0)
	for home: Dictionary in traces.homes:
		assert_false(home.lit.visible)
		assert_true(home.dark.visible)
		var id: String = home.tent.tent_id
		assert_true(Details.PROPS.has(id),id)
		var footprints: Array[AABB] = []
		for item: MeshInstance3D in home.things.get_children():
			if item.mesh is PlaneMesh:
				continue
			var bounds := item.transform * item.get_aabb()
			assert_gt(bounds.position.z,.80,id)
			assert_lt(bounds.end.z,home.tent.half_width,id)
			for other: AABB in footprints:
				assert_false(bounds.intersects(other),id)
			footprints.append(bounds)
		assert_eq(footprints.size(),2,id)
		for thing: String in Details.PROPS.get(id,[]):
			assert_true(Kit.has(thing),thing)
	traces._update_day(night)
	var lamps := 0
	for home: Dictionary in traces.homes:
		if home.tent.tent_id not in Details.LANTERNS:
			assert_false(home.lit.visible)
			continue
		lamps += 1
		assert_true(home.wick.is_visible_in_tree())
		assert_false(home.dark.visible)
		assert_true(home.wick is SpotLight3D)
		assert_true((-home.wick.global_basis.z).is_equal_approx(Vector3.DOWN))
		var local: Vector3 = home.tent.to_local(home.wick.global_position)
		if home.tent.tent_id=="convoy_tent_1":
			assert_almost_eq(local.x*home.tent.door,home.tent.half_length+.19,.001)
			assert_lt(local.z,home.lit.position.z-.23)
		else:
			assert_gt(local.x*home.tent.door,home.tent.half_length+.35)
		assert_gt(home.layers.size(),0)
		var reflection: Vector4 = home.layers[0].get_shader_parameter("porch_light")
		assert_eq(reflection.w,1.)
		assert_eq(Vector3(reflection.x,reflection.y,reflection.z),home.wick.global_position)
		home.people = ["missing_owner"]
	assert_gt(lamps,0)
	WorldState.dead_at["missing_owner"] = {"step":night}
	WorldState.npcs["missing_owner"] = {"out":"dead"}
	traces._update_day(night)
	for home: Dictionary in traces.homes:
		if home.wick != null:
			assert_false(home.wick.is_visible_in_tree())
			assert_true(home.dark.visible)
			assert_eq(home.layers[0].get_shader_parameter("porch_light").w,0.)
	WorldState.npcs.erase("missing_owner")
	WorldState.dead_at.erase("missing_owner")
	traces._update_day(night)
	for home: Dictionary in traces.homes:
		if home.wick != null:
			assert_true(home.wick.is_visible_in_tree())


# Зазор до внешнего цилиндра обода с учётом угла поворота передней оси.
func _check_wheels(stage: Node) -> void:
	var cart: Prop = stage.objects.cart_2
	for index: int in [1,2]:
		var barrier: Prop = stage.objects["cheval_%d"%index]
		var sign_x := 1. if index==2 else -1.
		var radius := .405 if index==2 else .55
		var axle := cart.front_axis if index==2 else Vector2.DOWN
		var across := Vector3(axle.x,0.,axle.y)
		var clearance := INF
		for step: int in 101:
			var z := Prop.BARRIER_HALF * (step*.02-1.)
			var point := cart.to_local(barrier.to_global(Vector3(0.,.564,z)))
			var d := point - Vector3(1.22*sign_x,radius,0.)
			var rim := maxf(0.,d.slide(across).length()-radius-.004)
			var side := maxf(0.,absf(absf(d.dot(across))-.79)-.055)
			clearance = minf(clearance,Vector2(side,rim).length()-.078)
		assert_gt(clearance,.10,"Перекладина у колеса %d"%index)
