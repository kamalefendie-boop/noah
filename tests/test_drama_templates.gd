extends GutTest
## Драматург: куски истории из шаблонов (решение автора 18.12; #312). Ритм и шаблоны — подмена данных.

const DRAMA: Dictionary = {
	"cycle_days": 4,
	"phases": ["rest", "pressure", "pressure", "crisis"],
	"allow": {"rest": ["light"], "pressure": ["light", "medium"], "crisis": ["medium", "strong"]},
	"shape": [2],
	"templates": true,
}


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	ArcData.overlay.clear()
	World.load_arc()


func _use(drama: Dictionary, templates: Variant = null) -> Array[String]:
	ArcData.overlay["drama.json"] = drama.duplicate(true)
	if templates != null:
		ArcData.overlay[Drama.TEMPLATES] = templates
	var errors: Array[String] = World.read_arc()
	DramaState.of().drama = {}
	return errors


## Кто-то из людей арки с хотя бы одной чертой: [код, черта].
func _someone_with_trait() -> Array:
	var catalog: Dictionary = ArcData.traits_catalog().get("traits", {})
	for code: String in ArcData.npc_codes():
		for t: String in Faces.traits_of(Faces.subject_of(code)):
			if catalog.has(t):
				return [code, t]
	return []


func _ids() -> Array[String]:
	var out: Array[String] = []
	for e: Variant in DramaState.of().drama["plan"]:
		out.append(str((e as Array)[1]))
	return out


func test_shipped_templates_load_clean() -> void:
	assert_eq(_use(DRAMA), [] as Array[String], "data/drama_templates.json читается на заглушках без ошибок")
	assert_true(Drama.templates_on())


func test_off_without_flag() -> void:
	var d: Dictionary = DRAMA.duplicate(true)
	d.erase("templates")
	_use(d)
	assert_false(Drama.templates_on(), "без templates: true шаблонов нет")


func test_cast_by_traits_and_plan_filled() -> void:
	var pick: Array = _someone_with_trait()
	assert_false(pick.is_empty(), "у заглушек есть черты")
	var tpls: Dictionary = {"templates": {
		"t_one": {"strength": "light", "time": "20:00", "cast": {"x": {"traits": [pick[1]]}}, "then": ["trust:{x}+1"],
				"says": [{"who": "{x}", "text": "Ну и ну."}]},
		"t_two": {"strength": "light", "time": "21:00", "cast": {"x": {}, "y": {}}, "then": ["trust:{x}.{y}-1"]},
		"t_never": {"strength": "light", "time": "22:00", "cast": {"x": {"traits": [pick[1]], "not_traits": [pick[1]]}}},
	}}
	assert_eq(_use(DRAMA, tpls), [] as Array[String])
	var cast: Dictionary = Drama.cast_for("t_one", 0)
	assert_true(Faces.traits_of(Faces.subject_of(str(cast["x"]))).has(str(pick[1])), "роль — с нужной чертой")
	var two: Dictionary = Drama.cast_for("t_two", 0)
	assert_ne(two["x"], two["y"], "роли — разные люди")
	assert_eq(Drama.cast_for("t_never", 0), {}, "невозможная роль — шаблон не встаёт")
	WorldState.step = 0
	Drama.on_minute(0)
	var ids: Array[String] = _ids()
	assert_eq(ids.size(), 2, "план добит шаблонами до формы цикла")
	for id: String in ids:
		assert_true(id.begins_with(Drama.TPL))
	assert_false(ids.has(Drama.TPL + "t_never:0"))


func test_template_fires_with_effects() -> void:
	var pick: Array = _someone_with_trait()
	var tpls: Dictionary = {"templates": {
		"t_one": {"strength": "light", "time": "20:00", "cast": {"x": {"traits": [pick[1]]}}, "then": ["trust:{x}+2"]},
	}}
	var d: Dictionary = DRAMA.duplicate(true)
	d["shape"] = [1]
	_use(d, tpls)
	WorldState.step = 0
	Drama.on_minute(0)
	var entry: Array = DramaState.of().drama["plan"][0]
	var who: String = str(DramaState.of().drama["inst"][entry[1]]["cast"]["x"])
	var before: int = Relations.value(who, Relations.NOAH, "trust")
	Drama.on_minute(int(entry[0]))
	assert_eq(Relations.value(who, Relations.NOAH, "trust"), before + 2, "последствия шаблона сработали")
	assert_true((DramaState.of().drama["plan"] as Array).is_empty())


