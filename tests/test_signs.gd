extends GutTest
## Знаки вместо слов в бою (#548): у каждого имени есть рисунок, у каждого отказа — знак.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func test_every_sign_has_a_drawing() -> void:
	for sign_name: String in UiSigns.SHAPES.keys() + UiSigns.GLYPHS.keys():
		assert_not_null(UiSigns.tex(sign_name), sign_name)
	var known: Array = UiSigns.SHAPES.keys() + UiSigns.GLYPHS.keys()
	for word: String in UiSigns.WHY:
		assert_has(known, UiSigns.WHY[word], word)
	for word: String in UiSigns.EVENTS:
		assert_has(known, UiSigns.EVENTS[word][0], word)
	assert_null(UiSigns.tex("нет такого"))


func test_hit_effects_replace_only_the_drop_and_armor_feedback() -> void:
	for word: String in ["ранен", "броня", "отскочил", "не берёт"]:
		assert_true(UiSigns.EVENTS.has(word), word)
		assert_eq((UiSigns.EVENTS[word][1] as Color).a, 0.0, word)
	for word: String in ["прикрыл", "мимо", "увернулся", "открыт", "убит"]:
		assert_gt((UiSigns.EVENTS[word][1] as Color).a, 0.0, word)


func test_recovery_and_retreat_float_as_visible_signs_instead_of_words() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	var enemy := Node3D.new()
	view.add_child(enemy)
	view._units["foe"] = {"node": enemy}
	for word: String in ["отдышался", "отступил"]:
		var recovery := word == "отдышался"
		var count := view.get_child_count()
		view.float_word(Combat.NOAH if recovery else "foe", word)
		assert_eq(view.get_child_count(), count + 1, word)
		var icon := view.get_child(-1) as Sprite3D
		assert_not_null(icon, word)
		if icon != null:
			assert_same(icon.texture, UiSigns.tex("breath" if recovery else "retreat"), word)
			assert_eq(icon.modulate, UiSigns.JADE if recovery else UiSigns.PALE, word)
			assert_true(icon.texture.get_image().get_used_rect().has_area(), word)
	view._units.erase("foe")


func test_refusals_speak_in_signs() -> void:
	assert_eq(UiSigns.why("Далеко: 7, а шагов 4"), "walk")
	assert_eq(UiSigns.why("Путь перекрыт"), "wall")
	assert_eq(UiSigns.why("Ноя задели — решай заново"), "", "для этого знака нет — останется словами")


func test_target_row_shows_weapon_and_result() -> void:
	assert_eq(ArenaSession.set_up("duel"), [] as Array[String])
	ArenaSession.begin("duel")
	var c: Dictionary = WorldState.combat
	var me: Vector2i = CombatGrid.noah(c)
	c["units"]["a_duel"]["x"] = me.x + 3
	c["units"]["a_duel"]["y"] = me.y
	c["units"]["a_duel"]["wounds"] = 1
	c["units"]["a_duel"]["open"] = "pushed"
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var preview: Node = (load("res://scenes/action_preview.gd") as GDScript).new()
	preview.set("hud", hud)
	hud.throw_item = Combat.KNIFE_ITEM
	var row: Array = preview.call("signs_of", "a_duel", {"action": "throw", "part": "body", "zone": -1.0}, {})
	assert_eq(row.map(func(it: Dictionary) -> String: return str(it.get("sign", "life"))),
			["item:knife", "then", "life", "death"], "последняя рана — череп")
	c["units"]["a_duel"]["wounds"] = 0
	row = preview.call("signs_of", "a_duel", {"action": "throw", "part": "body", "zone": -1.0}, {})
	assert_has(row.map(func(it: Dictionary) -> String: return str(it.get("sign", "life"))), "action_spent", "раненый не ударит")
	row = preview.call("signs_of", "a_duel", {"action": "", "text": "Слишком далеко"}, {})
	assert_eq(str(row[0]["sign"]), "far")
	preview.free()
