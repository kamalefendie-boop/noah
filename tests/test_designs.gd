extends GutTest
## Замыслы именных (#127): стадии к желанию по условиям на мир, распорядок стадии, обрыв нити
## погибшего, запасная ветка при потере опоры, итоги в летопись, желание и страх — грани, как черты.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _cond(text: String) -> bool:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_world_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String])
	return Rules.check(c)


func _night() -> void:
	while Clock.day_part(WorldState.step) != "night":
		WorldState.step += Clock.STEPS_PER_MINUTE * 30


func test_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])
	assert_true(Designs.has_plan("yon"))


func test_stages_advance_by_world_one_per_minute() -> void:
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "", "условие первой стадии не выполнено")
	Relations.shift("yon", "noah", "trust", 1)
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "grumbles")
	assert_true(_cond("plan:yon==grumbles"))
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "hoards", "шаг за минуту")
	assert_eq(Relations.value("yon", "horst", "fear"), 1, "последствия стадии")
	assert_true(_cond("plan:yon>=grumbles"))
	assert_false(_cond("plan:yon>=decides"))
	var entry: Dictionary = Schedules.entries["yon"][Schedules.active_entry("yon", WorldState.step)]
	if Clock.day_part(WorldState.step) != "night":
		assert_eq(str(entry["zone"]), "kitchen_tent", "стадия меняет распорядок")
	_night()
	Designs.on_minute()
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "ready")
	assert_eq(Designs.results(), {"yon": "left"})


func test_dead_thread_stops_at_its_stage() -> void:
	Relations.shift("yon", "noah", "trust", 1)
	Designs.on_minute()
	WorldState.npcs["yon"]["out"] = "dead"
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "grumbles", "нить оборвалась")


func test_lost_support_goes_to_fallback() -> void:
	Relations.shift("yon", "noah", "trust", 1)
	Designs.on_minute()
	WorldState.npcs["hilda"]["out"] = "dead"
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "alone", "опора выбыла — запасная ветка")
	assert_true(_cond("plan:yon>=alone"))
	assert_false(_cond("plan:yon>=grumbles"), "другая ветка")
	assert_eq(Designs.results(), {"yon": "stayed"})


func test_plans_roll_back_with_world() -> void:
	var snap: Dictionary = WorldState.snapshot()
	Relations.shift("yon", "noah", "trust", 1)
	Designs.on_minute()
	assert_eq(Designs.stage("yon"), "grumbles")
	WorldState.restore(snap)
	assert_eq(Designs.stage("yon"), "")


func test_results_go_to_chronicle() -> void:
	var rec: Dictionary = Outcomes.compose(Outcomes.worst_outcome())
	assert_true((rec["legacy"] as Array).has("%s:plan:yon=stayed" % Head.arc))
	assert_true((rec["epilogue"] as Array).has("%s — остался" % ArcData.npc_name("yon")))


## Тайну не видно со стороны (решение автора 23.12, #591): стой хоть весь день рядом — не узнаешь.
func test_secrets_are_not_seen_in_passing() -> void:
	var cell: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = cell.x + 1
	WorldState.noah_y = cell.y
	WorldState.noah_dir = Rules.dir_towards(WorldState.noah_cell(), cell)
	assert_true(Perception.can_see("noah", "yon"))
	for i: int in range(5):
		Faces.on_step()
		Faces.on_minute()
	assert_true(Head.faces.has("yon"), "самого человека Ной увидел")
	assert_eq(Faces.level("yon", StateSchema.WANT), 0)
	assert_eq(Faces.level("yon", StateSchema.FEAR), 0)


