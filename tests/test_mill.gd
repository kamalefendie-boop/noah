extends GutTest

const Camp = preload("res://scenes/levels/camp_test.gd")
const Cut = preload("res://scenes/levels/mill/building_cutaway.gd")
const Kit = preload("res://scenes/levels/mill/kit.gd")
const Scene: PackedScene = preload("res://scenes/levels/camp_test.tscn")
var camp: Camp


func before_each() -> void:
	camp = add_child_autofree(Scene.instantiate()) as Camp
	camp.set_process(false)


func test_layout_and_clearance() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Camp.LAYOUT))
	for row: Dictionary in layout.items:
		if row.id not in ["mill","mill_wheel","kitchen"]:
			continue
		var part: Cut = camp.objects[row.id] as Cut
		assert_not_null(part)
		assert_eq(part.extent*2.,Vector2(row["size"][0],row["size"][1]))
		assert_eq(part.peak,row.height)
		assert_false(part.surfaces.is_empty())
	var south: float = camp.mill.position.z+camp.mill.extent.y
	assert_gte(camp.wheel.position.z-camp.wheel.width*.5,south-.00001)
	assert_eq(camp.wheel.radius,2.5)
	assert_almost_eq(camp.wheel.rotor.global_position.x,camp.mill.gear.global_position.x,.0001)
	assert_eq(camp.wheel.rotor.global_position.y,camp.mill.gear.global_position.y)


func test_live_camp_mill_has_one_door_and_a_walkable_hall() -> void:
	TestKit.reset()
	var layout := preload("res://scenes/levels/camp_grid.gd").new()
	ArcData.overlay["map.json"] = layout.terrain
	Grid.build()
	var door := Vector2i(54,93)
	var wheel := Vector2i(57,101)
	var arrival := Grid.astar.get_id_path(Vector2i(66,88),wheel)
	var departure := Grid.astar.get_id_path(wheel,Vector2i(44,102))
	assert_true(door in arrival)
	assert_true(door in departure)
	for cell: Vector2i in [Vector2i(54,99),Vector2i(50,97),Vector2i(60,96),Vector2i(56,101)]:
		assert_false(Grid.astar.get_id_path(door,cell).is_empty(),str(cell))
	# Стены, лестница, ящики, жернов, лоток и само колесо.
	for cell: Vector2i in [Vector2i(53,93),Vector2i(55,93),Vector2i(47,97),Vector2i(61,97),
			Vector2i(54,102),Vector2i(50,95),Vector2i(49,99),Vector2i(58,99),
			Vector2i(60,99),Vector2i(58,103)]:
		assert_false(Grid.is_walkable(cell),str(cell))
	TestKit.reset()


