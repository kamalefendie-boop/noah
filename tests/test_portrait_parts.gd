extends GutTest


func before_each() -> void:
	TestKit.reset()


func test_table_and_every_option_appear() -> void:
	var counts: Dictionary = {"face":8, "hair":12, "color":7, "beard":15, "nose":5,
			"brow":6, "age":4, "scar":10, "mark":8}
	var seen: Dictionary = {}
	for part: String in counts:
		seen[part] = {}
		assert_eq(PortraitIdentity.catalog().parts[part].size(), counts[part], part)
	for i: int in range(600):
		var pick: Dictionary = PortraitIdentity.recipe("test", i)
		for part: String in counts:
			if pick[part] >= 0:
				seen[part][pick[part]] = true
	for part: String in counts:
		assert_eq(seen[part].size(), counts[part], part)


func test_different_faces_survive_death_and_loading() -> void:
	Head.playthrough_seed = 811
	var code: String = "patrol_2"
	var first: Texture2D = Portraits.texture(code, "calm")
	var first_name: String = ArcData.npc_name(code)
	assert_ne(first, Portraits.texture("knight", "calm"))
	assert_ne(first_name, ArcData.npc_name("patrol_1"))
	assert_ne(first_name, str(ArcData.npcs()[code].name))
	TestKit.die()
	assert_eq(Portraits.texture(code, "angry"), first)
	assert_eq(ArcData.npc_name(code), first_name)
	var saved: Dictionary = Head.to_dict()
	Head.playthrough_seed = 812
	assert_true(Portraits.texture(code, "calm").get_image().get_data() != first.get_image().get_data())
	assert_ne(ArcData.npc_name(code), first_name)
	Head.from_dict(saved)
	var rebuilt: Texture2D = Portraits.texture(code, "calm")
	assert_eq(ArcData.npc_name(code), first_name)
	assert_true(rebuilt.get_image().get_data() == first.get_image().get_data())


func test_each_layer_changes_pixels_and_keeps_frame() -> void:
	var pick: Dictionary = PortraitIdentity.recipe("example", 203)
	for part: String in pick:
		pick[part] = 0
	var first: Image = PortraitParts.compose("knight", pick)
	assert_not_null(first)
	if first == null:
		return
	var original: Image = Portraits.texture("knight", "calm").get_image()
	var bottom: Rect2i = Rect2i(0, 400, 480, 200)
	original.clear_mipmaps()
	original.convert(Image.FORMAT_RGBA8)
	assert_true(first.get_region(bottom).get_data() == original.get_region(bottom).get_data())
	for part: String in pick:
		var other: Dictionary = pick.duplicate()
		other[part] = 1
		var changed: Image = PortraitParts.compose("knight", other)
		assert_true(changed.get_data() != first.get_data(), part)


func test_rigs_and_fallback() -> void:
	for model: String in PortraitIdentity.catalog().rigs:
		var image: Image = PortraitParts.compose(model, PortraitIdentity.recipe("one", 7))
		assert_not_null(image)
		if image != null:
			assert_eq(image.get_size(), Vector2i(480, 600))
			assert_eq(image.detect_alpha(), Image.ALPHA_NONE, model)
	assert_null(PortraitParts.texture("unknown", "unit"))
	assert_eq(Portraits.texture("patrol_2", "calm"), Portraits.texture("knight", "calm"))


func test_named_people_and_specific_portraits_are_protected() -> void:
	Head.playthrough_seed = 63
	assert_eq(ArcData.npc_name("yon"), str(ArcData.npcs().yon.name))
	assert_eq(Portraits.texture("yon", "angry").resource_path, "res://art/portraits/yon/angry.png")
	assert_eq(Portraits.texture("lia", "calm"), Portraits.texture("pia", "calm"))
	assert_false(PortraitIdentity.eligible({"nameless":"guard", "portrait":"custom"}))
	assert_false(PortraitIdentity.numbered({"kind":"human", "name":"Йон"}))
	assert_false(PortraitIdentity.numbered({"kind":"human", "name":"Латник 1", "npc":"yon"}))
	assert_false(PortraitIdentity.numbered({"kind":"goblin", "name":"Латник 1"}))
	assert_true(PortraitIdentity.numbered({"kind":"human", "name":"Латник 2"}))
	var ids: Array[String] = ["a", "b", "c"]
	var one: String = PortraitIdentity.given_name("a", "g", ids)
	ids.reverse()
	assert_ne(one, PortraitIdentity.given_name("b", "g", ids))
	assert_eq(one, PortraitIdentity.given_name("a", "g", ids))