## Сказал сам — знаю, сказал другой — слух; потом услышал от него самого — слух стал знанием.
func test_secret_from_a_talk() -> void:
	watch_signals(Head)
	Head.heard["laska:scared:0"] = true
	Faces.on_minute()
	assert_eq(Faces.level("yon", StateSchema.WANT), Faces.HEARD, "о нём сказал другой — слух")
	assert_signal_emitted_with_parameters(Head, "noah_thought", ["secret", "Йон. Чего хочет, если не врут: уйти из отряда."])
	Head.heard["yon:afraid:1"] = true
	Faces.on_minute()
	assert_eq(Faces.level("yon", StateSchema.WANT), Faces.SEEN, "сказал сам — тайна узнана")
	assert_signal_emit_count(Head, "noah_thought", 2)
	Faces.on_minute()
	assert_signal_emit_count(Head, "noah_thought", 2, "мысль — один раз")


## Дело приносит факт (событие, находка, поступок), подслушанное — когда фраза сложилась целиком.
func test_secret_from_a_deed_and_from_overhearing() -> void:
	Head.fragments["yon_gossip_1"] = [0]
	Faces.on_minute()
	assert_eq(Faces.level("yon", StateSchema.FEAR), 0, "обрывка мало")
	Head.fragments["yon_gossip_1"] = [0, 1]
	Faces.on_minute()
	assert_eq(Faces.level("yon", StateSchema.FEAR), Faces.SEEN)
	Head.faces.clear()
	Head.fragments.clear()
	Knowledge.learn("horst_temper")
	Faces.on_minute()
	assert_eq(Faces.level("yon", StateSchema.FEAR), Faces.SEEN, "узнал факт — узнал и тайну за ним")


func test_secret_doors_are_checked() -> void:
	var d: Dictionary = ArcData.load_json("designs.json")
	d["yon"]["want"] = {"label": "Уйти", "shows": ["at:{who},kitchen_tent"]}
	d["yon"]["fear"] = {"label": "Хорста", "doors": ["fact:nothing", "talk:yon.nowhere", "said:nobody_0", "look:yon"]}
	ArcData.overlay["designs.json"] = d
	var errors: Array[String] = []
	Designs.load_arc(errors)
	var text: String = "\n".join(errors)
	assert_string_contains(text, "shows не бывает")
	assert_string_contains(text, "нужны label и хоть одна дверь")
	for bit: String in ["fact:nothing", "talk:yon.nowhere", "said:nobody_0", "look:yon"]:
		assert_string_contains(text, bit)


func test_want_and_fear_are_facets_learned_like_traits() -> void:
	assert_true(Faces.traits_of("yon").has(StateSchema.WANT))
	assert_eq(Faces.level("yon", StateSchema.FEAR), 0)
	Faces.hear("yon", StateSchema.FEAR)
	assert_eq(Faces.level("yon", StateSchema.FEAR), Faces.HEARD, "слух — половина")
	Faces.see("yon", StateSchema.WANT)
	var card: Dictionary = {}
	for c: Dictionary in Faces.cards():
		if c["subject"] == "yon":
			card = c
	var texts: Array = []
	for f: Dictionary in card["facets"]:
		for it: Dictionary in f["items"]:
			texts.append(it["text"])
	assert_true(texts.has("Уйти из отряда"))
	assert_true(texts.has("Хорста"))
	var errors: Array[String] = []
	Rules.compile_conditions(["knows:yon.want"], "тест", errors)
	Rules.compile_effects(["rumor:yon.fear"], "тест", errors)
	assert_eq(errors, [] as Array[String])


func test_load_checks() -> void:
	var d: Dictionary = ArcData.load_json("designs.json")
	var yon: Dictionary = d["yon"]
	yon["leans_on"] = ["hilda", "horst", "sivy"]
	yon["stages"] = (yon["stages"] as Array).slice(0, 3)
	yon["results"] = [yon["results"][0]]
	ArcData.overlay["designs.json"] = d
	var errors: Array[String] = []
	Designs.load_arc(errors)
	var text: String = ", ".join(errors)
	assert_string_contains(text, "не больше чем на 2")
	assert_string_contains(text, "4–6")
	assert_string_contains(text, "2–3")
	var e2: Array[String] = []
	Rules.compile_conditions(["plan:yon==nothing"], "тест", e2)
	assert_eq(e2.size(), 1)
