extends GutTest

const GUARD: String = "patrol_1"


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.sneak = true
	WorldState.noah_x = 26
	WorldState.noah_y = 9
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), Vector2i(26, 6))
	var guard: Dictionary = WorldState.npcs[GUARD]
	guard.out = ""
	guard.x = 26
	guard.y = 6
	guard.path = []
	guard.states.awake = 1
	guard.dir = Rules.dir_towards(Vector2i(26, 6), WorldState.noah_cell())


func test_mask_distinguishes_unseen_safe_notice_and_catch() -> void:
	var levels: Dictionary[Vector2i, int] = {Vector2i(1, 0): 0, Vector2i(2, 0): 1, Vector2i(3, 0): 2}
	var image: Image = StealthOverlay.watch_mask(Vector2i(4, 1), levels)
	assert_eq(image.get_data(), PackedByteArray([0, 64, 128, 255]))


func test_overlay_matches_logic_and_place_perimeters_without_world_writes() -> void:
	var overlay := StealthOverlay.new()
	add_child_autofree(overlay)
	var before: String = WorldState.fingerprint()
	overlay.update_sight([GUARD])
	var map: Dictionary = Perception.danger_map(GUARD)
	assert_false(map.is_empty())
	assert_eq(overlay.sight.size(), map.size())
	for cell: Vector2i in map:
		assert_eq(overlay.sight.get(cell, -1), map[cell])
	var zones: Array[Dictionary] = Perception.zones_now()
	assert_eq_deep(overlay._access_key, zones)
	var mesh: ImmediateMesh = overlay._lines.mesh
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_eq(colors.size(), zones.size() * 8)
	for i: int in zones.size():
		var ink: Color = StealthOverlay.BORDERS[zones[i].access]
		assert_eq(colors[i * 8].to_html(false), ink.to_html(false))
	overlay.show_exposure(true)
	assert_true(overlay._warning.visible)
	overlay.show_exposure(false)
	assert_false(overlay._warning.visible)
	assert_eq(WorldState.fingerprint(), before)


func test_hearing_mark_expires_and_hides_with_listener() -> void:
	var feedback := WorldView.WatchFeedback.new()
	var guard: Dictionary = WorldState.npcs[GUARD]
	guard.heard_at = WorldState.step
	assert_true(feedback.heard_once(GUARD))
	guard.out = "gone"
	assert_false(feedback.heard_once(GUARD))
	guard.out = ""
	WorldState.step += Senses.steps("within_minutes") + 1
	assert_false(feedback.heard_once(GUARD))


func test_catches_and_debt_are_visible_without_changing_the_simulation() -> void:
	var eye := VisEye.new()
	add_child_autofree(eye)
	var guard: Dictionary = WorldState.npcs[GUARD]
	guard.catches = 2
	guard.states.debt = 1
	guard.debt_until = WorldState.step + 10
	var before: String = WorldState.fingerprint()
	eye.show_standing(GUARD)
	assert_eq(eye._ticks, 2)
	assert_true(eye._debt)
	assert_string_contains(eye.tooltip_text, "Долг")
	assert_eq(WorldState.fingerprint(), before)
