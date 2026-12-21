extends GutTest
## Черты работают на пять действий (решение автора 21.12.2026, #440): узнанная черта человека говорит,
## как на него подействует одно из пяти действий, и так и действует. Драматург показывает черты.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)


func after_each() -> void:
	ArcData.overlay = {}
	ArcData.clear_cache()


## Дать человеку черты (поверх заглушек) и перечитать данные арки.
func _with_traits(who: String, traits: Array[String]) -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ArcData.dir() + "npcs.json"))
	var ch: Dictionary = (raw[who] as Dictionary).get("character", {})
	for t: String in traits:
		ch[t] = {} if Faces.SELF_SHOWING.has(t) else {"shows": ["near:%s,noah" % who]}
	raw[who]["character"] = ch
	ArcData.overlay["npcs.json"] = raw
	ArcData.clear_cache()
	World.load_arc()
	Faces._traits_cache = {}


func _only(who: String, cell: Vector2i, awake: int = 1) -> Dictionary:
	for c: String in ArcData.npc_codes():
		WorldState.npcs[c]["out"] = "gone"
	var n: Dictionary = WorldState.npcs[who]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	n["goto"] = []
	n["knocked_until"] = 0
	(n["states"] as Dictionary)["awake"] = awake
	return n


func test_every_code_trait_has_a_lever_and_words() -> void:
	var cat: Dictionary = ArcData.traits_catalog()["traits"]
	for t: String in Faces.CODE_TRAITS:
		assert_true(Actions.LEVERS.has(str(cat[t].get("lever", ""))), t)
		assert_ne(str(cat[t].get("use", "")), "", t)


func test_known_trait_tells_how_the_lever_works_on_him() -> void:
	var hint_before: String = Actions.hint("pour_wine@sivy")
	assert_false(hint_before.contains("Пьёт"), "черту не знает — о ней ни слова")
	Faces.see("sivy", "drinks")
	assert_eq(Faces.lever_use("sivy", "mix"), "Пьёт — подмешанное в питьё выпьет и не заметит")
	assert_true(Actions.hint("pour_wine@sivy").begins_with("Пьёт — "), "узнал — подсказка говорит, как сработает")
	assert_eq(Faces.lever_use("sivy", "distract"), "", "к другим действиям черта не относится")
	var card: Dictionary = {}
	for c: Dictionary in Faces.cards():
		if str(c["subject"]) == "sivy":
			card = c
	var uses: Array = []
	for f: Dictionary in card["facets"]:
		for it: Dictionary in f["items"]:
			uses.append(str(it["use"]))
	assert_true(uses.has("подмешанное в питьё выпьет и не заметит"), "и на странице «Люди» рядом с чертой")


func test_drinker_does_not_notice_the_taste() -> void:
	var noticed: Array = []
	for who: String in ["sivy", "yon"]:
		var before: Dictionary = WorldState.npcs[who].duplicate(true)
		Actions._pour({"dose": "sleep_herbs", "target": who, "kind": "npc"}, 10)
		noticed.append(Faces.has_trait(who, "drinks"))
		assert_true(Faces.has_trait("sivy", "drinks"))
		WorldState.npcs[who] = before
	assert_eq(noticed, [true, false])


func test_loud_noise_wakes_sleepers_but_not_a_sound_sleeper() -> void:
	var cell: Vector2i = Vector2i(20, 12)
	var n: Dictionary = _only("yon", cell, 0)
	Perception.make_noise(cell + Vector2i(1, 0), Perception.LOUD + 1)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(int(n["states"]["awake"]), 1, "громко рядом — проснулся")
	_with_traits("yon", ["sound_sleeper"] as Array[String])
	n = _only("yon", cell, 0)
	Perception.make_noise(cell + Vector2i(1, 0), Perception.LOUD + 1)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(int(n["states"]["awake"]), 0, "«Крепко спит» — не проснулся")


func test_night_noise_hater_comes_at_the_first_sound() -> void:
	_with_traits("yon", ["hates_night_noise"] as Array[String])
	var s: int = Clock.time_to_step(2, 0, 0)
	while Clock.day_part(s) != "night":
		s += Clock.STEPS_PER_MINUTE * 15
	WorldState.step = s
	var cell: Vector2i = Vector2i(20, 12)
	var n: Dictionary = _only("yon", cell)
	Perception.make_noise(cell + Vector2i(2, 2), 4)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(Array(n["goto"]).slice(0, 2), [22, 14], "ночью — с первого звука")


