extends GutTest
const Burst = preload("res://impact/burst.gd")
const Hold = preload("res://impact/hold.gd")
const Trail = preload("res://trace/trail.gd")

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func before_each() -> void:
	TestKit.reset()

func test_larger_blood_and_sparks_keep_flight_and_splinters() -> void:
	var stage := Node3D.new()
	add_child_autofree(stage)
	for surface: String in ["blood", "steel", "rim", "wood"]:
		var hit := {"point": Vector3.UP, "dir": Vector3.RIGHT, "stroke": Vector3.DOWN, "surface": surface}
		var burst := Burst.new()
		burst.launch(stage, hit, "knife", "fixed", false)
		assert_almost_eq(burst.ink_scale, 1.0 if surface == "wood" else 1.4, 0.001, surface)
		assert_eq_deep(burst.pieces, Burst.specs(hit, "knife", "fixed"))

func test_profiles_and_reproducibility() -> void:
	var hit := {"dir":Vector3.RIGHT,"stroke":Vector3.DOWN,"surface":"blood"}
	var before := WorldState.fingerprint()
	var shapes := {}
	for weapon: String in ["heavy_axe","knife","sword","bow"]:
		var ink := Burst.specs(hit,weapon,"hit")
		shapes[Burst.profile(weapon)] = ink.size()
		assert_eq_deep(ink,Burst.specs(hit,weapon,"hit"))
		assert_ne(ink[0].v, Burst.specs(hit,weapon,"next")[0].v)
		assert_true((ink[1].v as Vector3).is_finite())
	assert_eq(shapes.size(),4)
	assert_gt(shapes.chop,shapes.cut)
	assert_gt(shapes.cut,shapes.thrust)
	assert_gt(shapes.thrust,shapes.pierce)
	assert_eq(WorldState.fingerprint(),before)

func test_stroke_flight_lands_on_ground() -> void:
	var from := Vector3(66.2,1.3,88.)
	for kind: String in ["blood","wood","steel","rim"]:
		var hit := {"dir":Vector3.LEFT,"stroke":Vector3.UP,"surface":kind}
		for piece: Dictionary in Burst.specs(hit,"sword","angle"):
			var v: Vector3 = piece.v
			if kind != "blood": assert_gt(v.x,0.)
			var t := Burst.touchdown(from.y,v.y)
			assert_between(t,.01,1.13)
			assert_almost_eq(Burst.flight(from,v,t).y,Burst.SOIL,.0001)
			assert_gt(Burst.flight(from,v,t*.5).y,Burst.SOIL)

func _player(speed: float) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	add_child_autofree(player)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"cut",Animation.new())
	lib.add_animation(&"ready",Animation.new())
	player.add_animation_library(&"",lib)
	player.play(&"cut")
	player.speed_scale = speed
	return player

func test_local_pause_restores_only_the_pair() -> void:
	var a := _player(1.3)
	var b := _player(.8)
	var spectator := _player(.75)
	var hold := Hold.new()
	var scale_before := Engine.time_scale
	hold.start(Hold.duration("heavy_axe","blood"),a,b)
	assert_eq(a.speed_scale,0.)
	assert_eq(b.speed_scale,0.)
	assert_almost_eq(spectator.speed_scale,.75,.001)
	assert_true(hold.tick(1./60.))
	assert_true(hold.tick(1./60.))
	assert_false(hold.tick(1./60.))
	assert_almost_eq(a.speed_scale,1.3,.001)
	assert_almost_eq(b.speed_scale,.8,.001)
	assert_eq(Engine.time_scale,scale_before)
	assert_eq(Hold.duration("heavy_axe","miss"),0.)
	assert_eq(Hold.duration("knife","blood"),0.)

func test_interrupt_preserves_new_speed() -> void:
	var a := _player(1.35)
	var b := _player(1.62)
	var hold := Hold.new()
	hold.start(.05,a,b)
	b.play(&"ready")
	b.speed_scale = 1.
	hold.clear()
	assert_almost_eq(a.speed_scale,1.35,.001)
	assert_eq(b.speed_scale,1.)
	assert_false(hold.tick(.001))

