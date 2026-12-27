extends GutTest
const Cloud := preload("res://wash/ink_cloud.gd")


func before_each() -> void:
	TestKit.reset()


func test_fires_keep_their_own_smoke() -> void:
	assert_eq(Cloud.effect("smoke_loop", "big_fire"), "smoke_loop")
	assert_eq(Cloud.effect("smoke_loop", "smoke/6/4/0"), "billows")
	assert_eq(Cloud.effect("fire_loop", "smoke/6/4/0"), "fire_loop")


func test_story_and_combat_use_the_same_three_ink_loops() -> void:
	var effect := InkFx.effect("billows")
	assert_eq(effect.files.size(), 3)
	var seen: Dictionary = {}
	for i: int in 40:
		var key := "smoke/%d/4/0:0" % i
		var index := InkFx.pick("billows", key)
		seen[index] = true
		assert_eq(index, InkFx.pick("billows", key))
	assert_eq(seen.size(), 3)
	for id: String in ["billows", "pot_wisp"]:
		var art := InkFx.effect(id)
		assert_true(bool(art.loop))
		for file: String in art.files:
			assert_eq(InkFx.frames_of(file), 8)


func test_three_pots_queue_three_plumes_before_entering_tree() -> void:
	var pots := Node3D.new()
	for i: int in 3:
		PotSmoke.plume(pots, Vector3.RIGHT * i, i * 3)
	assert_eq(pots.ready.get_connections().size(), 3)
	add_child_autofree(pots)
	assert_eq(pots.get_child_count(), 3 if InkFx.can_show() else 0)


func test_extinguished_pot_has_a_distinct_icon() -> void:
	var hot := UiArt.item_texture("smoke_pot")
	var cold := UiArt.item_texture("smoke_pot_out")
	assert_not_null(hot)
	assert_not_null(cold)
	assert_ne(hot, cold)
	assert_eq(cold.get_size(), hot.get_size())


func test_battle_pulls_the_corners_in_without_moving_the_nine_cells() -> void:
	var cells: Array = []
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			cells.append([x, y, 2])
	var original := cells.duplicate(true)
	for row: Array in cells:
		var cell := Vector2i(row[0], row[1])
		assert_eq(Cloud.inward(cell, cells), -Vector2(cell))
	assert_eq(cells, original)


func test_a_second_smoke_source_does_not_drag_the_first_across_the_field() -> void:
	var far := [[0, 0, 1], [7, 2, 1], [6, 2, 1], [1, 1, 1]]
	assert_eq(Cloud.inward(Vector2i.ZERO, far), Vector2.ZERO)
	assert_eq(Cloud.inward(Vector2i(7, 2), far), Vector2.LEFT)
