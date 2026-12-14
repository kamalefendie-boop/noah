extends GutTest
## Настоящий лагерь в отдельном окне. Размер меняется без шага мира.
const SIZES: Array[Vector2i] = [
	Vector2i(1152, 648), Vector2i(1280, 800), Vector2i(1600, 675), Vector2i(1920, 1080),
]
var screen: SubViewport
var camp: Node3D
var hud: Hud
var combat: CombatHud
var strip: CombatHud.TurnStrip


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	LoopManager.save()
	screen = SubViewport.new()
	screen.size = SIZES[0]
	screen.own_world_3d = true
	add_child(screen)
	camp = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	screen.add_child(camp)
	Clock.running = false
	hud = camp.get("_hud")
	combat = camp.get("_combat_hud")
	strip = hud.turn_strip
	Combat.no_quiet = true
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	camp._on_ticked()
	move_cursor(Vector2(800, 350))


func move_cursor(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	screen.push_input(motion, true)


func after_each() -> void:
	screen.free()
	Clock.running = false
	LoopManager.booted = false
	Combat.no_quiet = false
	SessionLog.stop()
	Thoughts.clear()


func test_queue_and_status_after_resize_without_advancing_turn() -> void:
	assert_true(Combat.is_noah_turn())
	var original: Array[Dictionary] = Combat.queue_view()
	request_help(true)
	await wait_process_frames(5)
	assert_true(strip.queue.is_visible_in_tree())
	var order: String = strip.queue.get_parsed_text()
	assert_string_contains(order, "▸ Ной")
	assert_string_contains(order, "Далее")
	assert_eq(order.count("Далее"), 1)
	for window: Vector2i in SIZES:
		screen.size = window
		await wait_process_frames(5)
		check_header(window)
		assert_eq(Combat.queue_view(), original)
		assert_eq(strip.queue.get_parsed_text(), order)


func check_header(window: Vector2i) -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(window))
	var queue: Rect2 = strip.queue.get_global_rect()
	var status: Rect2 = strip.status.get_global_rect()
	var help: Rect2 = strip.controls.get_global_rect()
	assert_true(bounds.encloses(strip.get_global_rect()))
	assert_true(queue.has_area())
	assert_true(status.has_area())
	assert_true(strip.controls.is_visible_in_tree())
	assert_lte(queue.end.y, status.position.y)
	assert_lte(status.end.y, help.position.y)
	assert_almost_eq(queue.get_center().x, window.x * 0.5, 1.0, str(window))
	assert_lte(strip.queue.get_content_height(), int(queue.size.y) + 1)
	assert_false(strip.get_global_rect().intersects(combat._label.get_global_rect()))


func test_long_names_wrap_and_shrink_again() -> void:
	request_help(true)
	for unit: Dictionary in WorldState.combat["units"].values():
		unit["name"] = "Разведчик из далёкого горного отряда"
	strip.refresh(false)
	await wait_process_frames(5)
	check_header(SIZES[0])
	var tall: float = strip.queue.size.y
	assert_gt(tall, 30.0)
	screen.size = SIZES[-1]
	await wait_process_frames(5)
	check_header(SIZES[-1])
	assert_lt(strip.queue.size.y, tall)


