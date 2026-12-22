extends GutTest
## Настоящие размеры меню и строк после обновления камеры.
const Camp = preload("res://scenes/exploration/exploration.gd")

var camp: Camp
var screen: SubViewport
var view: WorldView


func before_each() -> void:
	TestKit.reset()
	Settings.load_from("user://field_layout_test.json")
	screen = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	add_child_autofree(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	screen.add_child(camp)
	view = camp._view
	Clock.running = false
	World.step()
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	WorldState.step = Clock.time_to_step(1, 11, 20)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_x = 20
	WorldState.noah_y = 19
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	WorldState.path.clear()
	for npc: Dictionary in WorldState.npcs.values():
		npc["out"] = "gone"
	var x: int = 21
	for id: String in ["yon", "sivy", "patrol_1"]:
		var npc: Dictionary = WorldState.npcs[id]
		npc["out"] = ""
		npc["x"] = x
		npc["y"] = x - 3
		npc["path"] = []
		npc["states"]["awake"] = 1
		npc["notice"] = 1
		npc["chase"] = 0
		x += 1
	view._update_noah()
	view._update_people()
	camp._camera.position = view.noah.position + camp._camera.global_basis.z * Camp.CAMERA_DISTANCE
	camp._on_ticked()
	_frame()
	Thoughts.clear()


func after_each() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	Clock.running = false
	LoopManager.booted = false
	Settings.load_from(TestKit.SETTINGS)
	Thoughts.clear()


func _frame() -> void:
	camp._camera.force_update_transform()
	camp._update_player_view()
	camp._update_edge_people()
	view._process(0.0)
	camp._field_layout.arrange()


func test_menu_follows_target_and_avoids_people_and_names() -> void:
	var target: MeshInstance3D = view._people["yon"]["body"]
	camp._open_person("yon", false)
	await get_tree().process_frame
	for resolution: Vector2i in [Vector2i(1152, 648), Vector2i(1920, 1080)]:
		screen.size = resolution
		for zoom: float in [7.0, 13.0]:
			camp._camera.size = zoom
			camp._camera.h_offset = 0.0
			camp._camera.force_update_transform()
			var start: float = camp._camera.unproject_position(target.global_position).x
			for offset: float in [0.5, 0.96, 0.04]:
				camp._camera.h_offset = (start - resolution.x * offset) * zoom / resolution.y
				_frame()
				view._pointed = target
				view._update_people()
				view._figure_labels.layout(camp._camera, view.noah, view._people, view._units, target)
				# Открытая панель места не меняет (#503); обходить людей и имена обязана заново открытая.
				camp.menu._pinned = Vector2.INF
				camp._field_layout.arrange()
				var panel: Rect2 = camp.menu.get_global_rect()
				assert_true(camp.menu.visible)
				assert_true(screen.get_visible_rect().encloses(panel))
				assert_false(panel.has_point(camp._camera.unproject_position(target.global_position)))
				for rect: Rect2 in view._figure_labels._occupied:
					assert_false(panel.intersects(rect), "%s, %s, %s" % [resolution, zoom, offset])
				assert_has(camp._places.reserved, panel)
	camp.menu.close()
	_frame()
	assert_false(camp._places.reserved.has(camp.menu.get_global_rect()))
	camp._open_person("yon", false)
	assert_true(camp.menu.visible)
	camp._camera.h_offset = camp._camera.size * 2
	_frame()
	assert_false(camp.menu.visible, "Цель ушла за край экрана")


func test_zone_yields_to_specific_object_with_alt() -> void:
	WorldState.noah_x = 22
	WorldState.noah_y = 21
	view.inspect_all = true
	view._update_noah()
	camp._camera.position = view.noah.position + camp._camera.global_basis.z * Camp.CAMERA_DISTANCE
	_frame()
	var visible: int = 0
	for label: Label3D in view._objects.values():
		if label.is_visible_in_tree():
			visible += 1
			var scale: float = label.pixel_size * screen.size.y / camp._camera.size
			var center: Vector2 = camp._camera.unproject_position(label.global_position) + label.offset * Vector2(1, -1) * scale
			var found: bool = false
			for rect: Rect2 in camp._places.reserved:
				if rect.get_center().is_equal_approx(center):
					found = true
					var area: Rect2 = Wayfinding.label_rect(center, Vector2(110, 22), screen.get_visible_rect(), camp._places.reserved)
					assert_false(area.intersects(rect))
			assert_true(found)
	assert_gt(visible, 0)
	var bounds: Rect2 = Rect2(0, 0, 150, 60)
	assert_false(Wayfinding.label_rect(bounds.get_center(), Vector2(90, 20), bounds, [bounds]).has_area())


func test_warning_precedes_wrapped_thought_above_actions() -> void:
	var line: String = "Если не успею до смены караула, придётся искать другой путь через лагерь. ".repeat(2).strip_edges()
	camp._think("guess", line)
	camp._think("last_warning", "Пора уходить")
	camp._update_thoughts(0.0)
	assert_string_contains(camp._thought.text, "Пора уходить")
	camp._update_thoughts(Thoughts.duration("Пора уходить") + 0.1)
	Thoughts.step_taken()
	camp._update_thoughts(0.0)
	for resolution: Vector2i in [Vector2i(1152, 648), Vector2i(1920, 1080)]:
		screen.size = resolution
		_frame()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_string_contains(camp._thought.text, line)
		assert_true(camp._thought.visible)
		assert_lte(camp._thought.size.x, 561.0)
		assert_gt(camp._thought.get_line_count(), 1)
		assert_lte(camp._thought.get_global_rect().end.y, camp._hud.buttons_box.get_global_rect().position.y)
