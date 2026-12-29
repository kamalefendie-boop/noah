extends GutTest
## Предметы лагеря из Blender (#489): модель, контур, содержимое видно и пропадает вместе с состоянием.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Signs = preload("res://scenes/environment_signs.gd")


class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()


func test_every_model_stands_on_the_ground_and_has_ink_and_contents() -> void:
	for kind: String in Painted.MODELS:
		var thing := Painted.new()
		add_child_autofree(thing)
		thing.setup(kind)
		assert_not_null(thing.fill, kind)
		var box := AABB()
		var outlined: bool = false
		for part: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(part.get_aabb())
			for i: int in part.mesh.get_surface_count():
				outlined = outlined or part.get_surface_override_material(i) is StandardMaterial3D
		assert_true(outlined, "%s — контур тушью" % kind)
		assert_between(box.position.y, -.08, .02, "%s у земли, камни чуть вкопаны" % kind)
		assert_between(box.end.y, .6, 1.4, kind)
		assert_lt(maxf(box.size.x, box.size.z), 1.4, "%s помещается у своей клетки" % kind)
		thing.show_full(false)
		assert_false(thing.fill.visible)


func test_barrel_shows_wine_until_it_is_empty() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(640, 360)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	screen.add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	var view: WorldView = game.view()
	var signs := Signs.new()
	view.add_child(signs)
	signs.bind(view)
	var barrel: Painted = view._object_bodies["wine_barrel"].get_node("Appearance")
	assert_true(barrel.fill.visible)
	WorldState.objects["wine_barrel"] = "drugged"
	signs._sync(false)
	assert_true(barrel.fill.visible, "отравленное глазу не видно")
	WorldState.objects["wine_barrel"] = "empty"
	signs._sync(false)
	assert_false(barrel.fill.visible)
	assert_true(barrel.visible, "сама бочка на месте")
	assert_true(view._object_bodies["supper_pot"].get_node("Appearance") is Painted)
