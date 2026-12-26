extends GutTest
## Начальный бой пролога (#107, #215, #651; автор 17.12 — гоблины против трёх наёмников; 19.12, #403 — у
## гоблинов 2 раны, гоблинов четыре). Уроки новых правил: спина, толчок, второе действие за силы, предмет на поле,
## бросок, уворот. Игрок «по подсказкам» — бот: CombatLessons.tutor_next. Содержание арки в сообщениях не
## пересказывается: проверяются уроки, ходы и строки, которые пишет сам бой.

const DEBUG: bool = false

var _log: Array[String] = []


func before_each() -> void:
	TestKit.reset(12345, true)
	_log.clear()


func after_each() -> void:
	TestKit.reset()


func _on_log(text: String) -> void:
	_log.append(text)
	if DEBUG:
		print("   ", text)


## Чем игрок отвечает на удар: по подсказке, "no" — принимает, число — уходит в клетку с таким номером.
const HINTED: String = "hint"


## Бой с новой игры. follow — ходить по урокам; иначе Ной только кончает ход. Возвращает ходы Ноя.
func _fight(follow: bool, answer: String = HINTED) -> int:
	TestKit.reset(12345, true)
	LoopManager.new_game(12345)
	Combat.combat_log.connect(_on_log)
	var guard: int = 0
	while not Combat.is_active() and guard < 8 * 60:
		World.step()
		guard += 1
	assert_true(Combat.is_active(), "бой начался")
	var turns: int = 0
	var last: int = -1
	guard = 0
	while Combat.is_active() and Head.life == 1 and guard < 6000:
		if CombatDodge.is_asking():
			World.submit(_answer(answer))
		elif Combat.is_noah_turn():
			var t: int = int(WorldState.combat.get("turn", 0))
			if t != last:
				last = t
				turns += 1
				if DEBUG:
					_dump(t)
			World.submit(CombatLessons.tutor_next() if follow else "cend")
		World.step()
		guard += 1
	Combat.combat_log.disconnect(_on_log)
	return turns


func _answer(answer: String) -> String:
	if answer == HINTED:
		return CombatLessons.tutor_next()
	if answer == "no":
		return "cdodge:no"
	var cells: Array[Vector2i] = CombatDodge.cells(WorldState.combat, CombatDodge.striker())
	var cell: Vector2i = cells[answer.to_int() % cells.size()]
	return "cdodge:%d,%d" % [cell.x, cell.y]


func _dump(t: int) -> void:
	var c: Dictionary = WorldState.combat
	var line: String = "TURN %d noah(%d,%d d%d) nw %d lesson %s |" % [t, WorldState.noah_x, WorldState.noah_y,
			WorldState.noah_heading, WorldState.noah_wounds, CombatLessons.current().get("id", "-")]
	for u: String in (c["units"] as Dictionary):
		var ud: Dictionary = c["units"][u]
		line += " %s(%d,%d d%d w%d%s)" % [u, int(ud["x"]), int(ud["y"]), int(ud["dir"]), int(ud["wounds"]),
				"" if str(ud["out"]) == "" else " OUT"]
	print(line)


func _seen(part: String) -> bool:
	for line: String in _log:
		if line.contains(part):
			return true
	return false


func test_following_the_hints_teaches_all_six() -> void:
	var turns: int = _fight(true)
	assert_eq(Head.life, 1, "Ной жив")
	assert_false(Combat.is_active(), "бой кончился")
	assert_true(WorldState.flags.has("pro_won"), "бой выигран")
	assert_eq(CombatLessons.passed({"id": "prologue_edge"}), 6, "все шесть уроков")
	assert_between(turns, 4, 6, "бой на 4–6 ходов Ноя")
	assert_eq(WorldState.noah_wounds, 0, "кто слушает подсказки, цел")


## Уклонился не туда, куда показано, или принял удар — бой не разваливается.
func test_other_answers_to_the_blow_are_fine() -> void:
	for answer: String in ["no", "1", "3", "5"]:
		var turns: int = _fight(true, answer)
		assert_eq(Head.life, 1, "%s: жив" % answer)
		assert_true(WorldState.flags.has("pro_won"), "%s: выигран" % answer)
		assert_between(turns, 4, 7, answer)
		# Кто принимает удары, не проходит уворот — и бочку: за поворот к ней бьют, и Щука добивает последнего (#679).
		assert_eq(CombatLessons.passed({"id": "prologue_edge"}), 4 if answer == "no" else 6, answer)


