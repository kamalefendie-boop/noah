extends GutTest
const Pointer := preload("res://scenes/exploration/quill_cursor.gd")


func before_each() -> void:
	TestKit.reset()


func test_book_overrides_battle_then_restores_previous_tip() -> void:
	var parent := Control.new()
	add_child_autofree(parent)
	var book := Control.new()
	parent.add_child(book)
	book.hide()
	var pointer := Pointer.new()
	pointer.journal = book
	parent.add_child(pointer)
	assert_eq(pointer.active, int(Pointer.Tip.ARROW))
	book.show()
	assert_eq(pointer.active, int(Pointer.Tip.QUILL))
	WorldState.combat["turn"] = 1
	pointer.refresh()
	assert_eq(pointer.active, int(Pointer.Tip.QUILL))
	book.hide()
	assert_eq(pointer.active, int(Pointer.Tip.SPEAR))
	WorldState.combat.clear()
	pointer.refresh()
	assert_eq(pointer.active, int(Pointer.Tip.ARROW))
	parent.remove_child(pointer)
	assert_eq(pointer.active, -1)
	pointer.free()


func test_three_tips_keep_the_same_click_point() -> void:
	assert_eq(Pointer.TIPS.size(), 3)
	for texture: Texture2D in Pointer.TIPS:
		assert_eq(texture.get_size(), Vector2(36, 36))
		assert_gt(texture.get_image().get_pixelv(Vector2i(Pointer.HOTSPOT)).a, .1)