func test_turn_slot_reused_for_two_identical_models() -> void:
	Head.playthrough_seed = 712
	const Turns = preload("res://scenes/turn_portraits.gd")
	var slot: Turns.Fighter = Turns.Fighter.new()
	add_child_autofree(slot)
	var unit: Dictionary = {"kind":"human", "name":"Латник 1", "armor":"plate", "wounds":0, "wounds_max":2}
	WorldState.combat = {"id":"example", "units":{"a":unit, "b":unit.duplicate()}}
	WorldState.combat.units.b.name = "Латник 2"
	var entry: Dictionary = {"uid":"a", "name":"Латник 1", "side":"ours", "state":"next"}
	slot.refresh(entry)
	var first: Texture2D = slot.face.texture
	var first_name: String = slot.tooltip_text
	assert_not_null(first)
	assert_false(first_name.begins_with("Латник"))
	entry.uid = "b"
	entry.name = "Латник 2"
	slot.refresh(entry)
	assert_ne(slot.face.texture, first)
	assert_ne(slot.tooltip_text, first_name)
	assert_eq(WorldState.combat.units.b.name, "Латник 2")
	WorldState.combat = {}


func test_eyes_lips_and_neck_on_spearmen() -> void:
	var original: Image = Portraits.texture("spearman", "calm").get_image()
	original.clear_mipmaps()
	original.convert(Image.FORMAT_RGBA8)
	var eyes: Array[Rect2i] = [Rect2i(232, 157, 20, 8), Rect2i(308, 165, 12, 6)]
	for number: int in range(4, 8):
		var choice: Dictionary = PortraitIdentity.recipe("review/" + str(number), 712)
		var img: Image = PortraitParts.compose("spearman", choice)
		for rect: Rect2i in eyes:
			assert_true(img.get_region(rect).get_data() == original.get_region(rect).get_data(), str(number))
		var collar: Rect2i = Rect2i(136, 348, 168, 50)
		assert_true(img.get_region(collar).get_data() == original.get_region(collar).get_data())
	# Та же борода с поседением. Вырез рта не должен краситься вместе с волосами.
	var tone: Image = PortraitParts._sheet("beard_tone")
	var side: int = int(PortraitIdentity.catalog()["size"])
	for i: int in range(15):
		var origin: Vector2i = Vector2i(i % 5, floori(float(i) / 5)) * side
		assert_eq(tone.get_pixelv(origin + Vector2i(264, 225)).r, 0.0, "губы %d" % i)


func test_temple_keeps_the_original_strand_for_every_hairstyle() -> void:
	var data: Dictionary = PortraitIdentity.catalog()
	for model: String in data.rigs:
		var original: Image = PortraitParts._sheet("original/" + model)
		var eyes: Array = data.sculpt[model].eyes
		var temple: Rect2i = Rect2i(int(eyes[0]) - 74, int(eyes[1]) - 8, 32, 25)
		var expected: PackedByteArray = original.get_region(temple).get_data()
		for hair: int in data.parts.hair.size():
			var choice: Dictionary = PortraitIdentity.recipe("review/" + str(hair), 712)
			choice.hair = hair
			var face: Image = PortraitParts.compose(model, choice)
			assert_true(face.get_region(temple).get_data() == expected, "%s / %d" % [model, hair])


func test_neck_has_limits_for_every_jaw() -> void:
	var data: Dictionary = PortraitIdentity.catalog()
	for model: String in data.sculpt:
		var sections: Array = data.sculpt[model].axes
		var end: Array = sections.back()
		assert_eq(float(end[6]), 0.0)
		assert_eq(float(end[7]), 0.0)
		for shape: Array in data.parts.face:
			for row: Array in sections:
				if row[0] >= 315:
					assert_lte(absf(float(row[6]) * float(shape[1])), 5.0, model)
					assert_lte(absf(float(row[7]) * float(shape[1])), 5.0, model)


func test_no_cut_off_whiskers() -> void:
	var i: int = PortraitIdentity.catalog().parts.beard.find(-1.0)
	assert_gte(i, 0)
	if i >= 0:
		var side: int = int(PortraitIdentity.catalog()["size"])
		var pos: Vector2i = Vector2i(i % 5, floori(float(i) / 5)) * side
		var natural: Image = PortraitParts._sheet("beard").get_region(Rect2i(pos, Vector2i(side, side)))
		assert_eq(natural.get_used_rect().size, Vector2i.ZERO)


