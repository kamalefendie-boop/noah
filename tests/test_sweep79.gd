extends GutTest

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func test_hidden_walk_stops_and_resumes_without_rewind() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var person := PersonFigure.new()
	assert_true(person.build_model(actor, "knight", 0, true))
	var mixer := person._anim
	mixer.play("walk", 0.)
	mixer.advance(.21)
	var position := mixer.current_animation_position
	actor.hide()
	person.rest_out_of_sight(true)
	assert_false(mixer.active)
	actor.show()
	person.rest_out_of_sight(true)
	assert_true(mixer.active)
	assert_almost_eq(mixer.current_animation_position, position, .001)
	actor.hide()
	person.rest_out_of_sight(true)
	person.show_gear(true)
	assert_true(mixer.active)
	person.rest_out_of_sight(false)
	assert_true(mixer.active)
	mixer.active = false
	person.rest_out_of_sight(true)
	actor.show()
	person.rest_out_of_sight(true)
	assert_false(mixer.active, "Чужая пауза сохраняется")
