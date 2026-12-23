extends GutTest
## Портреты с Диска («Портреты для игры (480×600)»): у каждого названного человека есть лицо,
## близняшки — одно лицо, пьяные выражения откатываются к ближайшим.


func before_each() -> void:
	TestKit.reset()


func test_every_named_person_has_a_calm_face_in_4_to_5() -> void:
	for code: String in ArcData.npc_codes():
		var tex: Texture2D = Portraits.texture(code, "calm")
		assert_not_null(tex, "лицо: %s" % code)
		if tex != null:
			assert_eq(Vector2i(tex.get_width(), tex.get_height()), Vector2i(480, 600), code)


## Боец без имени берёт лицо по модели тела — в очереди хода не остаётся подписи вместо портрета (#518).
func test_every_nameless_fighter_has_a_face() -> void:
	for rule: Dictionary in PersonFigure.unit_rules():
		assert_not_null(Portraits.texture(str(rule["model"]), "calm"), str(rule["model"]))
	assert_not_null(Portraits.texture("goblin_chief", "calm"), "вожак")
	assert_eq(Portraits.texture("patrol_1", "calm"), Portraits.texture("spearman", "calm"))
	assert_eq(Portraits.texture("patrol_2", "calm"), Portraits.texture("knight", "calm"))


func test_noah_has_a_face_for_every_stress_stage() -> void:
	for st: Variant in ArcData.stress_data()["stages"]:
		var id: String = str((st as Dictionary)["id"])
		assert_true(ResourceLoader.exists("res://art/portraits/noah/%s.png" % id), "стадия %s" % id)


func test_twins_share_one_face() -> void:
	assert_eq(Portraits.texture("lia", "calm"), Portraits.texture("pia", "calm"))


func test_drunk_faces_fall_back() -> void:
	assert_eq(Portraits.texture("sivy", "drunk_angry").resource_path, "res://art/portraits/sivy/drunk_angry.png")
	assert_eq(Portraits.texture("yon", "drunk_angry").resource_path, "res://art/portraits/yon/angry.png", "нет пьяной злости — злость")
	assert_eq(Portraits.texture("matilda", "drunk2").resource_path, "res://art/portraits/matilda/drunk2.png")
	assert_eq(Portraits.texture("sivy", "drunk2").resource_path, "res://art/portraits/sivy/drunk.png", "в стельку — просто пьяный")
