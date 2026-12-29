extends GutTest
const Storm := preload("res://weather/storm.gd")
const Portable := preload("res://weather/carried.gd")
const Front := preload("res://weather/front.gd")
const Tent := preload("res://scenes/levels/tent/shell.gd")
const Pools := preload("res://weather/basins.gd")


func before_each() -> void:
	TestKit.reset()


func test_flash_has_a_single_crest_and_suppression() -> void:
	var rain := Vector4.ONE
	var t := 6.544
	assert_eq(Storm.pulse(t,Vector4.ZERO,1,false),Vector4.ZERO)
	assert_eq(Storm.pulse(t,rain,1,false).z,1.)
	assert_eq(Storm.pulse(t,rain,5,false).z,0.)
	assert_eq(Storm.pulse(t,rain,1,true).z,0.)
	assert_eq(Storm.pulse(t+.7,rain,1,false).z,0.)
	assert_gt(Storm.pulse(t-1.,rain,1,false).y,.1)
	assert_eq(Storm.pulse(t-1.,rain,1,false).z,0.)
	var first := Storm.pulse(t,rain,1,false)
	Storm.pulse(t+55.,rain,1,false)
	assert_eq(Storm.pulse(t,rain,1,false),first)


func test_weather_front_really_produces_storms_and_lulls() -> void:
	var strikes := 0
	var last := -100.
	var spacing := true
	var mark := WorldState.fingerprint()
	for i: int in 33600:
		var t := i*.05
		if Storm.pulse(t,Front.sky(t),1,false).z > .75 and t-last>1.:
			spacing = spacing and t-last>8.
			last = t
			strikes += 1
	assert_true(spacing)
	assert_gt(strikes,1)
	assert_lt(strikes,30)
	assert_eq(mark,WorldState.fingerprint())


func test_tilted_roof_and_eaves_match_shell() -> void:
	var tent := Tent.new()
	add_child_autofree(tent)
	tent.position = Vector3(6.,0.,6.)
	tent.rotation.y = PI*.5
	var mask := Storm.roofs({"shelter":tent},Vector2i(12,12))
	assert_gt(mask.get_pixel(36,36).r,.25)
	assert_gt(mask.get_pixel(36,48).r,.25)
	assert_eq(mask.get_pixel(47,36).r,0.)
	assert_gt(mask.get_pixel(47,36).g,.05)
	assert_eq(mask.get_pixel(54,36).g,0.)
	var wet := Pools.new()
	wet.bed = Image.create_empty(72,72,false,Image.FORMAT_R8)
	wet.bed.fill(Color.WHITE)
	wet.roofs = mask
	wet.wet = 1.
	assert_eq(wet.level(tent.position),0.)
	assert_gt(wet.level(tent.position+Vector3.RIGHT*3.),.95)


func test_gutter_is_only_on_low_end_and_rubble_has_sky() -> void:
	var e := Vector2(1.6,2.8)
	assert_gt(Storm.profile("cart_1",Vector2.ZERO,e,1.8).x,1.6)
	assert_almost_eq(Storm.profile("cart_4",Vector2(1.,.77),e,1.8).y,1.092,.001)
	assert_gt(Storm.profile("kitchen",Vector2(1.9,0.),e,2.4).y,2.)
	assert_eq(Storm.profile("kitchen",Vector2(-1.9,0.),e,2.4).y,0.)
	assert_eq(Storm.profile("mill",Vector2(4.,2.),Vector2(7.,5.),7.),Vector2.ZERO)
	assert_gt(Storm.profile("mill",Vector2(-6.,-2.),Vector2(7.,5.),7.).x,4.)
	assert_eq(Storm.profile("captain_pavilion",Vector2(3.,3.),e,4.5),Vector2.ZERO)


func test_light_dies_at_daybreak() -> void:
	assert_eq(Portable.brightness(4.,0.,false),0.)
	assert_gt(Portable.brightness(4.,1.,true),Portable.brightness(4.,1.,false))
	assert_gt(Portable.brightness(4.,1.,false),.55)
	assert_true(Senses._item_lights.has("lantern"))

class CarrierView extends Node3D:
	var _people: Dictionary = {}
	var load_in_hands: Dictionary
	var noah := Node3D.new()


func test_two_carriers_follow_their_models_and_leave_no_light_after_hiding() -> void:
	var view := CarrierView.new()
	add_child_autofree(view)
	view.add_child(view.noah)
	var vessel := MeshInstance3D.new()
	view.noah.add_child(vessel)
	vessel.position = Vector3(.3,.85,0.)
	view.load_in_hands = {"thing":vessel,"item":"lantern"}
	WorldState.items["hands"] = "lantern"
	var code := str(Senses._npc_lights.keys().front())
	WorldState.npcs[code].states.awake = 1
	WorldState.npcs[code].out = ""
	var guard := Node3D.new()
	view.add_child(guard)
	var sk := Skeleton3D.new()
	guard.add_child(sk)
	sk.add_bone("LeftHand")
	sk.add_bone("LeftMiddleProximal")
	guard.position = Vector3(2.,0.,1.)
	view._people[code] = {"node":guard,"figure":{"skeleton":sk}}
	var lights := Portable.new()
	lights.setup(view,view)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/map_air.gdshader")
	var mark := WorldState.fingerprint()
	lights.update(2.,1.,Vector4.ZERO,mat)
	assert_eq(mat.get_shader_parameter("carried_count"),2)
	assert_true(lights.lights[0].shadow_enabled)
	assert_true(lights.sticks[code].visible)
	view.noah.position.x += 1.
	var x := lights.points[0].x
	guard.hide()
	lights.update(3.,1.,Vector4.ZERO,mat)
	assert_almost_eq(lights.points[0].x,x+1.,.001)
	assert_false(lights.lights[1].visible)
	assert_false(lights.sticks[code].visible)
	vessel.hide()
	lights.update(4.,1.,Vector4.ZERO,mat)
	assert_eq(mat.get_shader_parameter("carried_count"),0)
	assert_eq(lights.points[0],Vector4.ZERO)
	assert_false(lights.lights[0].visible)
	assert_eq(mark,WorldState.fingerprint())


func test_runoff_is_pooled_and_cannot_float_after_the_roof_opens() -> void:
	var front := Front.new()
	var roof := preload("res://scenes/levels/mill/kitchen.gd").new()
	add_child_autofree(roof)
	front.awning = roof
	front.threads = front.runoff(Vector2(1.6,2.8),2.4)
	roof.add_child(front.threads)
	front.shower = MultiMeshInstance3D.new()
	roof.add_child(front.shower)
	front.layer = ShaderMaterial.new()
	front.layer.shader = preload("res://shaders/map_air.gdshader")
	front.preview = 1.
	front.update(3.,1.,1.)
	assert_true(front.threads.visible)
	var first := front.threads.mesh
	assert_eq(first.get_surface_count(),1)
	assert_lt(first.get_aabb().size.x,.15)
	roof.inside_cut = 1.
	front.update(4.,1.,1.)
	assert_false(front.threads.visible)
	roof.inside_cut = 0.
	front.update(5.,1.,1.)
	assert_eq(front.threads.mesh,first)
	front.preview = 0.
	front.update(6.,1.,1.)
	assert_false(front.threads.visible)