func test_heavy_brush_and_light_trace() -> void:
	var trail := Trail.new()
	add_child_autofree(trail)
	var node := Node3D.new()
	add_child_autofree(node)
	trail.bind(node,"heavy_axe",true)
	var wide := trail.width
	var long_time := trail.life
	trail.bind(node,"sword",true)
	assert_lt(trail.width,wide)
	assert_lt(trail.life,long_time)
	var middle := trail.width
	trail.bind(node,"hunter",false)
	assert_lt(trail.width,middle)
	assert_false(trail.brush)

func test_hold_waits_for_contact_pose() -> void:
	var a := _player(1.3)
	var b := _player(.8)
	var hold := Hold.new()
	hold.arm(.05,a,b)
	assert_almost_eq(a.speed_scale,1.3,.001)
	assert_true(hold.tick(1./60.))
	assert_eq(a.speed_scale,0.)
	hold.clear()
	assert_almost_eq(b.speed_scale,.8,.001)
	hold.arm(.05,a,b)
	a.play(&"ready")
	assert_false(hold.tick(1./60.))
	assert_almost_eq(a.speed_scale,1.3,.001)


func test_landed_hit_does_not_add_a_second_screen_stroke() -> void:
	var stage := WorldView.new()
	add_child_autofree(stage)
	var hud := Hud.new()
	add_child_autofree(hud)
	var panel := preload("res://scenes/action_preview.gd").new()
	panel.hud = hud
	panel.view = stage
	add_child_autofree(panel)
	stage.motion.event = {"k":"hit", "who":"enemy", "target":Combat.NOAH}
	stage.motion.landed = true
	var count := panel.get_child_count()
	for word: String in ["ранен", "броня", "убит"]:
		panel.impact(Combat.NOAH, word)
		assert_eq(panel.get_child_count(), count)
	panel.impact(Combat.NOAH, "мимо")
	assert_eq(panel.get_child_count(), count + 1)


func test_projected_drop_length_uses_the_view_direction() -> void:
	var camera := Basis.from_euler(Vector3(deg_to_rad(-50.), deg_to_rad(45.), 0.))
	assert_almost_eq(Burst.brush_length(Vector3.DOWN, camera.z), cos(deg_to_rad(50.)), .001)
	assert_almost_eq(Burst.brush_length(camera.x * 2., camera.z), 1., .001)
	assert_almost_eq(Burst.brush_length(camera.z, camera.z), 0., .001)
	assert_eq(Burst.brush_length(Vector3.ZERO, camera.z), 0.)


func test_metal_cools_at_different_rates() -> void:
	assert_eq(Burst.cooling(0.,.2),1.)
	assert_lt(Burst.cooling(.21,-PI*.5),Burst.cooling(.21,PI*.5))
	for i:int in 16:
		assert_eq(Burst.cooling(.49,float(i)),0.)


func test_wood_fragments_and_arrow_stubs_keep_separate_sizes() -> void:
	var debris:=preload("res://wash/remains.gd").new()
	add_child_autofree(debris)
	debris.scatter(Vector3.UP,Vector3.RIGHT,"sample",true,true)
	var arrows:=0
	for item:Dictionary in debris.parts:
		if item.tip:
			arrows+=1
			assert_gt(item.len,.20)
		else:
			assert_lt(item.len,.17)
			assert_lt(item.width,.034)
	assert_eq(arrows,2)
	debris._process(2.)
	assert_false(debris.is_processing())


func test_only_metal_gets_a_second_glint_above_the_hit() -> void:
	var glint:=preload("res://scenes/strike_print.gd").new()
	add_child_autofree(glint)
	var cam:=Camera3D.new()
	add_child_autofree(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees=Vector3(-50,45,0)
	cam.size=7.
	cam.position=cam.basis.z*16.
	glint.begin(Vector3.UP,Vector3.LEFT,true)
	glint.advance(cam,.94)
	assert_true(glint.visible)
	glint.begin(Vector3.UP,Vector3.LEFT,false)
	glint.advance(cam,.94)
	assert_false(glint.visible)
