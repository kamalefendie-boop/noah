extends GutTest
const Ash = preload("res://wash/cinders.gd")
const Turning = preload("res://wash/turning_point.gd")

func before_each() -> void:
	TestKit.reset()

func after_each() -> void:
	TestKit.reset()

func test_old_ground_is_not_a_hazard() -> void:
	assert_eq(Ash.energy(0.,false),0.)
	assert_eq(Ash.energy(1.,false),0.)
	assert_gt(Ash.energy(1.,true),0.)
	assert_lt(Ash.energy(1.,true),Ash.energy(.2,true))

func test_arc_uses_the_real_source_and_cell() -> void:
	var start := Vector3(41.,.64,57.2)
	var to := Vector3(38.6,.04,56.6)
	assert_eq(Ash.trajectory(start,to,-.02,.63),start)
	assert_true(Ash.trajectory(start,to,2.,.63).is_equal_approx(to))
	assert_gt(Ash.trajectory(start,to,.5,.63).y,start.y)

func test_meeting_priority() -> void:
	assert_eq(Turning.entrance(false,false,false),Turning.Cue.MEET)
	assert_eq(Turning.entrance(false,false,true),Turning.Cue.DANGER)
	assert_eq(Turning.entrance(true,false,false),Turning.Cue.NONE)
	assert_eq(Turning.entrance(true,false,true),Turning.Cue.DANGER)
	assert_eq(Turning.entrance(true,true,true),Turning.Cue.NONE)

func test_no_rescue_on_reloading_or_abduction() -> void:
	assert_false(Turning.freed(false,true,"done"))
	assert_false(Turning.freed(true,false,"done"))
	assert_false(Turning.freed(true,true,"failed"))
	assert_false(Turning.freed(true,true,""))
	assert_true(Turning.freed(true,true,"done"))

func test_only_observed_battle_and_real_result() -> void:
	var t:=Turning.new()
	add_child_autofree(t)
	t.finish("win")
	assert_eq(t.ended,Turning.Cue.NONE)
	t.battle={"id":"test"}
	t.appeared=true
	t.finish("win")
	assert_eq(t.ended,Turning.Cue.WIN)
	t.reset()
	assert_eq(t.ended,Turning.Cue.NONE)
	t.battle={"id":"test"}
	t.appeared=true
	t.finish("flee")
	assert_eq(t.ended,Turning.Cue.ESCAPE)



func test_tip_once_and_silent_restored_state() -> void:
	var ash:=Ash.new()
	var key:="check_brazier"
	Combat.field_actions_data[key]=[{"area":"embers","state":"tipped"}]
	Actions.object_cells[key]=Vector2i(8,12)
	WorldState.objects[key]="lit"
	var c:Dictionary={"id":"sample"}
	var at:=Vector3(9.5,0.,12.5)
	assert_eq(ash.source(c,at),Vector3.INF)
	WorldState.objects[key]="tipped"
	assert_eq(ash.source(c,at),Vector3(8.5,0.,12.5))
	assert_eq(ash.source(c,at),Vector3.INF)
	ash.reset()
	assert_eq(ash.source(c,at),Vector3.INF)
	assert_false(ash.busy())
	Actions.object_cells.erase(key)
	Combat.field_actions_data.erase(key)
	WorldState.objects.erase(key)


func test_fan_has_no_lattice_and_keeps_hot_tiles() -> void:
	var origin:=Vector3(3.,.81,1.)
	var center:=Vector3(4.6,0.,1.)
	var counts: Array[int]=[]
	for i: int in 9:
		var cell:=center+Vector3(i%3-1,0.,floorf(i/3.)-1.)*.75
		var pieces:=Ash.spray("sample"+str(i),cell,.75,origin,center,Vector3.RIGHT)
		assert_eq(pieces,Ash.spray("sample"+str(i),cell,.75,origin,center,Vector3.RIGHT))
		counts.append(pieces.size())
		assert_false(pieces.is_empty())
		var hot_count:=0
		for bit: Dictionary in pieces:
			if not bit.spark: hot_count+=1
			assert_true(Ash.motion(bit,0.).is_equal_approx(bit.start))
			var end:=Ash.motion(bit,2.)
			assert_true(end.is_equal_approx(bit.end))
			assert_lt(absf(end.x-cell.x),.375)
			assert_lt(absf(end.z-cell.z),.375)
			assert_gt(Ash.motion(bit,bit.delay+bit.span+.5*bit.bounce).y,end.y)
		assert_gt(hot_count,0)
	assert_gt(counts[4],counts[0])
	assert_gt(counts[4],counts[8])


class FloorTest extends Node3D:
	var basins: Variant = null


func test_replay_and_expiry_have_no_second_spray() -> void:
	var parent:=FloorTest.new()
	add_child_autofree(parent)
	var ash:=Ash.new()
	var c: Dictionary={"id":"ash","turn":1,"subdivision":4}
	var tile: Dictionary={"embers/1/5/0":[Vector3(.5,0.,5.5),"embers"]}
	ash.sync(parent,c,tile)
	assert_true(ash.flights.is_empty())
	ash.advance(.08,0.,false)
	ash.sync(parent,c,{})
	assert_eq(ash.cold.size(),1)
	ash.sync(parent,c,tile)
	assert_eq(ash.hot.size(),1)
	assert_eq(ash.flights.size(),1)
	ash.advance(.23,0.,true)
	ash.sync(parent,c,{})
	ash.advance(.10,1.,true)
	assert_true(ash.flights.is_empty())
	assert_false(ash.lamp.visible)
	ash.advance(20.,1.,true)
	assert_false(ash.busy())
	ash.reset()


func test_ash_batch_keeps_cold_sparks_out_of_restored_scene() -> void:
	var parent:=FloorTest.new()
	add_child_autofree(parent)
	var ash:=Ash.new()
	var c:Dictionary={"id":"load","turn":2,"subdivision":4}
	var tile:Dictionary={"embers/0/0/0":[Vector3(.5,0.,.5),"embers"]}
	ash.sync(parent,c,tile)
	var item:Dictionary=ash.hot.values()[0]
	assert_true(ash.flights.is_empty())
	assert_gt(item.mesh.instance_count,10)
	assert_eq(ash.enamel.shader,Ash.EMBER)
	assert_true(item.pieces.is_empty())
	ash.advance(.35,1.,false)
	assert_gt(float(ash.enamel.get_shader_parameter("wet")),0.)
	assert_gt(float(ash.enamel.get_shader_parameter("phase")),0.)
	ash.sync(parent,c,{})
	ash.advance(.016,0.,false)
	assert_false(item.coal.visible)
	assert_false(ash.lamp.visible)
	ash.reset()
