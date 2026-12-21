extends GutTest

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func test_trace_motion_reset_and_expiry() -> void:
	TestKit.reset()
	for gear: String in ["sword","heavy_axe"]:
		for broad: bool in [true,false]:
			var host:=Node3D.new()
			add_child_autofree(host)
			var prop:=Node3D.new()
			host.add_child(prop)
			var trail:=preload("res://trace/trail.gd").new()
			host.add_child(trail)
			trail.bind(prop,gear,broad)
			var step: float=1./60.
			for i: int in 10: trail.advance(step)
			assert_false(trail.visible)
			for i: int in 7:
				prop.position+=Vector3.RIGHT*.24
				trail.advance(step)
			assert_true(trail.visible)
			assert_eq(trail.points.front(),prop.global_transform*trail.edge)
			for i: int in 11: trail.advance(step,false)
			assert_false(trail.visible)
			prop.position+=Vector3.LEFT*7.
			trail.advance(step)
			assert_false(trail.visible)
			assert_eq(trail.points.size(),1)
			prop.position+=Vector3.RIGHT*.28
			trail.advance(step)
			assert_true(trail.visible)
			prop.hide()
			trail.advance(step)
			assert_false(trail.visible)
			assert_eq(trail.points.size(),0)

func test_current_clip_and_both_profiles() -> void:
	TestKit.reset()
	var host:=Node3D.new()
	add_child_autofree(host)
	var actor:=Node3D.new()
	var victim:=Node3D.new()
	host.add_child(actor)
	host.add_child(victim)
	var gear:=preload("res://scenes/cast_equipment.gd").new()
	gear.name="Equipment"
	actor.add_child(gear)
	gear.main=Node3D.new()
	gear.add_child(gear.main)
	var trace:=preload("res://trace/trail.gd").new()
	host.add_child(trace)
	var motion:=WorldView.Motion.new()
	motion.attacker=actor
	motion.victim=victim
	motion.event={"k":"hit"}
	motion.contact=.24
	for item:String in ["sword","heavy_axe","falchion","axe","hunter","thrower","spear"]:
		gear.weapon=item
		assert_true(trace.begin(motion),item)
		assert_eq(trace.brush,item in ["sword","heavy_axe","falchion","axe"])
		for i:int in 16:
			motion.elapsed=float(i)/60.
			gear.main.position.x=.17*i
			trace.follow()
			if i==4:assert_true(trace.points.is_empty())
		assert_true(trace.visible,item)
		assert_eq(trace.points[0],gear.main.global_transform*trace.edge)
		motion.event=motion.event.duplicate()
		trace.follow()
		assert_false(trace.visible)
		assert_false(RenderingServer.frame_pre_draw.is_connected(trace.follow))
	for item:String in ["bow","shortbow",""]:
		gear.weapon=item
		assert_false(trace.begin(motion))
	gear.weapon="sword"
	victim.hide()
	assert_false(trace.begin(motion))
	victim.show()
	motion.event={"k":"grab"}
	assert_false(trace.begin(motion))


func test_fast_turn_at_fixed_grip_keeps_the_ink() -> void:
	TestKit.reset()
	var host:=Node3D.new()
	add_child_autofree(host)
	var prop:=Node3D.new()
	host.add_child(prop)
	var trace:=preload("res://trace/trail.gd").new()
	host.add_child(trace)
	trace.bind(prop,"sword",true)
	trace.advance(1./60.)
	prop.rotation.z=deg_to_rad(100.)
	trace.advance(1./60.)
	assert_true(trace.visible)
	assert_eq(trace.points.size(),2)
	assert_eq(trace.points[0],prop.global_transform*trace.edge)
	prop.position+=Vector3.RIGHT*4.
	trace.advance(1./60.)
	assert_false(trace.visible)
