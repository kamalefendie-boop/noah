extends GutTest

const Air = preload("res://scenes/levels/map_air.gd")
const Grove = preload("res://scenes/levels/forest/forest.gd")


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func test_no_direct_rays_at_night_and_morning_mist_disperses() -> void:
	for curve: Array in [Air.MIST,Air.SUN]:
		assert_eq(curve.size(),Air.HOURS.size())
		assert_eq(curve.front(),curve.back())
		var largest := 0.
		var last := Air.weight(curve,24.)
		for tick: int in Clock.STEPS_PER_DAY:
			var now := Air.weight(curve,Air.Cycle.hour_at(tick))
			largest = maxf(largest,absf(last-now))
			last = now
		assert_lt(largest,.004)
	assert_eq(Air.weight(Air.SUN,23.),0.)
	assert_gt(Air.weight(Air.SUN,9.),.5)
	assert_gt(Air.weight(Air.MIST,7.),Air.weight(Air.MIST,13.)*4.)


func test_crowns_follow_the_placed_trees_without_map_wrap() -> void:
	var a := Grove.Branch.new()
	a.foot = Vector3(.5,0.,.5)
	a.radius = 3.4
	var b := Grove.Branch.new()
	b.foot = Vector3(12.5,0.,14.5)
	b.radius = 1.4
	var mask := Air.canopy({Vector2i.ZERO:[a,b]},Vector2i(16,16))
	assert_eq(mask.get_size(),Vector2i(16,16)*Air.RES)
	assert_eq(mask.get_pixel(1,1).r,1.)
	assert_eq(mask.get_pixel(12*Air.RES+1,14*Air.RES+1).r,1.)
	assert_eq(mask.get_pixel(15*Air.RES,0).r,0.)
	assert_eq(mask.get_pixel(7*Air.RES,7*Air.RES).r,0.)


func test_light_shelter_pause_and_rewind_are_visual_only() -> void:
	var air := Air.new()
	var fill := OmniLight3D.new()
	var hearth := OmniLight3D.new()
	add_child_autofree(fill)
	add_child_autofree(hearth)
	add_child_autofree(air)
	air.indoors = fill
	air.fires.append(hearth)
	air.paint.shader = Air.Ink
	air.set_process(false)
	fill.hide()
	hearth.light_energy = 4.
	hearth.position = Vector3(7,.85,9)
	WorldState.step = Clock.time_to_step(2,7,0)
	var original := WorldState.fingerprint()
	air._process(1.)
	var saved: Vector4 = air.paint.get_shader_parameter("climate")
	var at: Vector2 = air.paint.get_shader_parameter("air")
	var lamp: Vector4 = air.paint.get_shader_parameter("hearth_a")
	assert_eq(lamp,Vector4(7,.85,9,4))
	air._process(.5)
	assert_eq(at,air.paint.get_shader_parameter("air"))
	assert_eq(WorldState.fingerprint(),original)
	WorldState.step = Clock.time_to_step(2,23,0)
	hearth.hide()
	fill.show()
	air._process(1.)
	var night: Vector4 = air.paint.get_shader_parameter("climate")
	assert_eq(night.y,0.)
	assert_eq(night.z,1.)
	lamp = air.paint.get_shader_parameter("hearth_a")
	assert_eq(lamp.w,0.)
	assert_eq(air.exposure,0.)
	WorldState.step = Clock.time_to_step(2,7,0)
	fill.hide()
	air._process(1.)
	assert_eq(air.paint.get_shader_parameter("climate"),saved)
	assert_eq(air.exposure,1.)
	assert_eq(WorldState.fingerprint(),original)


func test_spit_uses_its_own_shadow_anchor_even_without_main_fire() -> void:
	var air := Air.new()
	var kitchen := Node3D.new()
	var lamp := OmniLight3D.new()
	var indoors := OmniLight3D.new()
	add_child_autofree(air)
	add_child_autofree(kitchen)
	add_child_autofree(indoors)
	indoors.hide()
	air.indoors = indoors
	air.paint.shader = Air.Ink
	air.set_process(false)
	kitchen.add_child(lamp)
	kitchen.position = Vector3(97.,0.,89.)
	air.bind_hearths({"small_fire": kitchen})
	lamp.position = Vector3(.05,.85,.02)
	WorldState.step = Clock.time_to_step(2,23,0)
	air._process(.1)
	var anchor: Vector2 = air.paint.get_shader_parameter("spit_pit")
	var small: Vector4 = air.paint.get_shader_parameter("hearth_b")
	assert_eq(anchor, Vector2(97.,89.))
	assert_almost_eq(small.x, 97.05, .001)
	assert_gt(small.w, 0.)
	assert_eq(air.paint.get_shader_parameter("hearth_a"), Vector4.ZERO)
	kitchen.hide()
	air._process(.1)
	assert_eq(air.paint.get_shader_parameter("hearth_b"), Vector4.ZERO)
