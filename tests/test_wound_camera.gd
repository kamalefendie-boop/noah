extends GutTest
## #649. Кадр ранения, возврат проекции и настройки.

const PREFS: String = "user://test_wound_camera.json"
const FIGHT: String = "goblin_ravine"
const Main = preload("res://scenes/main.gd")
var camp: Main
var view: WorldView
var follow: CameraFollow
var camera: Camera3D
var previous_slow: bool


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(PREFS)
	Settings.load_from(PREFS)
	previous_slow = Combat._show_slow
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	viewport.add_child(camp)
	Clock.running = false
	view = camp.view()
	follow = camp.get_node("CameraFollow")
	camera = camp.camera()
	follow._process(1.0)


func after_each() -> void:
	Combat._show_slow = previous_slow
	Combat.showing = false
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	LoopManager.booted = false
	SaveFile.remove_all(PREFS)
	Settings.load_from(TestKit.SETTINGS)


func _offset() -> Vector2:
	return Vector2(camera.h_offset, camera.v_offset)


func _fight(distance: int = 1) -> void:
	Combat._show_slow = false
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	var original: Dictionary = Combat.combats[FIGHT]
	var fight: Dictionary = original.duplicate(true)
	fight.attacker = Combat.NOAH
	fight.units = fight.units.filter(func(unit: Dictionary) -> bool: return unit.id == "g_cutter")
	fight.units[0].cell = [5, 36]
	fight.units[0].dir = 0
	Combat.combats[FIGHT] = fight
	Combat.start(FIGHT)
	Combat.combats[FIGHT] = original
	WorldState.combat.units.g_cutter.x = CombatGrid.noah().x - distance
	camp._rebuild_view()
	view = camp.view()
	follow._process(5.0)


func test_wound_at_contact_not_at_calculation() -> void:
	_fight()
	var c: Dictionary = WorldState.combat
	Combat._show_begin(c)
	CombatStrikes.strike(c, "g_cutter", Combat.NOAH)
	Combat.showing = false
	assert_true(CombatDodge.is_asking())
	assert_eq(follow._wound_strength, 0.0)
	CombatDodge.resolve("no", WorldState.step)
	var state: String = WorldState.fingerprint()
	view.refresh()
	view._advance_play(0.01)
	assert_gt(view.motion.contact, view.motion.elapsed)
	view._advance_play(view.motion.contact - view.motion.elapsed - 0.001)
	assert_eq(follow._wound_strength, 0.0)
	var rest: Vector2 = _offset()
	view._advance_play(0.002)
	assert_gt(_offset().distance_to(rest), 0.0)
	assert_true(follow.settling())
	assert_eq(WorldState.fingerprint(), state)


func test_thrown_knife_waits_for_landing() -> void:
	_fight(3)
	# Лёгкая броня пропускает брошенный нож, только если боец открыт.
	CombatOpen.expose(WorldState.combat, "g_cutter", "pushed")
	assert_gt(CombatStrikes.throw_wounds(WorldState.combat, "g_cutter"), 0)
	camp._submit("cthrow:g_cutter,body,hit")
	var gear: NoahFigure.HandGear = view.figure._held_knife
	assert_true(view.throwing())
	gear.player.seek(gear.impact_time - 0.02, true)
	view._process(0.01)
	assert_eq(follow._wound_strength, 0.0)
	gear.player.seek(gear.impact_time + 0.01, true)
	view._process(0.01)
	assert_gt(follow._wound_strength, 0.0)


func test_noah_stronger_than_other_and_hits_do_not_stack() -> void:
	_fight()
	var rest: Vector2 = _offset()
	var pixels_per_meter: float = camera.get_viewport().get_visible_rect().size.y / camera.size
	camp._on_told("", "g_cutter", "ранен")
	var other: float = _offset().distance_to(rest)
	assert_almost_eq((_offset().y - rest.y) * pixels_per_meter, -3.0, 0.01)
	camp._on_told("", Combat.NOAH, "ранен")
	var peak: Vector2 = _offset()
	assert_almost_eq((peak.y - rest.y) * pixels_per_meter, -6.0, 0.01)
	assert_gt(peak.distance_to(rest), other)
	camp._on_told("", "g_cutter", "убит")
	assert_eq(_offset(), peak)
	follow._process(0.25)
	assert_eq(_offset(), rest)


func test_no_pulse_for_armor_miss_or_invisible_unit() -> void:
	_fight()
	var rest: Vector2 = _offset()
	for word: String in ["броня", "отскочил", "не берёт", "мимо", "пригвождён", "прикрылись", "увернулся", "открыт"]:
		camp._on_told("", "g_cutter", word)
		assert_eq(_offset(), rest, word)
	view._units.g_cutter.node.hide()
	camp._on_told("", "g_cutter", "ранен")
	assert_eq(_offset(), rest)


func test_no_drift_at_any_zoom_and_no_time_change() -> void:
	var speed: float = Engine.time_scale
	var transform: Transform3D = camera.global_transform
	camp.set_camera_panned(true)
	follow._center += Vector2(0.7, 0.3)
	for zoom: float in [7.0, 11.0, 13.0]:
		camera.size = zoom
		follow._process(0.0)
		var rest: Vector2 = _offset()
		var at: Vector2 = camera.unproject_position(view.noah.position)
		camp._on_told("", Combat.NOAH, "ранен")
		var kick: Vector2 = camera.unproject_position(view.noah.position) - at
		assert_almost_eq(kick, kick.round(), Vector2.ONE * 0.005)
		assert_gt(kick.length(), 0.0)
		follow._process(0.04)
		assert_lt((camera.unproject_position(view.noah.position) - at).dot(kick), 0.0)
		follow._process(0.16)
		assert_eq(_offset(), rest)
		assert_eq(camera.global_transform, transform)
		assert_eq(camera.size, zoom)
		assert_true(camp.camera_panned())
		assert_eq(Engine.time_scale, speed)


func test_toggle_persists_and_cancels_in_flight() -> void:
	var page := PausePage.new()
	page.menu_mode = true
	add_child_autofree(page)
	page.refresh()
	assert_true(page.wound_shake.button_pressed)
	var rest: Vector2 = _offset()
	camp._on_told("", Combat.NOAH, "ранен")
	assert_ne(_offset(), rest)
	page.wound_shake.button_pressed = false
	follow._process(0.01)
	assert_eq(_offset(), rest)
	Settings.wound_shake = true
	Settings.load_from(PREFS)
	assert_false(Settings.wound_shake)
	camp._on_told("", Combat.NOAH, "ранен")
	assert_eq(_offset(), rest)
	Settings.reset()
	assert_true(Settings.wound_shake)


func test_modal_and_view_replacement_cancel_pulse() -> void:
	var rest: Vector2 = _offset()
	camp._on_told("", Combat.NOAH, "ранен")
	camp._hud.show_journal_page("Настройки")
	follow._process(0.01)
	assert_eq(_offset(), rest)
	camp._hud.toggle_journal()
	camp._on_told("", Combat.NOAH, "ранен")
	camp._rebuild_view()
	follow._process(0.0)
	assert_eq(follow._wound_strength, 0.0)
	assert_eq(_offset(), rest)
