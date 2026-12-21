extends GutTest
const Print = preload("res://scenes/engraving.gd")


func before_each() -> void:
	TestKit.reset()


func test_impressions_share_textures_but_not_widget_padding() -> void:
	for stamp: Texture2D in [Print.eye(), Print.sprig(), Print.feather()]:
		assert_true(stamp.get_image().has_mipmaps())
		assert_gt(stamp.get_width(), 100)
	var a: StyleBoxTexture = Print.plate()
	var b: StyleBoxTexture = Print.plate()
	a.content_margin_left = 38
	assert_eq(a.texture,b.texture)
	assert_eq(b.content_margin_left,5.0)
	assert_ne(a.texture, Print.plate("wax").texture)
	assert_eq(a.texture.get_size(),Vector2(96,48))


func test_focus_hover_and_press_keep_the_same_text_area() -> void:
	var button: Button = Button.new()
	add_child_autofree(button)
	Print.button(button)
	var normal: StyleBox = button.get_theme_stylebox("normal")
	for state: String in ["hover","pressed","hover_pressed","disabled"]:
		var skin: StyleBox = button.get_theme_stylebox(state)
		assert_eq(normal.get_minimum_size(),skin.get_minimum_size())
		assert_true(skin is StyleBoxTexture)
	assert_true(button.has_theme_stylebox_override("focus"))


func test_cards_fit_the_page_without_changing_the_world() -> void:
	var page: NoahPage = NoahPage.new(Print.FONT)
	add_child_autofree(page)
	page.show()
	var before: String = WorldState.fingerprint()
	page.refresh()
	for w: float in [1300,660,840,1300]:
		page.size = Vector2(w,500)
		await get_tree().process_frame
		var cards: GridContainer = page._skills
		assert_lte(cards.get_combined_minimum_size().x, w - 48)
		assert_eq(cards.columns,6 if w >= 840 else 4)
		var card: CardArt = cards.get_child(0).get_child(0)
		assert_almost_eq(card.custom_minimum_size.aspect(),400.0/610.0,0.001)
	assert_eq(WorldState.fingerprint(),before)
