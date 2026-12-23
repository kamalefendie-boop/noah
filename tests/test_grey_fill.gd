extends GutTest
## Наполнение серой арки под системы (#483). Содержание автору не пересказывать: здесь — только то,
## что ветки живут от мира (кто что видел и сделал), а Драматург собирает дни.


func before_each() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp1")  # утро вторника


func after_each() -> void:
	TestKit.reset()


func _advance_to(text: String) -> void:
	var target: int = Clock.parse_time(text)
	while WorldState.step < target and Head.deaths.is_empty() and WorldState.arc_outcome == "":
		World.step()


func _put_noah(zone: String) -> void:
	var cell: Vector2i = Schedules.spots[zone][0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func test_free_days_are_full_and_the_last_night_is_the_spine() -> void:
	_advance_to("d2 06:32")
	var by_day: Dictionary = {}
	for entry: Variant in DramaState.of().drama["plan"]:
		var day: int = int((entry as Array)[0]) / Clock.STEPS_PER_DAY + 1
		by_day[day] = int(by_day.get(day, 0)) + 1
	assert_gte(int(by_day.get(2, 0)), 14, "вторник полон")
	assert_gte(int(by_day.get(3, 0)), 8, "среда полна")
	assert_false(by_day.has(4), "ночь развязки Драматург не трогает")


func test_every_named_person_has_a_character() -> void:
	for code: String in ArcData.npc_codes():
		if str((ArcData.npcs()[code] as Dictionary).get("nameless", "")) != "":
			continue
		assert_false(Faces.traits_of(code).is_empty(), "%s: есть черты" % code)
		assert_false((ArcData.npcs()[code] as Dictionary).get("relations", {}).is_empty(), "%s: есть отношения к другим" % code)


func test_theft_is_known_to_who_saw_it() -> void:
	_advance_to("d3 13:00")
	# Идёт к ней — и смотрит на неё.
	WorldState.noah_x = 65
	WorldState.noah_y = 92
	_advance_to("d3 13:04")
	World.submit("move:65,94")
	_advance_to("d3 13:07")
	assert_true(bool(WorldState.flags.get("teeth_gone", false)))
	assert_true(Head.facts.has("veronika_took_teeth"), "Ной стоял рядом — видел")
	assert_true(Gossip.knows_of("noah", "veronika", "theft"))


func test_the_owner_blames_whoever_he_knows() -> void:
	_advance_to("d3 14:40")
	assert_true(bool(WorldState.flags.get("teeth_gone", false)))
	var saved: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	_advance_to("d3 14:46")
	assert_false(bool(WorldState.flags.get("teeth_solved", false)), "никто не видел — виновного нет")
	WorldState.restore(saved)
	Gossip._remember("yon", "veronika", "theft")
	_advance_to("d3 14:46")
	assert_true(bool(WorldState.flags.get("teeth_solved", false)), "до него дошёл слух — знает")
	assert_lt(Relations.value("yon", "veronika", "trust"), 0)
	WorldState.restore(saved)
	_put_noah("kitchen_tent")
	FacesState.of().knows_noah["yon"] = ["theft"]
	var wounds: int = WorldState.noah_wounds
	_advance_to("d3 14:46")
	assert_gt(WorldState.noah_wounds, wounds, "вор известен — думает на Ноя")


func test_new_talks_open_and_close() -> void:
	_advance_to("d2 12:00")
	for who: String in ["lia", "pia", "matilda", "veronika"]:
		assert_false(Dialogues.talks_with(who, false).is_empty(), "с %s можно поговорить" % who)


## Сцены со временем: люди и правда на месте и не спят (#487) — без Ноя, день за днём.
func test_people_are_in_place_when_the_scene_is_due() -> void:
	RunState.no_noah = true
	WorldState.noah_x = 5
	WorldState.noah_y = 5
	var by_id: Dictionary = {}
	var due: Dictionary = {}
	for e: Variant in ArcData.events():
		by_id[str(e["id"])] = e
		var steps: Array[int] = []
		if e.has("at"):
			steps.append(Clock.parse_time(str(e["at"])))
		elif e.has("piece"):
			for d: Variant in ((e["piece"] as Dictionary).get("window", []) as Array):
				steps.append(Clock.parse_time("d%d %s" % [int(d), e["piece"]["time"]]))
		for s: int in steps:
			due[s] = (due.get(s, []) as Array) + [str(e["id"]).trim_prefix("dr_")]
	var bad: Array[String] = []
	while WorldState.step < Clock.parse_time("d4 00:00"):
		WorldState.counters["camp_suspicion"] = 0  # иначе Йон бросит котёл и пойдёт искать Ноя
		for id: Variant in due.get(WorldState.step, []):
			for c: Variant in (by_id[str(id)] as Dictionary).get("if", []):
				var t: String = str(c)
				if t.begins_with("at:") and not t.contains("noah") and not World.check(t):
					bad.append("%s %s" % [id, t])
			for l: Variant in (by_id[str(id)] as Dictionary).get("lines", []):
				if WorldState.npc_state(str(l["who"]), "awake") == 0:
					bad.append("%s — %s спит" % [id, l["who"]])
		World.step()
	RunState.no_noah = false
	assert_eq(bad, [] as Array[String], "сцену никто не увидит: людей нет на месте")


func test_mood_word_follows_gender() -> void:
	assert_eq(DialogueView.mood_word("calm", true), "спокойна")
	assert_eq(DialogueView.mood_word("drunk2", false), "пьян в стельку")
	assert_eq(DialogueView.mood_word("", true), "")


## Узнанное о человеке — по-русски: род, имя с большой буквы, желание и страх не слиты с именем (#487).
func test_learned_words_read_well() -> void:
	assert_eq(Faces.label_of("pia", "superstitious"), "Суеверна")
	assert_eq(Faces.label_of("horst", "armed"), "Вооружён")
	assert_eq(Faces._inside("Агнес — только его"), "Агнес — только его")
	assert_eq(Faces._inside("Яда"), "яда")
	var learned: Dictionary = ArcData.traits_catalog()["learned"]
	for how: String in ["seen", "heard"]:
		assert_true(str(learned["fear_" + how]).contains("боится") and str(learned["want_" + how]).contains("хочет"))


## Каждую тайну человека можно узнать целиком, а не только слухом (#591).
func test_every_secret_can_be_learned() -> void:
	var people: Array[String] = Designs.with_secrets()
	assert_gt(people.size(), 0)
	for who: String in people:
		for f: String in StateSchema.DESIGN_FACETS:
			var full: bool = false
			for door: Dictionary in Designs._doors[who][f]:
				for key: Variant in door["keys"]:
					full = full or bool((key as Array)[1])
			assert_true(full, "%s, %s — только слухи" % [who, f])
