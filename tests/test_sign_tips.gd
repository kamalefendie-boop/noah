extends GutTest
## Подсказка при первом появлении знака (#599): одна за раз, один раз навсегда, мир не трогает.
const Camp = preload("res://scenes/exploration/exploration.gd")

var _camp: Camp
var _screen: SubViewport
var _tips: SignTips


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	Settings.load_from("user://sign_tips_settings.json")
	Settings._uses = {}
	assert_true(LoopManager.save())
	_screen = SubViewport.new()
	_screen.size = Vector2i(1152, 648)
	_screen.own_world_3d = true
	add_child_autofree(_screen)
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	_screen.add_child(_camp)
	Clock.running = false
	World.step()
	_camp.set_process(false)
	_camp._update_player_view()
	_tips = _camp.sign_tips
	_tips.set_process(false)


func after_each() -> void:
	await wait_process_frames(2)
	Clock.running = false
	LoopManager.booted = false
	Settings.load_from(TestKit.SETTINGS)
	Thoughts.clear()


func _wait_tips(seconds: float) -> void:
	for i: int in ceili(seconds / 0.25):
		_tips.tick(0.25)


func test_feather_is_told_once_and_forever() -> void:
	var before: String = WorldState.fingerprint()
	_camp.feather.add("запись")
	_wait_tips(SignTips.GAP + 0.5)
	assert_eq(_tips.key, "feather")
	assert_true(_tips._plate.visible)
	assert_true(_screen.get_visible_rect().encloses(_tips._plate.get_rect()))
	assert_false(_tips._plate.get_rect().intersects(_camp.feather.get_global_rect()), "строка не закрывает знак")
	_wait_tips(SignTips.SECONDS)
	assert_eq(_tips.key, "")
	assert_false(Settings.needs_hint(SignTips.PREFIX + "feather"))
	_wait_tips(SignTips.GAP * 3)
	assert_ne(_tips.key, "feather", "второй раз не говорит")
	Settings.load_from("user://sign_tips_settings.json")
	assert_false(Settings.needs_hint(SignTips.PREFIX + "feather"), "и после перезапуска")
	assert_eq(WorldState.fingerprint(), before)


func test_short_glimpse_is_not_learned() -> void:
	_camp.feather.add("запись")
	_wait_tips(SignTips.GAP + 0.5)
	assert_eq(_tips.key, "feather")
	_camp.feather.drop()
	_wait_tips(0.25)
	assert_ne(_tips.key, "feather")
	assert_true(Settings.needs_hint(SignTips.PREFIX + "feather"), "не успел прочесть — скажет ещё раз")


func test_one_at_a_time_and_silent_over_the_journal() -> void:
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	_camp._update_player_view()
	_camp.feather.add("запись")
	assert_gt(_tips.signs().size(), 1)
	_wait_tips(SignTips.GAP + 0.5)
	var first: String = _tips.key
	assert_ne(first, "")
	_wait_tips(1.0)
	assert_eq(_tips.key, first)
	_camp._hud.show_journal_page("Память")
	_wait_tips(0.25)
	assert_eq(_tips.key, "", "поверх журнала молчит")
	assert_false(_tips._plate.visible)


func test_every_sign_has_words_and_every_word_a_sign() -> void:
	var source: String = FileAccess.get_file_as_string("res://scenes/sign_tips.gd").get_slice("func _fight_signs", 1)
	for id: String in SignTips.WORDS:
		if not id in ["forbidden", "suspicious"]:  # приходят из Wayfinding._place_sign
			assert_string_contains(source, "\"%s\"" % id)
		assert_lt(SignTips.WORDS[id].length(), 80, "коротко: " + id)


## За Ноем послали (#620): знак над посланным, и о нём одна строка.
func test_the_hunter_has_a_sign_and_words() -> void:
	WorldState.path.clear()
	var here: Vector2i = WorldState.noah_cell()
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	var n: Dictionary = WorldState.npcs["patrol_1"]
	n["out"] = ""
	n["x"] = here.x + 1
	n["y"] = here.y
	n["path"] = []
	WorldState.noah_dir = Rules.dir_towards(here, here + Vector2i(1, 0))
	var st: HuntsState = HuntsState.of()
	_camp._view._update_people()
	_camp._update_edge_people()
	assert_false(HuntMark.rect(_camp._edge_people.marks).has_area())
	st.boss = "horst"
	st.by = "patrol_1"
	_camp._update_edge_people()
	assert_true(HuntMark.rect(_camp._edge_people.marks).has_area(), "знак над посланным")
	assert_true(_screen.get_visible_rect().encloses(HuntMark.rect(_camp._edge_people.marks)))
	_wait_tips(SignTips.GAP + 0.5)
	assert_eq(_tips.key, "hunt")