func test_portraits_show_remaining_wounds_in_both_styles() -> void:
	# Дождаться отложенной инициализации лагеря до сравнения состояния мира.
	await wait_process_frames(5)
	var old_drops: bool = Settings.wound_drops
	var entries: Array[Dictionary] = Combat.queue_view()
	var hero: int = entries.find_custom(func(e: Dictionary) -> bool: return e["uid"] == Combat.NOAH)
	var npc: int = entries.find_custom(func(e: Dictionary) -> bool: return e["uid"] != Combat.NOAH)
	var unit: Dictionary = WorldState.combat["units"][entries[npc]["uid"]]
	unit["npc"] = ""
	unit["wounds_max"] = 3
	unit["wounds"] = 1
	WorldState.noah_wounds = 1
	for drops: bool in [false, true]:
		Settings.wound_drops = drops
		var before: String = WorldState.fingerprint()
		strip.refresh(false)
		assert_eq(WorldState.fingerprint(), before)
		await wait_process_frames(4)
		assert_true(strip.portraits.is_visible_in_tree())
		assert_false(strip.queue.visible)
		var noah: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.get_child(hero).get_child(1)
		var other: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.get_child(npc).get_child(1)
		assert_true(noah.face.visible)
		assert_not_null(noah.face.texture)
		move_cursor(noah.get_global_rect().get_center())
		assert_eq(screen.gui_get_hovered_control(), noah)
		assert_false(noah.title.visible)
		assert_eq(noah.tooltip_text, "Ной\nОсталось ран: 1½")
		assert_eq(noah.marks.count, 2)
		assert_true(noah.marks.half_last)
		assert_eq(noah.marks.drops, drops)
		assert_true(other.title.visible)
		assert_eq(other.title.text, entries[npc]["name"])
		assert_eq(other.marks.count, 2)
		assert_false(other.marks.half_last)
		assert_eq(other.marks.drops, drops)
		assert_eq(WorldState.fingerprint(), before)
	Settings.wound_drops = old_drops
	WorldState.noah_wounds = 2
	unit["npc"] = "yon"
	unit["wounds"] = 2
	strip.refresh(false)
	var first: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.get_child(hero).get_child(1)
	var second: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.get_child(npc).get_child(1)
	assert_eq(first.marks.count, 1)
	assert_false(first.marks.half_last)
	assert_true(second.face.visible)
	assert_false(second.title.visible)
	assert_eq(second.marks.count, 1)
	assert_string_contains(second.tooltip_text, str(entries[npc]["name"]))


func test_portraits_follow_turn_resize_and_playback() -> void:
	var c: Dictionary = WorldState.combat
	var entries: Array[Dictionary] = Combat.queue_view()
	c["qi"] = 0
	strip.refresh(false)
	assert_eq(strip.portraits.get_child(0).get_child(0).text, "▸")
	c["qi"] = 1
	c["units"][entries[2]["uid"]]["out"] = "dead"
	for unit: Dictionary in c["units"].values():
		unit["name"] = "Разведчик из далёкого горного отряда"
	strip.refresh(false)
	var order: Array[Dictionary] = Combat.queue_view()
	assert_eq(order.size(), entries.size() - 1)
	for window: Vector2i in SIZES:
		screen.size = window
		await wait_process_frames(5)
		var area: Rect2 = strip.portraits.get_global_rect()
		assert_true(area.has_area())
		assert_true(Rect2(Vector2.ZERO, Vector2(window)).encloses(strip.get_global_rect()))
		assert_lte(area.end.y, strip.status.get_global_rect().position.y)
		assert_eq(strip.portraits.get_child_count(), order.size())
		var next_count: int = 0
		for i: int in range(order.size()):
			var row: Control = strip.portraits.get_child(i)
			var prefix: Label = row.get_child(0)
			var fighter: CombatHud.TurnStrip.TurnPortraits.Fighter = row.get_child(1)
			assert_true(area.encloses(row.get_global_rect()))
			assert_true(fighter.tooltip_text.begins_with(str(order[i]["name"]) + "\n"))
			assert_eq(fighter.modulate != Color.WHITE, i == 0)
			assert_eq(prefix.visible and prefix.text == "▸", i == 1)
			if prefix.visible and prefix.text == "Далее":
				next_count += 1
		assert_eq(next_count, 1)
		assert_eq(Combat.queue_view(), order)
	request_help(true)
	assert_false(strip.portraits.visible)
	assert_true(strip.queue.visible)
	request_help(false)
	assert_true(strip.portraits.visible)
	strip.refresh(true)
	assert_false(strip.portraits.visible)
	assert_false(strip.queue.visible)