func test_who_fears_dark_walks_to_the_light_instead_of_checking() -> void:
	_with_traits("yon", ["fears_dark"] as Array[String])
	var s: int = Clock.time_to_step(2, 0, 0)
	while Clock.day_part(s) != "night":
		s += Clock.STEPS_PER_MINUTE * 15
	WorldState.step = s
	var post: Vector2i = Actions.object_cells["lantern_post"]
	var n: Dictionary = _only("yon", post + Vector2i(-2, 0))
	n["dir"] = Rules.dir_towards(post + Vector2i(-2, 0), post)
	var lit: Array[bool] = Senses.object_lights_lit()
	WorldState.objects["lantern_post"] = "out"
	Perception.lights_changed(lit, WorldState.step)
	var goto: Array = n["goto"]
	assert_false(goto.is_empty(), "куда-то пошёл")
	if not goto.is_empty():
		assert_ne(Vector2i(int(goto[0]), int(goto[1])), post, "не к погасшему фонарю")
		assert_gte(Senses.light_at(Vector2i(int(goto[0]), int(goto[1]))), Senses.DIM, "к свету")


func test_superstitious_believes_any_rumor_greedy_theft_rumor_is_full_strength() -> void:
	_with_traits("yon", ["superstitious"] as Array[String])
	Relations.shift("yon", Relations.NOAH, "trust", -3)
	assert_true(Gossip._believes("yon", "believe_trust"), "не доверяет, но суеверен — верит")
	assert_eq(Gossip._weaker("sivy.theft", 1), 1, "о краже нежадного — слабее увиденного")
	_with_traits("sivy", ["greedy"] as Array[String])
	assert_eq(Gossip._weaker("sivy.theft", 1), 0, "о краже жадного — как увиденному")


func test_guard_of_things_notices_twice_as_fast_in_his_place() -> void:
	var zone: String = ""
	for z: Variant in Perception.zone_access_data:
		if (Perception.zone_access_data[z]["owners"] as Array).has("shchuka"):
			zone = str(z)
	assert_ne(zone, "", "у Щуки есть своё место")
	var r: Rect2i = Rules.ctx()["zone_rects"][zone]
	WorldState.noah_x = r.position.x
	WorldState.noah_y = r.position.y
	var n: Dictionary = _only("shchuka", r.position + Vector2i(0, 2))
	n["dir"] = Rules.dir_towards(r.position + Vector2i(0, 2), r.position)
	var plain: int = Senses.notice_rate("shchuka", false)
	_with_traits("shchuka", ["guards_things"] as Array[String])
	n = _only("shchuka", r.position + Vector2i(0, 2))
	n["dir"] = Rules.dir_towards(r.position + Vector2i(0, 2), r.position)
	assert_eq(Senses.notice_rate("shchuka", false), plain * 2)


func test_people_page_says_what_he_saw_me_do() -> void:
	Faces.see("sivy", "drinks")
	FacesState.of().knows_noah["sivy"] = ["theft"]
	for c: Dictionary in Faces.cards():
		if str(c["subject"]) == "sivy":
			assert_eq(c["knows"], ["кражу"])


func test_self_showing_trait_is_learned_when_noah_sees_it_work() -> void:
	_with_traits("yon", ["sound_sleeper"] as Array[String])
	var cell: Vector2i = Vector2i(20, 12)
	_only("yon", cell, 0)
	WorldState.noah_x = cell.x + 2
	WorldState.noah_y = cell.y
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), cell)
	assert_true(Perception.can_see("noah", "yon"))
	assert_eq(Faces.level("yon", "sound_sleeper"), 0)
	Perception.make_noise(cell + Vector2i(1, 0), Perception.LOUD + 1)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(Faces.level("yon", "sound_sleeper"), Faces.SEEN, "грохнуло рядом, а он спит — узнал")


func test_a_drama_piece_seen_by_noah_reveals_the_trait_behind_it() -> void:
	_with_traits("yon", ["fears_dark"] as Array[String])
	var errors: Array[String] = []
	Drama.load_templates(JSON.parse_string(FileAccess.get_file_as_string(Drama.TEMPLATES)), errors)
	assert_eq(errors, [] as Array[String])
	var cell: Vector2i = Vector2i(20, 12)
	_only("yon", cell)
	WorldState.noah_x = cell.x + 2
	WorldState.noah_y = cell.y
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), cell)
	var inst: Dictionary = DramaState.of().drama.get("inst", {})
	inst["test"] = {"t": "dark_fright", "cast": {"scared": "yon"}}
	DramaState.of().drama["inst"] = inst
	Drama._fire_template("test", WorldState.step)
	assert_eq(Faces.level("yon", "fears_dark"), Faces.SEEN, "видел, как он пугается темноты — узнал")
