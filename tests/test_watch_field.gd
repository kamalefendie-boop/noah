extends GutTest
## Поле зрения (#39). Проверяем данные, которые получает шейдер, отдельно от цвета заливки.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_x = 17
	WorldState.noah_y = 15
	WorldState.noah_dir = 0
	WorldState.sneak = true
	for n: Dictionary in WorldState.npcs.values():
		n["out"] = "gone"
	_place("patrol_1", Vector2i(20, 15), 0)


func _place(who: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[who]
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	n["states"]["awake"] = 1
	n["out"] = ""
	n["notice"] = 0
	n["chase"] = 0


func _mask(watchers: Array[String]) -> Image:
	return StealthOverlay.watch_mask(ArcData.map_size(), StealthOverlay.visible_cells(watchers))


func test_asymmetric_map_has_no_flipped_rows_or_bleeding() -> void:
	var cells: Dictionary[Vector2i, int] = {Vector2i(2, 0): 1, Vector2i(0, 1): 2}
	var mask: Image = StealthOverlay.watch_mask(Vector2i(3, 2), cells)
	assert_eq(mask.get_format(), Image.FORMAT_R8)
	assert_eq(mask.get_data(), PackedByteArray([0, 0, 128, 255, 0, 0]))
	assert_eq(StealthOverlay.watch_mask(Vector2i(3, 2), {}).get_data(), PackedByteArray([0, 0, 0, 0, 0, 0]))


func test_day_and_night_match_perception_in_every_cell() -> void:
	var origin: Vector2i = WorldState.person_cell("patrol_1")
	var dir: int = WorldState.person_dir("patrol_1")
	var size: Vector2i = ArcData.map_size()
	var daylight: PackedByteArray
	for hour: int in [12, 23]:
		WorldState.step = Clock.time_to_step(2, hour, 0)
		WorldState.noah_woke_at = WorldState.step
		var mask: PackedByteArray = _mask(["patrol_1"]).get_data()
		var expected: PackedByteArray = PackedByteArray()
		for y: int in range(size.y):
			for x: int in range(size.x):
				var cell: Vector2i = Vector2i(x, y)
				var seen: bool = Perception.can_see_cell(origin, dir, cell)
				if cell == WorldState.noah_cell():
					seen = Perception.can_see("patrol_1", "noah")
				expected.append((255 if Perception.in_center(origin, dir, cell) else 128) if seen else 0)
		assert_eq(mask, expected, "Поле зрения в %d часов" % hour)
		if hour == 12:
			daylight = mask
		else:
			assert_ne(mask, daylight, "При смене освещения поле обновилось")


func test_hover_isolates_one_observer_and_center_wins_over_edge() -> void:
	_place("yon", Vector2i(20, 17), 0)
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var cell: Vector2i = Vector2i(22, 17)
	var all: Array[String] = view._watchers()
	assert_eq(all.size(), 2)
	assert_eq(_mask(all).get_pixelv(cell).r8, 255)
	all.reverse()
	assert_eq(_mask(all).get_pixelv(cell).r8, 255)
	view.hover_cell = WorldState.person_cell("patrol_1")
	assert_eq(view._watchers(), ["patrol_1"])
	assert_eq(_mask(view._watchers()).get_pixelv(cell).r8, 128)


func test_field_excludes_hidden_noah_and_cells_behind_cover() -> void:
	_place("patrol_1", Vector2i(20, 15), 4)
	var cell: Vector2i = WorldState.noah_cell()
	assert_eq(_mask(["patrol_1"]).get_pixelv(cell).r8, 255)
	WorldState.hidden = true
	assert_false(Perception.can_see("patrol_1", "noah"))
	assert_eq(_mask(["patrol_1"]).get_pixelv(cell).r8, 0)
	_place("patrol_1", Vector2i(10, 9), 2)
	assert_eq(_mask(["patrol_1"]).get_pixelv(Vector2i(10, 13)).r8, 0)


func test_attention_and_chase_are_separate_from_the_field() -> void:
	var n: Dictionary = WorldState.npcs["patrol_1"]
	var before: PackedByteArray = _mask(["patrol_1"]).get_data()
	assert_eq(Perception.notice_mark("patrol_1"), "")
	n["notice"] = Senses.notice_glance()
	assert_eq(Perception.notice_mark("patrol_1"), "?")
	assert_eq(_mask(["patrol_1"]).get_data(), before)
	n["chase"] = WorldState.step + 1
	assert_eq(Perception.notice_mark("patrol_1"), "!")
	assert_eq(_mask(["patrol_1"]).get_data(), before)


func test_material_reuses_mask_and_hides_when_no_one_watches() -> void:
	var overlay: StealthOverlay = StealthOverlay.new()
	add_child_autofree(overlay)
	var before: String = WorldState.fingerprint()
	var head: Dictionary = Head.to_dict()
	overlay.update_sight([])
	assert_false(overlay._watch.visible)
	overlay.update_sight(["patrol_1"])
	var field: ShaderMaterial = overlay._watch.material_override as ShaderMaterial
	var texture: ImageTexture = field.get_shader_parameter("sight")
	assert_true(overlay._watch.visible)
	assert_eq(texture.get_size(), Vector2(ArcData.map_size()))
	overlay.update_sight([])
	assert_false(overlay._watch.visible)
	overlay.update_sight(["patrol_1"])
	assert_true(overlay._watch.visible)
	assert_eq(field.get_shader_parameter("sight"), texture)
	assert_eq(WorldState.fingerprint(), before)
	assert_eq(Head.to_dict(), head)
	WorldState.sneak = false
	overlay.update_sight(["patrol_1"])
	assert_false(overlay._watch.visible)