const PreparedTurns = preload("res://scenes/turn_portraits.gd")


func _wait_portraits(strip: PreparedTurns) -> void:
	var until := Time.get_ticks_msec() + 10000
	while strip._preparation.is_processing() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_false(strip._preparation.is_processing(), "Фоновая сборка должна завершиться")


func test_cold_start_can_close_while_sheets_are_being_loaded() -> void:
	Head.playthrough_seed = 17919
	var previous := PortraitParts._sheets
	PortraitParts._sheets = {}
	var strip := PreparedTurns.new()
	add_child(strip)
	var loader := strip._preparation
	loader.request("knight", "first_frame", true)
	loader._process(0.016)
	if DisplayServer.get_name() == "headless":
		assert_eq(PortraitParts._sheets.size(), 1)
		assert_true(loader._loading.is_empty())
	else:
		assert_false(loader._loading.is_empty())
	strip.free()
	PortraitParts._sheets = previous
	assert_null(PortraitParts.cached("knight/first_frame"))


func test_prepared_roster_reuses_original_pixels_and_active_seed() -> void:
	Head.playthrough_seed = 17913
	var unit := {"id":"a","kind":"human","name":"Латник 1","armor":"plate","wounds":0,"wounds_max":2}
	Combat.combats["prepared"] = {"units":[unit]}
	var before := WorldState.fingerprint()
	var strip := PreparedTurns.new()
	add_child_autofree(strip)
	await _wait_portraits(strip)
	Combat.combats.erase("prepared")
	assert_eq(WorldState.fingerprint(), before)
	var key := ArcData.arc_id() + "/combat/prepared/a"
	var cached := PortraitParts.cached("knight/" + key)
	assert_not_null(cached, "Портрет нужен ещё до открытия полосы")
	if cached != null:
		var expected := PortraitParts.compose("knight", PortraitIdentity.recipe(key, 17913))
		expected.generate_mipmaps()
		assert_true(cached.get_image().get_data() == expected.get_data())
	var patrol := PortraitParts.cached("knight/" + PortraitIdentity.key_for("patrol_2"))
	assert_not_null(patrol)
	assert_eq(patrol, Portraits.texture("patrol_2", "calm"))
	assert_eq(Portraits.texture("yon", "angry").resource_path, "res://art/portraits/yon/angry.png")


func test_cold_turn_slot_never_receives_another_fighters_texture() -> void:
	Head.playthrough_seed = 17914
	var unit := {"kind":"human","name":"Латник 1","armor":"plate","wounds":0,"wounds_max":2}
	WorldState.combat = {"id":"late","units":{"a":unit,"b":unit.duplicate()}}
	WorldState.combat.units.b.name = "Латник 2"
	var strip := PreparedTurns.new()
	add_child_autofree(strip)
	var entry := {"uid":"a","name":"Латник 1","side":"ours","state":"next"}
	strip.refresh([entry])
	var slot := strip.slot(0)
	assert_null(slot.face.texture)
	assert_true(slot.title.visible)
	var first := slot.title.text
	entry.uid = "b"
	entry.name = "Латник 2"
	strip.refresh([entry])
	assert_ne(slot.title.text, first)
	var second := slot.title.text
	await _wait_portraits(strip)
	var key := ArcData.arc_id() + "/combat/late/"
	assert_true(slot.face.visible)
	assert_false(slot.title.visible)
	assert_eq(slot.title.text, second)
	assert_eq(slot.face.texture, PortraitParts.cached("knight/" + key + "b"))
	assert_ne(slot.face.texture, PortraitParts.cached("knight/" + key + "a"))
	WorldState.combat = {}


func test_new_game_during_preparation_discards_old_worker_result() -> void:
	Head.playthrough_seed = 17915
	var strip := PreparedTurns.new()
	add_child_autofree(strip)
	var loader := strip._preparation
	loader.request("knight", "old_only", true)
	var until := Time.get_ticks_msec() + 10000
	while loader._active.is_empty() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_eq(loader._active, "knight/old_only")
	Head.playthrough_seed = 17916
	loader._prepare()
	loader.request("knight", "new_only", true)
	await _wait_portraits(strip)
	assert_null(PortraitParts.cached("knight/old_only"))
	assert_not_null(PortraitParts.cached("knight/new_only"))
