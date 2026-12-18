extends GutTest
## Значки и иконки интерфейса (#109): картинки на месте, данные ui_icons.json ссылаются на них,
## нет картинки — остаётся слово. Только показ: мир не меняется.

const GLYPHS: Array[String] = ["angry", "asleep", "drunk", "alert", "danger", "lie", "favor", "weakness", "stash",
		"new_knowledge", "fact", "intent_strike", "intent_shoot", "intent_grab", "intent_move", "intent_net",
		"tab_noah", "tab_words", "tab_routines", "tab_guesses"]
const ITEMS: Array[String] = ["bucket", "tray", "lantern", "lamp_oil", "captain_letter", "note", "file", "coins",
		"pouch", "stones", "throwing_knife", "purge_herbs", "sleep_herbs", "smoke_pot", "cooking_pot", "wine_jug"]


func before_each() -> void:
	TestKit.reset()


func test_every_picture_is_in_place() -> void:
	for g: String in GLYPHS:
		assert_not_null(UiArt.glyph_texture(g), "значок %s" % g)
	for it: String in ITEMS:
		assert_true(ResourceLoader.exists(UiArt.ITEM_PATH % it), "вещь %s" % it)
	assert_not_null(UiArt.page_texture(), "лист журнала")


func test_data_points_at_pictures() -> void:
	var errors: Array[String] = []
	UiArt.check(errors)
	assert_eq(errors, [] as Array[String])


func test_item_codes_map_to_pictures_and_unknown_keeps_the_word() -> void:
	assert_eq(UiArt.item_texture("knife").resource_path, UiArt.ITEM_PATH % "throwing_knife")
	assert_eq(UiArt.item_texture("bucket").resource_path, UiArt.ITEM_PATH % "bucket")
	assert_null(UiArt.item_texture("bread"), "нет картинки — нет иконки")
	assert_eq(UiArt.item_bbcode("bread"), ArcData.item_name("bread"), "нет картинки — слово")
	assert_string_contains(UiArt.item_bbcode("bucket"), "[img=")


func test_icons_stand_next_to_the_word() -> void:
	var label: Label = Label.new()
	label.text = ArcData.item_name("bucket")
	add_child_autofree(label)
	UiArt.set_label_icons(label, ["bucket", "bread"] as Array[String])
	assert_eq(label.get_child_count(), 1, "иконка только у вещи с картинкой")
	assert_eq(label.text, ArcData.item_name("bucket"), "слово остаётся")
	UiArt.set_label_icons(label, ["bucket", "bread"] as Array[String])
	assert_eq(label.get_child_count(), 1, "повтор не плодит картинки")
	UiArt.set_label_icons(label, [] as Array[String])
	await wait_process_frames(1)
	assert_eq(label.get_child_count(), 0)


func test_fresh_record_is_a_feather_with_a_word_hint() -> void:
	var mark: String = MemoryPage.fresh_mark()
	assert_string_contains(mark, "glyph_new_knowledge")
	assert_string_contains(mark, "[hint=Новое]")


func test_light_glyph_exists() -> void:
	assert_not_null(UiArt.light_glyph("tab_noah"))
