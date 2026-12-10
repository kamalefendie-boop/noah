extends GutTest
## Портреты с Диска («Портреты для игры (480×600)»): у каждого названного человека есть лицо,
## близняшки — одно лицо, пьяные выражения откатываются к ближайшим.


func before_each() -> void:
	TestKit.reset()


func test_every_named_person_has_a_calm_face_in_4_to_5() -> void:
	for code: String in ArcData.npc_codes():
		if code.begins_with("patrol"):
			continue  # безымянные дозорные — буква-заглушка
		var tex: Texture2D = Hud.portrait_texture(code, "calm")
		assert_not_null(tex, "лицо: %s" % code)
		if tex != null:
			assert_eq(Vector2i(tex.get_width(), tex.get_height()), Vector2i(480, 600), code)


func test_noah_has_a_face_for_every_stress_stage() -> void:
	for st: Variant in ArcData.stress_data()["stages"]:
		var id: String = str((st as Dictionary)["id"])
		assert_true(ResourceLoader.exists("res://art/portraits/noah/%s.png" % id), "стадия %s" % id)


func test_twins_share_one_face() -> void:
	assert_eq(Hud.portrait_texture("lia", "calm"), Hud.portrait_texture("pia", "calm"))


func test_drunk_faces_fall_back() -> void:
	assert_eq(Hud.portrait_texture("sivy", "drunk_angry").resource_path, "res://art/portraits/sivy/drunk_angry.png")
	assert_eq(Hud.portrait_texture("yon", "drunk_angry").resource_path, "res://art/portraits/yon/angry.png", "нет пьяной злости — злость")
	assert_eq(Hud.portrait_texture("matilda", "drunk2").resource_path, "res://art/portraits/matilda/drunk2.png")
	assert_eq(Hud.portrait_texture("sivy", "drunk2").resource_path, "res://art/portraits/sivy/drunk.png", "в стельку — просто пьяный")
