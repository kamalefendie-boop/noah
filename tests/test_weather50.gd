extends GutTest
const Front := preload("res://weather/front.gd")


func before_each() -> void:
	TestKit.reset()


func test_clouds_arrive_before_rain_and_ground_drains_afterwards() -> void:
	assert_gt(Front.sky(96.).x, .2)
	for n: int in 7:
		var start := n * Front.SPAN
		var covered := Front.sky(start + 96.)
		var shower := Front.sky(start + 178.)
		var drying := Front.sky(start + 261.)
		assert_eq(covered.z, 0.)
		assert_eq(covered.y, 0.)
		assert_gt(shower.y, .20)
		assert_gt(shower.z, .25)
		assert_eq(drying.y, 0.)
		assert_gt(drying.z, .12)
		assert_eq(Front.sky(start + Front.SPAN), Vector4.ZERO)


func test_return_to_same_instant_does_not_change_world() -> void:
	var mark := WorldState.fingerprint()
	var a := Front.sky(1160.4)
	var wind := Front.breeze(1160.4, a.x)
	Front.sky(2012.)
	Front.breeze(2012., .7)
	assert_eq(a, Front.sky(1160.4))
	assert_eq(wind, Front.breeze(1160.4, a.x))
	assert_eq(mark, WorldState.fingerprint())


func test_wind_and_wetness_are_continuous_across_fronts() -> void:
	var ok := true
	for i: int in 14500:
		var t := i * .1
		var a := Front.sky(t)
		var b := Front.sky(t+.1)
		var velocity := Front.breeze(t, a.x)
		ok = ok and a.distance_to(b) < .05 and velocity.length() < 1.2
		ok = ok and velocity.distance_to(Front.breeze(t+.1, b.x)) < .14
	assert_true(ok)


func test_shelter_and_clear_air_hide_rain_without_drying_clothes_instantly() -> void:
	var front := Front.new()
	var drops := MultiMeshInstance3D.new()
	add_child_autofree(drops)
	front.shower = drops
	front.layer = ShaderMaterial.new()
	front.layer.shader = preload("res://shaders/map_air.gdshader")
	front.update(0.,0.,1.)
	assert_false(drops.visible)
	assert_null(drops.multimesh)
	front.update(178.,1.,1.)
	assert_true(drops.visible)
	var batch := drops.multimesh
	assert_eq(batch.instance_count, Front.SIDE * Front.SIDE)
	front.update(178.,1.,0.)
	assert_false(drops.visible)
	assert_eq(front.last_flow.x, 0.)
	assert_gt(front.last_flow.z, .25)
	front.update(178.,1.,1.)
	assert_eq(batch,drops.multimesh)


func test_entering_a_mapped_roof_keeps_the_exterior_wet() -> void:
	var front := Front.new()
	front.shower = MultiMeshInstance3D.new()
	add_child_autofree(front.shower)
	front.layer = ShaderMaterial.new()
	front.layer.shader = preload("res://shaders/map_air.gdshader")
	front.basins = Front.Basins.new()
	front.basins.roofs = Image.create_empty(24,24,false,Image.FORMAT_RG8)
	front.basins.roofs.set_pixel(6,6,Color(.4,0,0))
	front.basins.bed = Image.create_empty(24,24,false,Image.FORMAT_R8)
	front.basins.bed.fill(Color.WHITE)
	front.layer.set_shader_parameter("covers",ImageTexture.create_from_image(front.basins.roofs))
	front.preview = 1.
	for night: float in [0.,1.]:
		for exposure: float in [1.,.5,0.,1.]:
			front.update(178.,night,exposure)
			assert_true(front.shower.visible)
			assert_eq(front.rain.get_shader_parameter("strength"),1.)
			assert_eq(front.rain.get_shader_parameter("cutaway"),1.-exposure)
			assert_eq(front.basins.wet,1.)
			assert_eq(front.basins.moisture(Vector3(1.1,0.,1.1)),0.)
			assert_eq(front.basins.moisture(Vector3(2.,0.,2.)),1.)
			assert_gt(front.basins.wind.x,0.)
			assert_eq(front.basins.level(Vector3(1.1,0.,1.1)),0.)
			assert_gt(front.basins.level(Vector3(2.,0.,2.)),.9)
	front.preview = 0.
	front.update(0.,0.,0.)
	assert_false(front.shower.visible)
	assert_eq(front.basins.wet,0.)
