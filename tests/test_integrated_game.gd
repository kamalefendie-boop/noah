extends GutTest
## Сочетание систем в сюжетной игре. Отдельные тесты боя и полигона не ловят
## потерю привязки эффектов или меток к новому виду после восстановления.

const Signs = preload("res://scenes/environment_signs.gd")
const Marks = preload("res://scenes/interactions/marks.gd")
const Hold = preload("res://impact/hold.gd")
const Hearth = preload("res://wash/hearth.gd")
const Trail = preload("res://trace/trail.gd")

class Story extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func after_each() -> void:
	World.skipping = false
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()


func _check_view(game: Story) -> void:
	var view := game.view()
	var stage := view.get_node("CampBackdrop")
	assert_true(game.camera().rotation_degrees.is_equal_approx(Vector3(-40, 45, 0)))
	assert_eq(stage.get("hero"), view.noah)
	assert_eq(view.get_children().filter(func(n: Node) -> bool: return n is Signs).size(), 1)
	assert_eq(view.get_children().filter(func(n: Node) -> bool: return n is Marks).size(), 1)
	assert_eq(game._marks.view, view)
	assert_eq(game._marks.hud, game._hud)
	assert_eq(game._combat_hud.view, view)
	assert_true(game._cursor_note.has_method("present"))
	var barrel: MeshInstance3D = view._object_bodies["wine_barrel"]
	assert_true(barrel.has_node("State"))
	assert_true(barrel.has_node("Appearance"))
	assert_true(view._impact_hold is Hold)
	assert_gt(Hold.duration("heavy_axe", "armor"), 0.0)
	assert_eq(view._impact_hold.remaining, 0.0)
	var before := WorldState.fingerprint()
	view.trace_attack()
	if InkFx.can_show():
		assert_true(view._edge_trace is Trail)
		assert_eq(view.wash.hearths.size(), 2)
		var props: Dictionary = stage.get("objects")
		for key: String in ["big_fire", "small_fire"]:
			var count := 0
			var lights := (props[key] as Node).get_children().filter(func(n: Node) -> bool: return n is OmniLight3D)
			assert_eq(lights.size(), 1, key)
			for hearth: Hearth in view.wash.hearths:
				if hearth.prop == props[key]:
					count += 1
					assert_not_null(hearth.fire)
					assert_false(hearth.surfaces.is_empty())
			assert_eq(count, 1, key)
	else:
		assert_null(view.wash)
		assert_null(view._edge_trace)
	assert_eq(WorldState.fingerprint(), before)


func test_story_view_keeps_interactions_and_effects_after_rebuild() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := Story.new()
	game.add_child(CameraFollow.new())
	screen.add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	_check_view(game)
	var previous := game.view()
	var old_marks := game._marks
	game._rebuild_view()
	assert_true(previous.is_queued_for_deletion())
	assert_ne(game.view(), previous)
	assert_ne(game._marks, old_marks)
	_check_view(game)
