extends GutTest
const Grove := preload("res://weather/woodlife.gd")
const Air := preload("res://scenes/levels/map_air.gd")
var root: Node3D
var ink: ShaderMaterial
var grove: Grove


func before_each() -> void:
	TestKit.reset()
	root = Node3D.new()
	add_child_autofree(root)
	ink = ShaderMaterial.new()
	ink.shader = Air.Ink
	ink.set_shader_parameter("land_size",Vector2(150,140))
	grove = Grove.new()
	grove.setup(root,ink)


func test_one_batch_outside_and_none_in_shelter() -> void:
	assert_eq(root.get_child_count(),1)
	assert_eq(root.get_child(0),grove.grains)
	assert_eq(grove.grains.multimesh.instance_count,2*Grove.SIDE*Grove.SIDE+48)
	grove.show_sky(ink,50.,Vector4.ZERO,0.,1.)
	assert_true(grove.grains.visible)
	grove.show_sky(ink,51.,Vector4.ZERO,1.,1.)
	assert_true(grove.grains.visible)
	grove.show_sky(ink,53.,Vector4.ZERO,0.,0.)
	assert_false(grove.grains.visible)
	grove.show_sky(ink,54.,Vector4.ZERO,0.,1.)
	assert_true(grove.grains.visible)
	assert_eq(root.get_child_count(),1)


func test_weather_and_fire_follow_the_map() -> void:
	var pit := Vector4(69.8,.6,88.1,2.)
	ink.set_shader_parameter("hearth_a",pit)
	grove.show_sky(ink,51.,Vector4(.25,.5,.75,51.),1.,1.)
	assert_eq(grove.air.get_shader_parameter("air"),Vector4(51.,1.,1.,.75))
	assert_eq(grove.air.get_shader_parameter("breeze"),Vector2(.25,.5))
	assert_eq(grove.air.get_shader_parameter("hearth_a"),pit)
	ink.set_shader_parameter("hearth_a",Vector4.ZERO)
	grove.show_sky(ink,52.,Vector4.ZERO,0.,1.)
	assert_eq(grove.air.get_shader_parameter("hearth_a"),Vector4.ZERO)


func test_visuals_do_not_advance_the_world() -> void:
	var original := WorldState.fingerprint()
	for k: int in 32:
		grove.show_sky(ink,float(k),Vector4.ZERO,.5,1.)
	assert_eq(WorldState.fingerprint(),original)
