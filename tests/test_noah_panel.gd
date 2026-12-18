extends GutTest
## Полоса Ноя одна на лагерь и бой (#85): портрет, раны, состояния и вещи на тех же местах и в том же
## оформлении; в бою прячутся поручение, часы, свет и «Красться», у ран — предел; кнопки боя — над вещами.
const Camp = preload("res://scenes/exploration/exploration.gd")

var camp: Camp
var screen: SubViewport


func before_each() -> void:
	TestKit.reset()
	screen = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	add_child_autofree(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	screen.add_child(camp)
	Clock.running = false
	World.step()
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_wounds = 1
	WorldState.items["pockets"] = ["file"]
	WorldState.items["knives"] = 3


func after_each() -> void:
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	Clock.running = false
	LoopManager.booted = false


func _refresh() -> void:
	camp._on_ticked()
	camp._update_player_view()
	await wait_process_frames(2)


func test_panel_stays_in_place_from_camp_to_combat() -> void:
	await _refresh()
	var face: Rect2 = camp._noah_face.get_global_rect()
	var gear: Rect2 = camp.bar._gear.get_global_rect()
	assert_true(camp.bar.visible)
	assert_true(camp.bar._light.visible, "в лагере — свет")
	Combat.no_quiet = true
	Combat.start("goblin_ravine")
	await _refresh()
	assert_true(camp.bar.visible, "в бою та же полоса")
	assert_eq(camp._noah_face.get_global_rect(), face, "портрет не прыгает")
	assert_eq(camp.bar._gear.get_global_rect(), gear, "вещи на том же месте")
	assert_false(camp._hud.inventory.visible, "второй строки вещей нет")
	assert_string_contains(camp.bar._status.text, " из ", "у ран — предел")
	for c: Control in [camp.bar._light, camp.bar._mode, camp.bar._time, camp.bar._caption]:
		assert_false(c.visible, "%s — не для боя" % c.name)
	for b: Button in [camp._hud.throw_btn, camp._hud.end_turn_btn]:
		if b.visible:
			assert_false(b.get_global_rect().intersects(gear), "кнопки боя над вещами")
	WorldState.combat = {}
	await _refresh()
	assert_true(camp.bar._light.visible, "после боя — снова лагерь")
	assert_eq(camp._noah_face.get_global_rect(), face)


func test_wounds_and_urgent_states_differ() -> void:
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps() - 1
	await _refresh()
	var wounds: Label = camp.bar._status
	var urgent: Label = camp.bar._extra
	assert_ne(urgent.text, "", "срочное состояние есть")
	assert_ne(wounds.get_theme_color("font_color"), urgent.get_theme_color("font_color"), "разный цвет")
	assert_ne(wounds.get_theme_font_size("font_size"), urgent.get_theme_font_size("font_size"), "разный размер")