## Сцена — только между теми, кто не спит и стоит рядом; спят — роли другие или сцена ждёт (#483).
func test_scene_needs_people_awake_and_together() -> void:
	var tpls: Dictionary = {"templates": {
		"t_two": {"strength": "light", "time": "20:00", "cast": {"x": {}, "y": {}}, "then": ["trust:{x}.{y}-1", "trust:{x}-1"]},
	}}
	var d: Dictionary = DRAMA.duplicate(true)
	d["shape"] = [1]
	assert_eq(_use(d, tpls), [] as Array[String])
	WorldState.step = 0
	Drama.on_minute(0)
	var entry: Array = (DramaState.of().drama["plan"][0] as Array).duplicate()
	var codes: Array[String] = ArcData.npc_codes()
	for code: String in codes:
		(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 0
	var at: int = int(entry[0])
	Drama.on_minute(at)
	var plan: Array = DramaState.of().drama["plan"]
	assert_eq(plan.size(), 1, "все спят — сцена ждёт")
	assert_eq(int((plan[0] as Array)[0]), at + Drama.RETRY_MINUTES * Clock.STEPS_PER_MINUTE)
	var pair: Array[String] = [codes[0], codes[1]]
	var before: Dictionary = {}
	for code: String in codes:
		before[code] = Relations.value(code, Relations.NOAH, "trust")
	for i: int in range(2):
		(WorldState.npcs[pair[i]]["states"] as Dictionary)["awake"] = 1
		WorldState.npcs[pair[i]]["x"] = 5 + i
		WorldState.npcs[pair[i]]["y"] = 5
	Drama.on_minute(int((plan[0] as Array)[0]))
	assert_true((DramaState.of().drama["plan"] as Array).is_empty(), "двое проснулись рядом — сцена сыграна")
	var moved: Array[String] = []
	for code: String in codes:
		if Relations.value(code, Relations.NOAH, "trust") < int(before[code]):
			moved.append(code)
	assert_eq(moved.size(), 1)
	assert_true(pair.has(moved[0]), "сыграли те, кто рядом и не спит")


func test_scene_does_not_wait_forever() -> void:
	var tpls: Dictionary = {"templates": {"t": {"strength": "light", "time": "20:00", "cast": {"x": {}}, "then": ["trust:{x}-1"]}}}
	var d: Dictionary = DRAMA.duplicate(true)
	d["shape"] = [1]
	_use(d, tpls)
	WorldState.step = 0
	Drama.on_minute(0)
	for code: String in ArcData.npc_codes():
		(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 0
	var tries: int = 0
	while not (DramaState.of().drama["plan"] as Array).is_empty() and tries < 100:
		tries += 1
		Drama.on_minute(int((DramaState.of().drama["plan"][0] as Array)[0]))
	assert_eq(tries, 1 + Drama.WAIT_MINUTES / Drama.RETRY_MINUTES, "ждёт не дольше двух часов")


func test_same_world_same_plan_after_restore() -> void:
	_use(DRAMA)
	WorldState.step = 0
	var snap: Dictionary = WorldState.snapshot()
	Drama.on_minute(0)
	var first: Dictionary = DramaState.of().drama.duplicate(true)
	WorldState.restore(JSON.parse_string(JSON.stringify(snap)))
	Drama.on_minute(0)
	assert_eq(DramaState.of().drama["plan"], first["plan"], "откат — тот же план")
	assert_eq(DramaState.of().drama["inst"], first["inst"], "и те же роли")
	var again: Dictionary = WorldState.snapshot()
	WorldState.restore(JSON.parse_string(JSON.stringify(again)))
	assert_eq(DramaState.of().drama["inst"], first["inst"], "роли переживают снимок")


## Слова сцены: Ной рядом с тем, кто говорит, и слышит; играет сцену cycle раз подряд (по разу за цикл).
func _play(cycle: int) -> String:
	var who: String = ArcData.npc_codes()[0]
	(WorldState.npcs[who]["states"] as Dictionary)["awake"] = 1
	WorldState.npcs[who]["x"] = 5
	WorldState.npcs[who]["y"] = 5
	var iid: String = "tpl:t:%d" % cycle
	if not DramaState.of().drama.has("inst"):
		DramaState.of().drama["inst"] = {}
	DramaState.of().drama["inst"][iid] = {"t": "t", "cast": {"x": who}}
	var words: Array[String] = []
	var hear: Callable = func(_who: String, text: String) -> void: words.append(text)
	Perception.overheard.connect(hear)
	Drama._fire_template(iid, WorldState.step)
	Perception.overheard.disconnect(hear)
	return " ".join(words)


const WORDS: Dictionary = {"templates": {"t": {"strength": "light", "time": "20:00", "cast": {"x": {}},
		"says": [[{"who": "{x}", "text": "Раз."}], [{"who": "{x}", "text": "Два."}], [{"who": "{x}", "text": "Три."}]]}}}


## Слова чередуются (решение автора 23.12; #591): пока не прозвучали все, повтора нет.
func test_words_take_turns() -> void:
	assert_eq(_use(DRAMA, WORDS), [] as Array[String])
	WorldState.noah_x = 6
	WorldState.noah_y = 5
	var heard: Array[String] = []
	for i: int in range(6):
		heard.append(_play(i))
	var first: Array[String] = heard.slice(0, 3)
	first.sort()
	assert_eq(first, ["Два.", "Раз.", "Три."] as Array[String], "три раза — три разных")
	assert_eq(heard.slice(3), heard.slice(0, 3), "дальше — по тому же кругу")


## Ной далеко — слов не слышал, очередь не двигается. Возврат — те же слова; новый цикл и снимок её помнят.
func test_words_wait_for_noah_and_survive_the_loop() -> void:
	_use(DRAMA, WORDS)
	DramaState.of().drama = {"cycle": 0, "notice": 0, "plan": [], "held": [], "done": []}
	WorldState.noah_x = 40
	WorldState.noah_y = 30
	assert_eq(_play(0), "")
	assert_false(DramaState.of().drama.has("said"), "не слышал — не сказано")
	WorldState.noah_x = 6
	WorldState.noah_y = 5
	var before: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	var one: String = _play(1)
	WorldState.restore(before)
	assert_eq(_play(1), one, "вернулся — услышал то же")
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	Drama._plan(1, 4 * Clock.STEPS_PER_DAY)
	assert_eq(DramaState.of().drama["said"], {"t": 1}, "новый цикл и сохранение помнят, что сказано")
	assert_ne(_play(2), one)


func test_shipped_templates_have_three_wordings() -> void:
	_use(DRAMA)
	for tid: Variant in Drama._templates:
		assert_eq((Drama._templates[tid]["says"] as Array).size(), 3, str(tid))


func test_bad_templates_are_reported() -> void:
	var tpls: Dictionary = {"templates": {
		"bad_field": {"strength": "light", "time": "20:00", "cast": {"x": {}}, "oops": 1},
		"bad_trait": {"strength": "light", "time": "20:00", "cast": {"x": {"traits": ["no_such_trait"]}}},
		"bad_effect": {"strength": "light", "time": "20:00", "cast": {"x": {}}, "then": ["no_such_word:{x}"]},
		"bad_says": {"strength": "light", "time": "20:00", "cast": {"x": {}}, "says": [{"who": "{nobody}", "text": "?"}]},
		"bad_words": {"strength": "light", "time": "20:00", "cast": {"x": {}}, "says": [[{"who": "{x}", "text": "?"}], []]},
		"no_cast": {"strength": "light", "time": "20:00"},
	}}
	var all: String = ", ".join(_use(DRAMA, tpls))
	for bit: String in ["oops", "no_such_trait", "bad_effect", "bad_says", "bad_words", "no_cast"]:
		assert_string_contains(all, bit)
