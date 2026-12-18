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
		if row.id not in ["mill","mill_wheel","kitchen","cauldron"]:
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
	var pot: Camp.Kitchen = camp.objects["cauldron"] as Camp.Kitchen
	for part: Camp.Kitchen in [pot,camp.kitchen]:
		var found: bool = false
		for mat: ShaderMaterial in part.surfaces:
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
