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
var old_rehearsal: bool


func before_each() -> void:
	old_rehearsal = NoahFigure.rehearse_throws
	TestKit.reset()
	Thoughts.clear()
	LoopManager.save()
	screen = SubViewport.new()
	screen.size = SIZES[0]
	screen.own_world_3d = true
	add_child(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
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
	# До появления ленты лучник достаёт лук. Прокручиваем только вступление.
	var stage: WorldView = camp.view()
	var step := WorldState.step
	for figure: PersonFigure in stage._drawing:
		if figure.drawing():
			figure._anim.advance(figure._anim.current_animation_length)
	stage._advance_play(.0)
	camp._sync_combat_playback()
	assert_eq(WorldState.step, step)
	assert_false(stage.is_playing())
	move_cursor(Vector2(800, 350))


func move_cursor(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	screen.push_input(motion, true)


func after_each() -> void:
	NoahFigure.rehearse_throws = old_rehearsal
	screen.free()
	Clock.running = false
	LoopManager.booted = false
	Combat.no_quiet = false
	SessionLog.stop()
	Thoughts.clear()


func test_skill_art_tracks_throwable_and_precise_mode() -> void:
	WorldState.items["pockets"] = ["smoke_pot"]
	hud.throw_item = "knife"
	hud.refresh()
	var blade := CardArt.combat_icon("knife_close", null)
	var aim := CardArt.combat_icon("throwing", null)
	assert_not_null(blade)
	assert_not_null(aim)
	assert_ne(blade, aim)
	assert_same(hud.throw_btn.icon, blade)
	assert_same(hud.precise_btn().icon, aim)
	var panel: FightPanel = camp.get("fight_panel")
	panel.show()
	panel.refresh()
	var count := hud.precise_btn().get_node("KnifeCount") as Label
	assert_false(hud.throw_btn.has_node("KnifeCount"))
	assert_eq(count.text, "4")
	hud.toggle_precise()
	assert_true(hud.precise_btn().button_pressed)
	assert_eq(count.text, "4")
	var pot := panel._things.get_child(1) as Button
	assert_not_null(pot.icon)
	assert_same(pot.icon, load(FightPanel.SMOKE_ICON_PATH))
	assert_eq(pot.get_theme_color("icon_normal_color"), UiSigns.PALE)
	assert_eq(pot.get_theme_color("icon_pressed_color"), UiSigns.JADE)
	pot.pressed.emit()
	panel.refresh()
	assert_true(pot.button_pressed)
	assert_eq(hud.throw_item, "smoke_pot")
	assert_eq(count.text, "4")
	assert_same(hud.throw_btn.icon, blade)
	assert_false(hud.precise_btn().disabled)
	assert_false(hud.precise)
	hud.throw_btn.pressed.emit()
	panel.refresh()
	assert_false(pot.button_pressed)
	assert_true(hud.melee_only)
	assert_eq(hud.throw_item, "knife")
	assert_ne(hud.selected_attack("g_archer").action, "throw")
	hud.toggle_precise()
	assert_false(hud.melee_only)
	assert_true(hud.precise)
	WorldState.items["knives"] = 3
	panel.refresh()
	assert_eq(count.text, "3")


func test_stealth_tint_tracks_hidden_without_spending_an_action() -> void:
	Head.skills["stealth"] = 3
	WorldState.step = Clock.time_to_step(2, 21, 30)
	for hidden: bool in [false, true, false]:
		WorldState.hidden = hidden
		hud.refresh()
		var hide := hud.action_button("chide") as Button
		assert_not_null(hide)
		if hide == null:
			return
		assert_eq(hide.get_theme_color("icon_normal_color"), UiSigns.JADE if hidden else UiSigns.PALE)
		assert_not_null(hide.icon)
		assert_same(hide.icon, CardArt.combat_icon("stealth", null))
		assert_eq((hide.get_child(0) as Label).text, "2")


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
		unit["name"] = "Разведчик из далёкого горного отряда пограничной стражи"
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
		var noah: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(hero)
		var other: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(npc)
		assert_true(noah.face.visible)
		assert_not_null(noah.face.texture)
		move_cursor(noah.get_global_rect().get_center())
		assert_eq(screen.gui_get_hovered_control(), noah)
		assert_false(noah.title.visible)
		assert_eq(noah.tooltip_text, "Ной\nДо поражения: 1½")
		assert_eq(noah.marks.count, 2)
		assert_true(noah.marks.half_last)
		assert_eq(noah.marks.drops, drops)
		assert_true(other.face.visible)
		assert_false(other.title.visible)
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
	var first: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(hero)
	var second: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(npc)
	assert_eq(first.marks.count, 1)
	assert_false(first.marks.half_last)
	assert_true(second.face.visible)
	assert_false(second.title.visible)
	assert_eq(second.marks.count, 1)
	assert_string_contains(second.tooltip_text, str(entries[npc]["name"]))


func test_rehearsal_click_repeats_without_minigame_projectile_or_world_step() -> void:
	NoahFigure.rehearse_throws = true
	var view: WorldView = combat.view
	var fig: NoahFigure = view.figure
	var player: AnimationPlayer = fig._noah_anim
	var event: Dictionary = Combat.knife_event
	var before: String = WorldState.fingerprint()
	fig.animate(1.2)
	assert_false(fig._held_knife.main.visible)
	for part: String in ["precise", "body", "body"]:
		hud.throw_at("g_archer", part)
		assert_true(view.is_playing())
		assert_true(strip.throwing)
		assert_false(hud.minigame.visible)
		assert_false(view._knife_pending)
		assert_true(player.current_animation.begins_with("rehearsal/"))
		assert_eq(player.current_animation.ends_with("_precise"), part == "precise")
		fig.pause_throw(true)
		assert_false(player.active)
		fig.pause_throw(false)
		player.advance(player.current_animation_length + 0.02)
		view._process(0.01)
		camp._sync_combat_playback()
		assert_false(view.is_playing())
		assert_false(strip.throwing)
		assert_eq(player.current_animation, "idle")
		assert_true(is_same(Combat.knife_event, event))
		assert_eq(WorldState.fingerprint(), before)


func test_ravine_portraits_and_throw_before_impact() -> void:
	combat.view.hover_cell = CombatGrid.noah()
	combat.view.inspect_all = true
	camp._update_wayfinding(null, screen.get_visible_rect())
	assert_true(camp._places._labels.is_empty())
	var entries: Array[Dictionary] = Combat.queue_view()
	var expected: Dictionary = {"g_archer": "goblin_archer", "g_cutter": "goblin"}
	assert_eq(entries.size(), 3)
	strip.refresh(false)
	for i: int in entries.size():
		var uid: String = entries[i]["uid"]
		var fighter: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(i)
		assert_true(fighter.face.visible)
		assert_false(fighter.title.visible)
		if uid != Combat.NOAH:
			assert_has(expected, uid)
			assert_eq(fighter.face.texture.resource_path, "res://art/portraits/%s/calm.png" % expected[uid])
			expected.erase(uid)
	assert_true(expected.is_empty())
	hud.throw_at("g_archer", "body")
	assert_true(combat.view.throwing())
	assert_true(strip.throwing)
	assert_true(strip.portraits.visible)
	assert_eq(strip.portraits.shown(), 3)
	combat.view.figure._noah_anim.advance(1.9)
	await wait_process_frames(3)
	assert_false(strip.throwing)
	assert_eq(strip.portraits.shown(), 2)


func test_portraits_follow_turn_resize_and_playback() -> void:
	var c: Dictionary = WorldState.combat
	var entries: Array[Dictionary] = Combat.queue_view()
	c["qi"] = 0
	strip.refresh(false)
	assert_eq(strip.portraits.slot(0).frame.border_width_top, 2)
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
		assert_false(strip.status.visible, "чей ход — рамкой, а не строкой (#548)")
		assert_eq(strip.portraits.shown(), order.size())
		var highlighted: int = 0
		for i: int in range(order.size()):
			var fighter: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(i)
			assert_true(area.encloses(fighter.get_global_rect()))
			assert_true(fighter.tooltip_text.begins_with(str(order[i]["name"]) + "\n"))
			assert_eq(fighter.modulate != Color.WHITE, i == 0)
			assert_eq(fighter.frame.border_width_top == 2, i == 1)
			if fighter.frame.border_width_top == 2:
				highlighted += 1
		assert_eq(highlighted, 1)
		assert_eq(Combat.queue_view(), order)
	request_help(true)
	assert_false(strip.portraits.visible)
	assert_true(strip.queue.visible)
	request_help(false)
	assert_true(strip.portraits.visible)
	# В ход остальных очередь остаётся (#536): рамка на том, кто действует, раны — до его хода.
	var k: int = order.find_custom(func(e: Dictionary) -> bool: return e["uid"] != Combat.NOAH)
	var foe: String = str(order[k]["uid"])
	var before: int = strip.portraits.slot(k).marks.count
	c["units"][foe]["wounds"] = 1
	strip.acting = foe
	strip.refresh(true)
	assert_true(strip.portraits.visible)
	assert_false(strip.queue.visible)
	assert_eq(strip.portraits.slot(k).frame.border_width_top, 2)
	assert_eq(strip.portraits.slot(1 - k).frame.border_width_top, 1)
	assert_eq(strip.portraits.slot(k).marks.count, before)
	assert_eq(strip.status.text, "Ходит: %s" % Combat.unit_name(c, foe))
	strip.acting = ""
	strip.refresh(false)
	assert_lt(strip.portraits.slot(k).marks.count, before)


func test_help_recalls_only_announced_goal_on_request() -> void:
	assert_false(strip.controls.visible)
	assert_false(strip._paper.draw_center)
	request_help(true)
	assert_true(strip.controls.visible)
	assert_true(strip._paper.draw_center)
	assert_string_contains(strip.controls.text, "F — поворот телом")
	request_help(false)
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
	request_help(true)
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
	# Без Alt — только знаки: нож › раны цели.
	await wait_process_frames(4)
	assert_false(combat._hover.visible)
	assert_true(combat._tip.visible)
	assert_has((combat as Variant)._row.names(), "life")
	request_help(true)
	await wait_process_frames(4)
	assert_true(combat._hover.is_visible_in_tree())
	var size_with_preview: Vector2 = combat._tip.size
	combat.view.sector_uid = "missing"
	combat.view.cells.hovering_move = true
	await wait_process_frames(4)
	assert_false(combat._hover.visible)
	assert_false(combat._bar.visible)
	assert_lt(combat._tip.size.x, size_with_preview.x)
	combat.view.cells.hovering_move = false
	await wait_process_frames(2)
	assert_false(combat._tip.visible)
	WorldState.combat["acted"] = true
	WorldState.combat["moves"] = 0
	WorldState.combat["noah_force"] = 0
	hud._refresh_combat()
	assert_string_contains(strip.status.text, "Ход потрачен")


func test_action_and_log_remain_readable() -> void:
	combat.push("Длинное сообщение о том, что только что произошло на поле боя.")
	combat.push("Ещё одно сообщение")
	WorldState.combat["acted"] = true
	strip.refresh(false)
	# Один и тот же пиксель при разных масштабах попадает на разные клетки.
	# На Ное показывается статус хода, на доступной клетке — прогноз шага.
	var view: WorldView = combat.view
	view.set_process(false)
	view.hover_cell = CombatGrid.noah()
	view._input(InputEventMouseMotion.new())
	view._process(0.03)
	await wait_process_frames(4)
	assert_true(view.cells.forecast.is_empty())
	assert_false(combat._cursor.is_visible_in_tree(), "шаги и действие — точками внизу")
	request_help(true)
	await wait_process_frames(2)
	assert_string_contains(combat._cursor.text, "действие потрачено")
	view.hover_cell = Vector2i(8, 51)
	view._input(InputEventMouseMotion.new())
	view._process(0.03)
	await wait_process_frames(4)
	assert_true(view.cells.hovering_move)
	assert_true(combat._tip.visible)
	assert_string_contains(combat._cursor.text, "без действия")
	assert_string_contains(hud.inventory.body.text, " из ")
	assert_string_contains(hud.inventory.items.text, "Ножи")
	request_help(false)
	assert_false(strip.status.visible)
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

## Видит Ноя и стоит к нему лицом.
func _ready_for_noah(uid: String) -> void:
	var u: Dictionary = WorldState.combat["units"][uid]
	var at: Vector2i = CombatGrid.noah()
	u["dir"] = Rules.dir_towards(Combat.pos(WorldState.combat, uid), at)
	u["seen"][Combat.NOAH] = [at.x, at.y]


func test_action_plan_matches_target_and_distance() -> void:
	var uid: String = "g_archer"
	var c: Dictionary = WorldState.combat
	assert_eq(Hud.attack_plan(uid, "body", "knife", true)["part"], "body", "уже открыт: точный ни к чему")
	_ready_for_noah(uid)
	var plan: Dictionary = Hud.attack_plan(uid, "body", "knife", true)
	assert_eq(plan["action"], "throw")
	assert_eq(plan["part"], "precise")
	assert_gt(float(plan["zone"]), 0.0)
	assert_string_contains(plan["text"], "Точный бросок")
	var unit: Dictionary = c["units"][uid]
	unit["x"] = CombatGrid.noah().x - 1
	unit["y"] = CombatGrid.noah().y
	WorldState.items["pockets"] = ["smoke_pot"]
	assert_eq(Hud.attack_plan(uid, "body", "smoke_pot", false)["action"], "throw")
	assert_ne(Hud.attack_plan(uid, "body", "knife", true)["action"], "stab")
	plan = Hud.attack_plan(uid, "body", "knife", false)
	assert_eq(plan["action"], "stab")
	assert_string_contains(plan["text"], "Удар")
	c["acted"] = true
	assert_eq(Hud.attack_plan(uid, "body", "knife", false)["action"], "", "второе действие — только по открытому")
	unit["open"] = "pushed"
	assert_eq(Hud.attack_plan(uid, "body", "knife", false)["action"], "stab", "и за силы")
	c["noah_force"] = 0
	plan = Hud.attack_plan(uid, "body", "knife", false)
	assert_eq(plan["action"], "")
	assert_string_contains(plan["text"], "потрачено")


func test_hover_link_by_id_and_windup() -> void:
	strip.refresh(false)
	strip.portraits.focus_unit("g_archer")
	var count: int = 0
	for i: int in strip.portraits.shown():
		var fighter: CombatHud.TurnStrip.TurnPortraits.Fighter = strip.portraits.slot(i)
		if fighter.linked:
			count += 1
			assert_eq(fighter.fighter_id, "g_archer")
	assert_eq(count, 1)
	_ready_for_noah("g_archer")
	hud.throw_at("g_archer", "precise")
	assert_true(hud.minigame.visible)
	assert_false(hud.minigame.label.visible, "без слов: клавиша под полосой")
	assert_lt(hud.minigame.press.modulate.a, 0.5, "в замахе клавиша бледная")
	hud.stop_minigame()
	assert_true(hud.minigame.visible)
	hud.minigame.tick(MinigameBand.WINDUP_THROW + 0.01)
	assert_gt(hud.minigame.press.modulate.a, 0.45, "пора — клавиша горит")
	hud.stop_minigame()
	assert_false(hud.minigame.visible)


func test_move_shows_facing_then_walks_without_advancing_world_again() -> void:
	var view: WorldView = combat.view
	view._update_noah()
	view.figure.settle()
	var start: Vector3 = view.noah.position
	view.hover_cell = Vector2i(8, 51)
	view._input(InputEventMouseMotion.new())
	view._process(0.03)
	assert_not_null(view._ghost)
	if view._ghost == null:
		return
	assert_true(view._ghost.visible)
	assert_eq(view._ghost.position, CombatGrid.center(view.hover_cell))
	var d: Vector2i = WorldState.DIRS[view.cells.forecast.heading]
	assert_true(view._ghost.basis.z.is_equal_approx(Vector3(d.x, 0, d.y).normalized()))
	camp._submit("cmove:8,51")
	var fp: String = WorldState.fingerprint()
	assert_true(view.walking_in_combat())
	assert_eq(CombatGrid.noah(), Vector2i(8, 51))
	view._process(0.1)
	assert_false(view._ghost.visible)
	assert_gt(view.noah.position.z, start.z)
	assert_lt(view.noah.position.z, start.z + 1.0)
	for i: int in range(30):
		view._process(0.05)
	assert_false(view.walking_in_combat())
	assert_eq(view.noah.position, CombatGrid.center(CombatGrid.noah()))
	assert_eq(WorldState.fingerprint(), fp)


func test_brief_messages_and_tab_history() -> void:
	var preview: Variant = combat
	preview.report("Промах", "g_archer", "мимо")
	assert_false(combat._label.text.contains("Промах"))
	preview.report("Ной ранен", Combat.NOAH, "ранен")
	assert_eq(combat._label.text, "", "рана видна на Ное и в каплях (#548)")
	preview.report("Ной убегает — за ним гонятся", "", "")
	assert_eq(combat._label.text, "Ной убегает — за ним гонятся")
	var tab: InputEventKey = InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	screen.push_input(tab, true)
	await wait_process_frames(3)
	assert_true(preview._history.visible)
	assert_string_contains(preview._entries.text, "Промах")
	assert_false(preview._history.get_global_rect().intersects(strip.get_global_rect()))
	tab.pressed = false
	screen.push_input(tab, true)
	await wait_process_frames(2)
	assert_false(preview._history.visible)
	preview._update_log(3.0)
	assert_eq(combat._label.text, "")
