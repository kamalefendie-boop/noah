extends GutTest
## Пьяный Сивый виден по телу (#663): своя стойка, качка на ходу. Только показ — мир и шаг прежние.
const Pose = preload("res://scenes/cast_pose.gd")
const DT: float = 1. / 60.


func before_each() -> void:
	TestKit.reset()


func _figure(code: String, model: String) -> PersonFigure:
	var node := Node3D.new()
	add_child_autofree(node)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(node, model, 0, false, code))
	fig._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	fig.show_gear(false)
	return fig


func _run(fig: PersonFigure, seconds: float, walking: bool, fighting: bool = false) -> Dictionary:
	var node := fig._node
	var sk := fig.skeleton
	var feet: Array[Vector3] = []
	var slip := 0.
	var least := INF
	var most := -INF
	for i: int in roundi(seconds * 60.):
		if walking:
			node.position += node.basis.z * DT * 2.67
		fig.animate(DT, false, fighting)
		fig._anim.advance(DT)
		for key: String in ["Tipsy", "GroundStep"]:
			var part := sk.get_node_or_null(key) as SkeletonModifier3D
			if part != null and part.active:
				part._process_modification()
		var lean := Pose.point(sk, "Head").x - Pose.point(sk, "Hips").x
		if i > 40:
			least = minf(least, lean)
			most = maxf(most, lean)
		var fixed := INF
		for j: int in 2:
			var at := sk.to_global(Pose.point(sk, ["LeftFoot", "RightFoot"][j]))
			if feet.size() > j:
				fixed = minf(fixed, Vector2(at.x - feet[j].x, at.z - feet[j].z).length())
				feet[j] = at
			else:
				feet.append(at)
		if i > 40 and fixed != INF:
			slip = maxf(slip, fixed)
	return {"sway": most - least, "slip": slip}


func test_drunk_stance_follows_the_state() -> void:
	var fig := _figure("sivy", "sivy")
	for step: Array in [[0, "idle"], [1, "tipsy/drunk_idle"], [2, "tipsy/stumble_idle"], [0, "idle"]]:
		WorldState.set_npc_state("sivy", "drunk", step[0])
		_run(fig, .3, false)
		assert_eq(String(fig.current_anim()), step[1])


func test_drunk_walk_sways_but_steps_stay_put() -> void:
	WorldState.set_npc_state("sivy", "drunk", 0)
	var sober := _run(_figure("sivy", "sivy"), 4., true)
	for level: int in [1, 2]:
		WorldState.set_npc_state("sivy", "drunk", level)
		var world := WorldState.fingerprint()
		var fig := _figure("sivy", "sivy")
		var drunk := _run(fig, 4., true)
		assert_eq(String(fig.current_anim()), "walk", "шаг свой: клетки и скорость прежние")
		assert_gt(drunk.sway, sober.sway + .06, "качка %d" % level)
		assert_lt(drunk.slip, .009, "стопа не скользит %d" % level)
		assert_eq(WorldState.fingerprint(), world, "показ мир не меняет")


func test_fight_and_other_people_are_untouched() -> void:
	WorldState.set_npc_state("sivy", "drunk", 2)
	var fig := _figure("sivy", "sivy")
	fig.show_gear(true)
	_run(fig, .5, false, true)
	assert_eq(String(fig.current_anim()), "fight/boss_idle", "в бою — боевая стойка")
	assert_false(fig.tipsy.active)
	WorldState.set_npc_state("yon", "drunk", 2)
	assert_null(_figure("yon", "yon").tipsy)