func test_help_recalls_only_announced_goal_on_request() -> void:
	assert_true(strip.controls.visible)
	assert_string_contains(strip.controls.text, "F — поворот телом")
	var goal: String = str(Combat.combats["goblin_ravine"]["goals"][0]["thought"])
	Thoughts.clear()
	WorldState.combat["turn"] = 2
	strip.refresh(false)
	assert_false(strip.controls.visible)
	var before: String = WorldState.fingerprint()
	request_help(true)
	assert_true(strip.controls.visible)
	assert_string_contains(strip.controls.text, goal)
	request_help(false)
	assert_false(strip.controls.visible)
	assert_eq(WorldState.fingerprint(), before)
	# В другом бою без объявления прежнюю цель вспоминать нельзя.
	WorldState.combat = WorldState.combat.duplicate(true)
	request_help(true)
	assert_false(strip.controls.text.contains(goal))
	request_help(false)


func request_help(pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_ALT
	event.pressed = pressed
	screen.push_input(event, true)


func test_cursor_and_preview_fit_near_edges() -> void:
	var view: WorldView = combat.view
	view.set_process(false)
	view.sector_uid = str(WorldState.combat["units"].keys()[0])
	for window: Vector2i in SIZES:
		screen.size = window
		var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(window))
		for fraction: Vector2 in [Vector2.ZERO, Vector2.ONE, Vector2(1, 0), Vector2(0, 1),
				Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0.5, 0), Vector2(0.5, 1)]:
			var point: Vector2 = fraction * (Vector2(window) - Vector2.ONE)
			move_cursor(point)
			await wait_process_frames(3)
			var tip: Rect2 = combat._tip.get_global_rect()
			assert_true(combat._hover.is_visible_in_tree())
			assert_true(bounds.encloses(tip), str(point))
			assert_false(tip.intersects(strip.get_global_rect()), str(point))
			assert_false(tip.intersects(hud.inventory.get_global_rect()), str(point))
			assert_false(tip.intersects(combat._label.get_global_rect()), str(point))
			assert_false(tip.grow(12).has_point(point), str(point))
			assert_true(tip.encloses(combat._cursor.get_global_rect()))
			assert_true(tip.encloses(combat._hover.get_global_rect()))
			if combat._bar.visible:
				assert_true(tip.encloses(combat._bar.get_global_rect()))


func test_turn_playback_and_outdated_hover() -> void:
	hud.playing = true
	assert_string_contains(strip.status.text, "Ход остальных")
	assert_false(strip.controls.visible)
	hud.playing = false
	assert_string_contains(strip.status.text, "Твой ход")
	combat.view.set_process(false)
	combat.view.sector_uid = str(WorldState.combat["units"].keys()[0])
	await wait_process_frames(4)
	assert_true(combat._hover.is_visible_in_tree())
	var size_with_preview: Vector2 = combat._tip.size
	combat.view.sector_uid = "missing"
	await wait_process_frames(4)
	assert_false(combat._hover.visible)
	assert_false(combat._bar.visible)
	assert_lt(combat._tip.size.x, size_with_preview.x)
	WorldState.combat["acted"] = true
	WorldState.combat["moves"] = 0
	hud._refresh_combat()
	assert_string_contains(strip.status.text, "Ход потрачен")


func test_action_and_log_remain_readable() -> void:
	combat.push("Длинное сообщение о том, что только что произошло на поле боя.")
	combat.push("Ещё одно сообщение")
	WorldState.combat["acted"] = true
	strip.refresh(false)
	await wait_process_frames(4)
	assert_string_contains(combat._cursor.text, "действие потрачено")
	assert_string_contains(hud.inventory.body.text, " из ")
	assert_string_contains(hud.inventory.items.text, "Ножи")
	for word: String in ["шагов", "действие", "ножей", "ран "]:
		assert_false(strip.status.text.contains(word))
	assert_true(combat._label.get_global_rect().has_area())
	assert_false(combat._label.get_global_rect().intersects(strip.get_global_rect()))
	assert_eq(combat.lines().size(), 3)
	WorldState.combat = {}
	strip.refresh(false)
	await wait_process_frames(2)
	assert_false(strip.visible)
	assert_false(combat._tip.visible)
	assert_eq(combat.lines().size(), 3)
