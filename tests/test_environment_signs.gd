extends GutTest

const Signs = preload("res://scenes/environment_signs.gd")


func before_each() -> void:
	TestKit.reset()


func test_visuals_follow_state_and_survive_restore_without_touching_world() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	var signs := Signs.new()
	view.add_child(signs)
	var before: String = WorldState.fingerprint()
	signs.bind(view)
	assert_eq(WorldState.fingerprint(), before)
	var fire: MeshInstance3D = view._object_bodies.campfire
	assert_true(fire.has_node("State/Flame"))
	var above: bool = false
	for node: Node in view.get_children():
		if node is MeshInstance3D and node.mesh is CylinderMesh and is_equal_approx(node.mesh.height, .7):
			var offset: Vector3 = node.position - fire.position
			if Vector2(offset.x, offset.z).is_zero_approx():
				above = offset.y > .45
	assert_true(above, "Котёл стоит над огнём и не перекрывает угли")
	WorldState.objects.campfire = "out"
	WorldState.objects.pots = "knocked"
	WorldState.objects.sivy_flap = "closed"
	WorldState.objects.wine_barrel = "empty"
	before = WorldState.fingerprint()
	signs._sync(false)
	assert_eq(WorldState.fingerprint(), before)
	assert_true(fire.has_node("State/Smoke"))
	assert_false(fire.has_node("State/Flame"))
	var pots: Node3D = view._object_bodies.pots.get_node("State")
	assert_gt(pots.get_child(0).position.distance_to(pots.get_child(1).position), .4)
	var flap: Node3D = view._object_bodies.sivy_flap.get_node("State")
	assert_gt((flap.get_child(0) as MeshInstance3D).mesh.get_aabb().size.y, 1.)
	assert_eq(signs._shown.wine_barrel, "empty")
	WorldState.objects.campfire = "lit"
	signs._sync(false)
	assert_true(fire.has_node("State/Flame"))
	assert_false(fire.has_node("State/Smoke"))
	assert_true(signs._sound.is_empty())


func test_hidden_states_and_crouching_are_contextual() -> void:
	assert_eq(Signs.visible_state("cask", "drugged", true), "full")
	assert_eq(Signs.visible_state("lance", "sawn", false), "ok")
	assert_eq(Signs.visible_state("lance", "sawn", true), "sawn")
	var cell := Vector2i(36, 8)
	WorldState.sneak = false
	assert_false(NoahFigure.behind_low_cover(cell))
	WorldState.sneak = true
	assert_true(NoahFigure.behind_low_cover(cell))
	assert_true(NoahFigure.behind_low_cover(Vector2i(35, 10)), "За второй клеткой поленницы")
	assert_false(NoahFigure.behind_low_cover(Vector2i(37, 8)), "В двух клетках от укрытия")


func test_distinct_short_cues_for_visible_changes() -> void:
	var sounds: Array[PackedByteArray] = []
	for kind: String in ["fire", "pots", "flap"]:
		var cue: AudioStreamWAV = Signs._cue(kind)
		assert_almost_eq(cue.get_length(), .5, .001)
		assert_false(sounds.has(cue.data))
		sounds.append(cue.data)


func test_people_explain_only_verified_traits_and_show_witnesses() -> void:
	var page := PeoplePage.new(ThemeDB.fallback_font)
	add_child_autofree(page)
	var row: Control = page._card({"subject": "yon", "portrait": "yon", "name": "А",
			"knows": ["взял вещь"], "facets": [{"label": "Привычки", "items": [
			{"text": "Первая", "use": "проверено", "level": Faces.SEEN},
			{"text": "Вторая", "use": "не открывать", "level": Faces.SEEN - 1}]}]})
	page.add_child(row)
	var witness: Label = row.find_child("witness", true, false)
	assert_eq(witness.text, "Видел, как я… взял вещь")
	var cell: VBoxContainer = row.find_child("cell_0", true, false)
	assert_eq(cell.get_child_count(), 3)
	assert_eq(cell.get_child(0).text, "Первая")
	assert_eq(cell.get_child(1).text, "проверено")
	assert_eq(cell.get_child(2).text, "Вторая" + PeoplePage.HEARD_MARK)
