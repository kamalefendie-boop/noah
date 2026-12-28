extends GutTest
## Удар вне взгляда Ноя проходит сразу и поворот фигуры не портит (#720).

var view: WorldView


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	Combat.no_quiet = true
	Head.life = 3
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start("goblin_ravine")
	view = WorldView.new()
	add_child_autofree(view)
	view._update_units()


func after_each() -> void:
	WorldState.combat = {}
	Combat.no_quiet = false


## Двое, которых Ной не видит: он отвёрнут, фигур на экране нет.
func _two_unseen() -> Array[String]:
	var out: Array[String] = []
	for dir: int in range(8):
		WorldState.noah_dir = dir
		WorldState.noah_heading = dir
		out.clear()
		for uid: String in view._units:
			var u: Dictionary = WorldState.combat["units"][uid]
			if not Combat.noah_sees_cell(WorldState.combat, Vector2i(int(u["x"]), int(u["y"]))):
				out.append(uid)
		if out.size() >= 2:
			for uid: String in out:
				(view._units[uid].node as Node3D).hide()
			return out
	return out


func test_unseen_hit_keeps_the_figure_whole() -> void:
	var pair: Array[String] = _two_unseen()
	assert_gt(pair.size(), 1, "двое бойцов вне взгляда Ноя")
	if pair.size() < 2:
		return
	var node: Node3D = view._units[pair[0]].node
	var before: float = node.rotation.y
	view.motion.begin(view, {"k": "hit", "who": pair[0], "target": pair[1], "fx": "blood", "n": 0})
	assert_eq(view.motion.duration, 0.0, "событие вне взгляда времени не занимает")
	view._place_lanes()
	assert_true(node.transform.is_finite(), "поворот — число")
	view._play_on(view.motion, 0.1)
	assert_true(node.transform.is_finite(), "и после показа тоже")
	assert_almost_eq(angle_difference(node.rotation.y, before), 0.0, 0.01, "боец не повернулся сам")
