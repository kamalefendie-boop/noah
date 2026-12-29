extends GutTest
const Echo := preload("res://wash/echo.gd")
const Air := preload("res://scenes/levels/map_air.gd")
var fx: Echo
var paint: ShaderMaterial


func before_each() -> void:
	TestKit.reset()
	fx = Echo.new()
	paint = ShaderMaterial.new()
	paint.shader = Air.Ink
	fx.bind(paint,null,Vector2i(12,12))


func test_palette_is_neutral_without_stress_and_does_not_touch_world() -> void:
	var world := WorldState.fingerprint()
	assert_eq(Echo.palette(0,0.,0,0),Vector3.ZERO)
	assert_eq(Echo.palette(2,1.,3,2),Vector3.ONE)
	assert_gt(Echo.palette(2,0.,0,0).x,0.)
	assert_eq(Echo.palette(0,0.,1,0).z,0.)
	fx.pain = 1.
	fx.advance(.1,false)
	assert_gt((paint.get_shader_parameter("feeling") as Vector4).w,0.)
	fx.advance(.1,true)
	assert_eq(paint.get_shader_parameter("feeling"),Vector4.ZERO)
	fx.advance(2.,false)
	assert_eq(fx.pain,0.)
	assert_eq(WorldState.fingerprint(),world)


func test_a_drag_is_continuous_but_never_links_teleports() -> void:
	var p := Vector3(3.,0.,3.)
	fx.furrow(p,p+Vector3.RIGHT*4.,true)
	assert_null(fx.field)
	fx.furrow(p,p+Vector3.RIGHT,true)
	assert_gt(fx.field.get_pixel(21,18).r,.5)
	assert_gt(fx.field.get_pixel(21,17).g,.2)
	assert_eq(fx.field.get_pixel(29,18).r,0.)
	fx.furrow(p+Vector3.BACK,p+Vector3.RIGHT+Vector3.BACK,false)
	assert_eq(fx.field.get_pixel(21,24).g,0.)
	fx.advance(.15,false)
	assert_true(paint.get_shader_parameter("scarred"))
	fx.reset()
	assert_false(paint.get_shader_parameter("scarred"))
	assert_null(fx.field)


func test_fallen_body_moves_its_stain_only_when_seen() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	body.position = Vector3(3.,0.,2.)
	fx.landed(body,body.position)
	body.position.x += 1.
	fx.follow(null)
	assert_gt(fx.field.get_pixel(23,12).r,.5)
	body.hide()
	body.position.x += 1.
	fx.follow(null)
	assert_eq(fx.field.get_pixel(29,12).r,0.)
	assert_true(fx.resting.is_empty())


func test_wood_scatters_and_metal_does_not() -> void:
	var node := Node3D.new()
	add_child_autofree(node)
	var hit := {"point":Vector3(4.,1.,5.),"dir":Vector3.LEFT,"surface":"steel"}
	fx.impact(node,hit,"knife","test")
	assert_null(fx.remains)
	fx.impact(node,hit,"bow","arrow")
	assert_eq(fx.remains.parts.size(),2)
	hit.surface = "wood"
	for i: int in 20:
		fx.impact(node,hit,"sword",str(i))
	assert_eq(fx.remains.parts.size(),64)
	fx.remains._process(2.)
	assert_false(fx.remains.is_processing())
	assert_eq(fx.remains.batch.get_surface_count(),1)
