extends GutTest
const Aftermath := preload("res://wash/aftermath.gd")
const Echo := preload("res://wash/echo.gd")
const Air := preload("res://scenes/levels/map_air.gd")
var calm: bool


func before_each() -> void:
	TestKit.reset()
	calm = Settings.calm_flashback_on()
	Settings.calm_flashback = false


func after_each() -> void:
	Settings.calm_flashback = calm
	TestKit.reset()


func test_scar_depends_on_saved_event_not_rng_or_time() -> void:
	var fallen := FallenState.of()
	var before: Dictionary = {}
	fallen.snapshot_into(before)
	var record := {"x":5,"y":4,"dir":0,"uid":"a","battle":"test","knives":[]}
	fallen.bodies.append(record)
	var saved: Dictionary = {}
	fallen.snapshot_into(saved)
	var salt := Aftermath.pattern(record)
	fallen.restore_from(JSON.parse_string(JSON.stringify(saved)))
	assert_eq(Aftermath.pattern(fallen.bodies[0]),salt)
	fallen.restore_from(before)
	assert_true(fallen.bodies.is_empty())


func test_forest_has_no_furniture_and_camp_pieces_rest_on_ground() -> void:
	var tree := Node3D.new()
	add_child_autofree(tree)
	var lodges := {"big_fire":tree}
	assert_eq(Aftermath.site(Vector3(6,0,3),lodges),"")
	assert_eq(Aftermath.site(Vector3(2,0,1),lodges),"big_fire")
	var mark := Aftermath.new()
	var record := {"x":1,"y":3,"battle":"sample","uid":"b","impact":"arrow"}
	mark.place(tree,record,null)
	assert_eq(mark.get_child_count(),0)
	var mess := Aftermath.new()
	mess.place(tree,record,tree)
	assert_eq(mess.get_child_count(),2)
	for prop: MeshInstance3D in mess.get_children():
		var box: AABB = prop.transform * prop.mesh.get_aabb()
		assert_almost_eq(box.position.y,0.,.001)
	tree.hide()
	assert_false(mess.is_visible_in_tree())


func test_stress_and_memory_do_not_change_world_or_require_a_fight() -> void:
	var fx := Echo.new()
	var paint := ShaderMaterial.new()
	paint.shader = Air.Ink
	fx.bind(paint,null,Vector2i(12,12))
	var before := WorldState.fingerprint()
	assert_eq(Echo.strain(1,false),0.)
	assert_gt(Echo.strain(3,false),Echo.strain(2,false))
	fx.advance(.3,false,true)
	assert_gt(fx.pressure,0.)
	fx.advance(2.,false)
	assert_eq(fx.pressure,0.)
	Head.top_stage = 3
	fx.advance(.5,false)
	assert_gt(fx.pressure,0.)
	fx.advance(.1,true)
	assert_eq(paint.get_shader_parameter("pressure"),0.)
	Settings.calm_flashback = true
	fx.advance(2.,false,true)
	assert_eq(fx.pressure,0.)
	fx.reset()
	assert_eq(paint.get_shader_parameter("pressure"),0.)
	assert_eq(WorldState.fingerprint(),before)


func test_sleep_remains_opaque_during_skip_and_alarm_is_short() -> void:
	var sleep := SleepShow.new()
	add_child_autofree(sleep)
	assert_false(sleep.tick(.2,true))
	assert_not_null(sleep._shade.material)
	assert_true(sleep.tick(.6,true))
	assert_eq(sleep._shade.color,Color.BLACK)
	sleep.wake("combat")
	sleep.tick(1.,false)
	assert_false(sleep.visible)
	Settings.calm_flashback = true
	assert_true(sleep.tick(1.,true))
	assert_null(sleep._shade.material)
	sleep.wake("morning")
	sleep.tick(1.,false)
	assert_true(sleep.visible)
	sleep.tick(4.,false)
	assert_false(sleep.visible)