## Удар ждёт ответа — точка внимания на клетке, куда уйти; предмет рядом с врагом — на предмете.
func test_the_pointer_waits_for_the_blow() -> void:
	LoopManager.new_game(12345)
	var words: Array[String] = []
	var guard: int = 0
	while guard < 3000 and not Head.prologue_seen.has("lesson:use") and (Combat.is_active() or guard < 480):
		if Combat.waits_for_noah():
			var p: Dictionary = Prologue.point()
			var line: String = "%s|%s" % [p.get("words", ""), CombatLessons.thought()]
			if not words.has(line):
				words.append(line)
			if CombatDodge.is_asking():
				assert_eq(p.get("cell"), CombatLessons.dodge_cell())
			World.submit(CombatLessons.tutor_next())
		World.step()
		guard += 1
	var lessons: Dictionary = {}
	for l: Dictionary in ArcData.load_json("combats/prologue_edge.json")["lessons"]:
		lessons[l["id"]] = l
	assert_has(words, "Толкни|" + str(lessons["push"]["thought"]))
	assert_has(words, "Ударь|" + str(lessons["stab_open"]["thought"]))
	assert_has(words, "Опрокинуть бочку|" + str(lessons["use"]["thought"]))
	assert_has(words, "Щёлкни сюда — увернёшься|" + str(lessons["dodge"]["thought"]))


## Ноя спасли — строка о том, чем это кончилось бы; без сил — своя.
func test_the_rescue_says_what_it_would_have_been() -> void:
	LoopManager.new_game(12345)
	while not Combat.is_active():
		World.step()
	var c: Dictionary = WorldState.combat
	var lessons: Dictionary = {}
	for l: Dictionary in ArcData.load_json("combats/prologue_edge.json")["lessons"]:
		lessons[l["id"]] = l["thought"]
	CombatLessons.note_spared(c)
	assert_eq(CombatLessons.thought(c), lessons["spared"])
	c["noah_force"] = 0
	CombatLessons.note_spared(c)
	assert_eq(CombatLessons.thought(c), lessons["spared_spent"])
	c["turn"] = int(c["turn"]) + 2
	assert_ne(CombatLessons.thought(c), lessons["spared_spent"], "дальше — снова уроки")


## Остался один уворот, а враг в шаге — «Конец хода»: подпустить его.
func test_the_last_dodge_waits_for_the_enemy() -> void:
	LoopManager.new_game(12345)
	while not Combat.is_active() or not Combat.is_noah_turn():
		World.step()
	var wait: String = ""
	for l: Dictionary in ArcData.load_json("combats/prologue_edge.json")["lessons"]:
		if l["id"] != "dodge":
			Head.prologue_seen.append("lesson:" + str(l["id"]))
		else:
			wait = l["wait"]
	var c: Dictionary = WorldState.combat
	var foe: Dictionary = c["units"]["pg_blade"]
	var me: Vector2i = CombatGrid.noah(c)
	var dir: Vector2i = WorldState.DIRS[WorldState.noah_dir]
	foe["x"] = me.x + dir.x
	foe["y"] = me.y + dir.y
	assert_eq(CombatLessons.thought(), wait)
	assert_eq(Prologue.point().get("words"), "Конец хода")


func test_goblins_have_two_wounds_like_noah() -> void:
	var cd: Dictionary = ArcData.load_json("combats/prologue_edge.json")
	var enemies: int = 0
	var ours: int = (cd.get("ours", cd.get("camp", [])) as Array).size()
	for u: Variant in cd["units"]:
		if str((u as Dictionary).get("side", "enemy")) == "enemy":
			enemies += 1
		else:
			ours += 1
	assert_eq(enemies, 4, "четыре гоблина")
	assert_eq(ours, 3, "три наёмника на стороне Ноя")
	for u: Variant in cd["units"]:
		if str((u as Dictionary).get("kind", "")) == "goblin":
			assert_eq(int((u as Dictionary)["wounds_max"]), Combat.NOAH_WOUNDS_MAX / Combat.WOUND_HALVES,
					"у гоблина раны — как у Ноя")


## Ной ничего не делает — страж не даёт ему умереть, бой выигран.
func test_passive_noah_survives_the_fight() -> void:
	for answer: String in [HINTED, "no"]:
		_fight(false, answer)
		assert_eq(Head.life, 1, "%s: Ной жив" % answer)
		assert_false(Combat.is_active())
		assert_true(WorldState.flags.has("pro_won"), "%s: и без Ноя свои выигрывают" % answer)


func test_bad_lessons_are_data_errors() -> void:
	var errors: Array[String] = []
	var units: Array = [{"id": "g", "side": "enemy"}, {"id": "m", "side": "ours"}]
	CombatLessons.compile([{"id": "a", "target": "m", "how": "kick", "side": "up", "thought": ""},
			{"id": "a", "target": "g", "how": "stab", "side": "back", "thought": "x"}], units, "тест", errors)
	assert_eq(errors.size(), 4, "свой вместо врага, how, пустая строка, повторный id")
	errors.clear()
	CombatLessons.compile([{"id": "a", "how": "stab", "side": "spent", "thought": "x"}, {"id": "b", "how": "push", "thought": "x"}],
			units, "тест", errors)
	assert_eq(errors.size(), 1, "сторона не от того дела; толчку сторона не нужна")
	errors.clear()
	CombatLessons.compile([{"id": "a", "how": "use", "target": "edge_tar", "thought": "x"}, {"id": "b", "how": "use", "target": "g", "thought": "x"}],
			units, "тест", errors)
	assert_eq(errors.size(), 1, "у урока с предметом цель — предмет, с которым в бою есть что сделать")
