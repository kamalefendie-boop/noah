extends GutTest

const ROLE := "goblin_chief"
const Style := preload("res://scenes/cast_style.gd")
const Motion := preload("res://scenes/combat_motion.gd")
const Pool := preload("res://field/pool.gd")


func before_each() -> void:
	TestKit.reset()


func _chief() -> PersonFigure:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, ROLE, 0, true, ROLE))
	fig.show_gear(true)
	Motion.ready(fig._anim, false, "falchion")
	return fig


func test_chief_takes_keep_original_length_and_contact() -> void:
	var fig := _chief()
	var takes: Dictionary = Style.data.recordings[ROLE]
	var guard := fig._anim.get_animation("fight/" + Motion.SWORD_GUARD)
	assert_eq(guard.get_meta(&"source"), takes.idle)
	assert_eq(guard.loop_mode, Animation.LOOP_LINEAR)
	assert_ne(takes.strike, takes.second)
	for i: int in 2:
		var take: String = takes.strike if i == 0 else takes.second
		var source: String = Style.data.clips[take]
		var clip := fig._anim.get_animation(("fight/" if i == 0 else "fight/alt_") + Motion.SLASH)
		assert_eq(clip.get_meta(&"source"), source)
		assert_almost_eq(clip.length, Style.STOCK.get_animation(source).length, .001)
		assert_almost_eq(clip.get_marker_time(&"contact"), float(takes.frames[i])/30., .001)
		var hips := clip.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
		var start := clip.position_track_interpolate(hips, 0.)
		for sample: int in 32:
			var p := clip.position_track_interpolate(hips, clip.length * sample / 32.)
			assert_lt(Vector2(p.x-start.x, p.z-start.z).length(), .001)
		for side: String in ["LeftFoot", "RightFoot"]:
			var foot := fig.skeleton.find_bone(side)
			var base := NoahFigure.bone_pose_at(guard, fig.skeleton, foot, 0.).origin
			var drift := 0.
			for sample: int in ceili(clip.length * 30.) + 1:
				var t := minf(sample / 30., clip.length)
				var pos := NoahFigure.bone_pose_at(clip, fig.skeleton, foot, t).origin
				drift = maxf(drift, (pos - base).slide(Vector3.UP).length())
			assert_lt(drift, .01, take + " " + side)


func test_chief_gets_the_cast_print_and_his_own_plate() -> void:
	var fig := _chief()
	assert_true(Pool.prepare(fig, ROLE, true))
	var found := false
	for part: MeshInstance3D in fig.model.find_children("*", "MeshInstance3D", true, false):
		if not part.skin or part.mesh.get_surface_count() != 3:
			continue
		var mat := part.get_active_material(0) as ShaderMaterial
		assert_same(mat.shader, preload("res://company/print.gdshader"))
		assert_eq(mat.get_shader_parameter("profile"), 12)
		var tone: float = mat.get_shader_parameter("complexion")
		var ink: float = mat.get_shader_parameter("ink")
		assert_between(tone, .45, .85)
		assert_between(ink, .72, 1.)
		var palm := part.get_active_material(1) as ShaderMaterial
		assert_eq(palm.get_shader_parameter("palm_print"), Vector2(tone,ink))
		assert_same(mat.get_shader_parameter("engraving_mask"), preload("res://intaglio/goblin_chief.res"))
		assert_gt(float(mat.get_shader_parameter("engraved")), .65)
		found = true
	assert_true(found)


func test_sweep_checks_the_weapon_side_in_world_metres() -> void:
	var at := Vector3(12.5, 0., 12.5)
	var saved: Dictionary = {}
	for x: int in range(11, 14):
		for z: int in range(11, 14):
			var cell := Vector2i(x, z)
			saved[cell] = Grid.astar.is_point_solid(cell)
			Grid.astar.set_point_solid(cell, false)
	assert_true(Motion._sweep_room(at, 0.))
	Grid.astar.set_point_solid(Vector2i(11,12), true)
	assert_false(Motion._sweep_room(at, 0.))
	assert_true(Motion._sweep_room(at, PI))
	# Центр боевой клетки со стороной 0,75 м у угла шатра, враг справа.
	var near_corner := Vector3(12.625, 0., 12.125)
	assert_false(Motion._sweep_room(near_corner, PI / 2.))
	Grid.astar.set_point_solid(Vector2i(11,12), false)
	assert_true(Motion._sweep_room(near_corner, PI / 2.))
	for cell: Vector2i in saved:
		Grid.astar.set_point_solid(cell, saved[cell])


func test_close_cut_uses_the_recorded_marker_and_the_same_support() -> void:
	var fig := _chief()
	var raw := Style.SINGLE.get_animation("one_hand")
	var attack := fig._anim.get_animation("fight/close_" + Motion.SLASH)
	var idle := fig._anim.get_animation("fight/" + Motion.SWORD_GUARD)
	assert_eq(attack.length, raw.length)
	assert_true(attack.has_marker(&"contact"))
	assert_eq(attack.get_marker_time(&"contact"), raw.get_marker_time(&"contact"))
	for side: String in ["RightFoot", "LeftFoot"]:
		var idx := fig.skeleton.find_bone(side)
		var base := NoahFigure.bone_pose_at(idle, fig.skeleton, idx, 0.).origin
		var worst := 0.
		for i: int in ceili(attack.length * 30.) + 1:
			var p := NoahFigure.bone_pose_at(attack, fig.skeleton, idx, minf(i/30., attack.length)).origin
			worst = maxf(worst, (p - base).slide(Vector3.UP).length())
		assert_lt(worst, .01, side)


func test_knife_recovery_preserves_impact_and_returns_to_idle() -> void:
	var feet := preload("res://scenes/combat_footwork.gd")
	for take: String in [Motion.STABBING, Motion.CUT, Motion.STAB]:
		var source := Motion.library().get_animation(take)
		var tail := source.length - source.get_marker_time(&"contact")
		assert_eq(feet.knife_recovery(tail, tail), 0.)
		assert_eq(feet.knife_recovery(tail, tail-.033), 0.)
		assert_eq(feet.knife_recovery(tail, 0.), 1.)
		var last := 0.
		for i: int in 31:
			var mix := feet.knife_recovery(tail, maxf(0., tail-i/30.))
			assert_between(mix, last, last+.19)
			last = mix
