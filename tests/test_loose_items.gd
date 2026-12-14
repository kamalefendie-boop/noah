extends GutTest

var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	WorldState.ground.clear()
	_view = WorldView.new()
	add_child_autofree(_view)


func test_unchanged_item_is_reused_with_focus_and_alt() -> void:
	WorldState.ground = [[12, 8, Actions.STONE_ITEM]]
	_view.refresh()
	var item: MeshInstance3D = _view._loose.get_child(0)
	_view.focus_light(Actions.STONE_ITEM, Vector2i(12, 8))
	_view.inspect_all = true
	_view._update_highlights()
	for i: int in range(9):
		_view.refresh()
	assert_eq(_view._loose.get_child_count(), 1)
	assert_same(_view._loose.get_child(0), item)
	assert_false(item.is_queued_for_deletion())
	assert_not_null(item.material_overlay)
	assert_true(_view._item_material.emission_enabled)
	_view.focus_light("", Vector2i.ZERO)
	assert_null(item.material_overlay)


func test_pick_up_move_and_restore_do_not_leave_stale_items() -> void:
	WorldState.ground = [[12, 8, Actions.STONE_ITEM], [13, 8, Actions.STONE_ITEM]]
	var saved: Dictionary = WorldState.snapshot()
	_view.refresh()
	var first: MeshInstance3D = _view._loose.get_child(0)
	var second: MeshInstance3D = _view._loose.get_child(1)
	WorldState.ground.remove_at(0)
	_view.refresh()
	assert_eq(_view._loose.get_child_count(), 1)
	assert_true(first.is_queued_for_deletion())
	assert_same(_view._loose.get_child(0), second)
	WorldState.ground[0][0] = 15
	_view.refresh()
	assert_eq(floori((_view._loose.get_child(0) as Node3D).position.x), 15)
	WorldState.restore(saved)
	_view.refresh()
	assert_eq(_view._loose.get_child_count(), 2)
	for i: int in range(2):
		var piece: MeshInstance3D = _view._loose.get_child(i)
		assert_eq(floori(piece.position.x), 12 + i)
		assert_eq(piece.get_meta("item"), Actions.STONE_ITEM)
	WorldState.ground.clear()
	_view.refresh()
	assert_eq(_view._loose.get_child_count(), 0)


func test_duplicates_and_combat_effects_expire_independently() -> void:
	Combat.no_quiet = true
	Combat.start("goblin_ravine")
	Combat.no_quiet = false
	WorldState.ground = [[12, 8, Actions.STONE_ITEM], [12, 8, Actions.STONE_ITEM]]
	WorldState.combat["knives"] = [[12, 8]]
	WorldState.combat["oil"] = [[12, 8]]
	WorldState.combat["smoke"] = [[12, 8, 3]]
	_view.refresh()
	var count: int = _view._loose.get_child_count()
	assert_gte(count, 5)
	var before: Array[Node] = _view._loose.get_children()
	WorldState.combat["smoke"][0][2] = 2
	_view.refresh()
	assert_eq(_view._loose.get_children(), before)
	WorldState.ground.pop_back()
	WorldState.combat["smoke"].clear()
	_view.refresh()
	assert_eq(_view._loose.get_child_count(), count - 2)
	WorldState.combat.clear()
	_view.refresh()
	assert_eq(_view._loose.get_child_count(), 1)
	assert_same(_view._loose.get_child(0), before[0])