func test_cutaway_and_steady_shadow() -> void:
	camp.inspect(Vector2(62.9,101.95),13.)
	assert_eq(camp.mill.state,Cut.State.WHOLE)
	camp.inspect(Vector2(48.65,89.01),7.)
	assert_eq(camp.mill.state,Cut.State.SCREEN)
	assert_eq(camp.mill.screen_cut,1.)
	assert_eq(camp.mill.inside_cut,0.)
	camp.inspect(Vector2(57.,98.),7.)
	assert_eq(camp.mill.state,Cut.State.INSIDE)
	assert_eq(camp.mill.inside_cut,1.)
	assert_eq(camp.mill.screen_cut,0.)
	var near: bool = false
	var far: bool = false
	for mat: ShaderMaterial in camp.mill.surfaces:
		assert_eq(mat.get_shader_parameter("rim"),.5)
		if mat.get_shader_parameter("near_wall"):
			near = true
		else:
			far = true
	assert_true(near and far)
	var copies: Array[Node] = camp.mill.find_children("FullShadow","MeshInstance3D",true,false)
	assert_eq(copies.size(),camp.mill.surfaces.size())
	for part: Node in copies:
		assert_same(part.mesh,part.get_parent().mesh)
		assert_eq(part.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for lamp: OmniLight3D in camp.mill.lamps:
		assert_eq(lamp.light_cull_mask,Kit.ROOM)
		assert_false(lamp.shadow_enabled)
	camp.inspect(Vector2(54.5,99.5),7.)
	var light_offset := camp.fill.global_position-camp.actor.global_position
	assert_true(camp.fill.visible)
	assert_gt(light_offset.z,0.)
	assert_lt(light_offset.length(),camp.fill.omni_range*.5)


func test_wheel_only_cuts_when_in_front_of_noah() -> void:
	var wheel := camp.wheel
	var view := Basis.from_euler(Vector3(-50.,45.,0.)*PI/180.).z
	var hall := Vector3(54.5,Camp.Mill.FLOOR_HEIGHT,99.5)
	wheel.follow(hall,view,1.,false)
	assert_eq(wheel.screen_cut,0.)
	var behind := wheel.global_position+Vector3(-1.,0.,-1.5)
	wheel.follow(behind,view,1.,false)
	assert_eq(wheel.screen_cut,1.)
	for mat: ShaderMaterial in wheel.surfaces:
		assert_lt(float(mat.get_shader_parameter("radius")),1.)
	wheel.follow(hall,view,1.,false)
	assert_eq(wheel.screen_cut,0.)


func test_noah_steps_onto_mill_paving_and_back() -> void:
	var door := camp.mill.position-Vector3.BACK*camp.mill.extent.y
	camp.inspect(Vector2(54.5,99.5),7.)
	assert_almost_eq(camp.actor.position.y,.065,.0001)
	camp.inspect(Vector2(door.x,door.z+Camp.Mill.FLOOR_INSET*.5),7.)
	assert_almost_eq(camp.actor.position.y,.0325,.0001)
	camp.inspect(Vector2(door.x,door.z-.5),7.)
	assert_eq(camp.actor.position.y,0.)


func test_canopy_transition_and_drive() -> void:
	camp.inspect(Vector2(67.,98.),7.)
	var under: Vector3 = camp.kitchen.global_position
	camp.kitchen.follow(under,camp.floor_view.camera.basis.z,.15)
	assert_almost_eq(camp.kitchen.inside_cut,.5,.001)
	camp.kitchen.follow(under,camp.floor_view.camera.basis.z,.15)
	assert_eq(camp.kitchen.inside_cut,1.)
	assert_false(camp.fill.visible)
	camp.set_phase(.4)
	assert_almost_eq(camp.wheel.rotor.rotation.z,.4,.0001)
	assert_almost_eq(camp.mill.gear.rotation.z,.4,.0001)
	assert_almost_eq(camp.mill.pinion.rotation.y,.6,.0001)
	assert_eq(camp.mill.pinion.rotation.y,camp.mill.runner.rotation.y)


func test_drive_and_tripods() -> void:
	var mill: Camp.Mill = camp.mill
	assert_eq(mill.gear.name,&"CamGear")
	assert_eq(mill.pinion.name,&"LanternPinion")
	assert_almost_eq(mill.gear.position.y-mill.pinion.position.y,Camp.Wheel.CONTACT,.0001)
	assert_eq(mill.runner.position.x,mill.pinion.position.x)
	assert_eq(mill.runner.position.z,mill.pinion.position.z)
	assert_false(camp.objects.has("cauldron"))
	var found: bool = false
	for mat: ShaderMaterial in camp.kitchen.surfaces:
		if mat.get_shader_parameter("iron"):
			found = true
			assert_false(mat.get_shader_parameter("near_wall"))
	assert_true(found)
	camp.set_phase(4.5)
	var ratio: float = float(Camp.Wheel.CAMS)/Camp.Wheel.PINS
	assert_true(mill.runner.basis.is_equal_approx(Basis(Vector3.UP,4.5*ratio)))
	assert_true(mill.gear.basis.is_equal_approx(camp.wheel.rotor.basis))


func test_cut_reversal_and_threshold() -> void:
	var mill: Camp.Mill = camp.mill
	var view: Vector3 = camp.floor_view.camera.basis.z
	var door: Vector3 = mill.position-Vector3.BACK*mill.extent.y
	mill.follow(door+Vector3.BACK*.06,view,.15)
	assert_almost_eq(mill.inside_cut,.5,.001)
	mill.follow(door-Vector3.BACK*.01,view,.15)
	assert_eq(mill.state,Cut.State.INSIDE)
	assert_eq(mill.inside_cut,1.)
	mill.follow(door-Vector3.BACK*.15,view,.15)
	assert_eq(mill.state,Cut.State.SCREEN)
	assert_almost_eq(mill.screen_cut+mill.inside_cut,1.,.001)
	mill.follow(door+Vector3.BACK*.12,view,.15)
	assert_eq(mill.inside_cut,1.)
	assert_eq(mill.screen_cut,0.)
