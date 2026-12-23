extends GutTest
## Звук костра (#432): чем ближе Ной, тем слышнее; погас, далеко, меню и показ смерти — тишина.

const Signs = preload("res://scenes/environment_signs.gd")
const Props = preload("res://scenes/levels/camp_utensils.gd")

var _fire: FireSound


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	_fire = FireSound.new()
	add_child_autofree(_fire)


func _hearth(cell: Vector2i) -> Node3D:
	var node: Node3D = Node3D.new()
	add_child_autofree(node)
	node.global_position = WorldView.cell_center(cell)
	node.add_to_group(FireSound.GROUP)
	return node


func test_numbers_and_file_are_in_place() -> void:
	var info: Dictionary = Sfx.event_info(FireSound.EVENT)
	assert_gt(float(info["far"]), float(info["near"]))
	assert_true(Sfx.files.has(FireSound.EVENT))
	assert_has(Sfx.licensed_files(), "fire_near.ogg")


func test_closer_is_louder_and_far_is_silent() -> void:
	assert_eq(FireSound.share(0.0, 2.0, 12.0), 1.0)
	assert_eq(FireSound.share(2.0, 2.0, 12.0), 1.0)
	assert_gt(FireSound.share(4.0, 2.0, 12.0), FireSound.share(7.0, 2.0, 12.0))
	assert_eq(FireSound.share(12.0, 2.0, 12.0), 0.0)
	var far: int = int(Sfx.event_info(FireSound.EVENT)["far"])
	var node: Node3D = _hearth(WorldState.noah_cell() + Vector2i(far + 1, 0))
	_fire.advance(5.0, false)
	assert_false(_fire.player.playing, "далеко — тишина")
	node.global_position = WorldView.cell_center(WorldState.noah_cell() + Vector2i(1, 0))
	_fire.advance(5.0, false)
	assert_eq(_fire.level, 1.0, "у огня — в полную силу")
	assert_true(_fire.player.playing)
	assert_true((_fire.player.stream as AudioStreamOggVorbis).loop, "по кругу")


func test_two_fires_never_exceed_full_and_hidden_is_silent() -> void:
	var a: Node3D = _hearth(WorldState.noah_cell())
	var b: Node3D = _hearth(WorldState.noah_cell())
	assert_eq(_fire.wanted(WorldView.cell_center(WorldState.noah_cell())), 1.0)
	a.hide()
	b.remove_from_group(FireSound.GROUP)
	assert_eq(_fire.wanted(WorldView.cell_center(WorldState.noah_cell())), 0.0)


func test_death_show_and_menu_fade_it_out() -> void:
	_hearth(WorldState.noah_cell())
	_fire.advance(5.0, false)
	_fire.advance(FireSound.EASE * 0.5, true)
	assert_almost_eq(_fire.level, 0.5, 0.01, "уходит плавно")
	_fire.advance(5.0, true)
	assert_false(_fire.player.playing)


func test_burning_fire_is_marked_and_dead_one_is_not() -> void:
	var signs: Node = Signs.new()
	autofree(signs)
	for out: bool in [false, true]:
		var model: Node3D = Props.new()
		autofree(model)
		signs.call("_hearth", model, false, out)
		assert_eq(model.is_in_group(FireSound.GROUP), not out)


func test_painted_camp_fires_sound_where_they_burn() -> void:
	TestKit.reset(1, true)
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(game)
	Clock.running = false
	var stage: Node = (game.call("view") as Node).get_node("CampBackdrop")
	var objects: Dictionary = stage.get("objects")
	for id: String in ["big_fire", "small_fire"]:
		var hearth: Node3D = objects[id]
		assert_true(hearth.is_in_group(FireSound.GROUP), id)
		assert_eq(_fire.wanted(hearth.global_position), 1.0, "%s: у огня — в полную силу" % id)
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()
