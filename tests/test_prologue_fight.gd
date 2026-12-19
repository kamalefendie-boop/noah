extends GutTest
## Начальный бой пролога серой арки (#107, #215; «3. Геймплей» → «Начальный бой»; автор 17.12 —
## гоблины против трёх наёмников; 19.12, #403 — у гоблинов 2 раны, гоблинов четыре). Ной сам наносит
## четыре удара по урокам боя: ближний и бросок, каждый спереди и со спины. Ранят ли Ноя — решает полоса. Игрок «по подсказкам» — бот: идёт на клетку урока и бьёт. Содержание арки в
## сообщениях не пересказывается: проверяются уроки, ходы и строки, которые пишет сам бой.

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


## Бой с новой игры. follow — ходить по урокам; иначе Ной только кончает ход. Возвращает ходы Ноя.
func _fight(follow: bool) -> int:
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
	while Combat.is_active() and Head.life == 1 and guard < 20000:
		if Combat.is_noah_turn():
			var t: int = int(WorldState.combat.get("turn", 0))
			if t != last:
				last = t
				turns += 1
				if DEBUG:
					_dump(t)
				if follow:
					_follow_lesson()
			World.submit("cend")
		World.step()
		guard += 1
	Combat.combat_log.disconnect(_on_log)
	return turns


## Игрок по подсказке урока (CombatLessons.tutor_commands).
func _follow_lesson() -> void:
	for cmd: String in CombatLessons.tutor_commands():
		if DEBUG:
			print(" > ", cmd)
		World.submit(cmd)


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


func test_noah_lands_the_four_blows_himself() -> void:
	var turns: int = _fight(true)
	assert_eq(Head.life, 1, "Ной жив")
	assert_false(Combat.is_active(), "бой кончился")
	assert_true(WorldState.flags.has("pro_won"), "бой выигран")
	assert_eq(CombatLessons.passed({"id": "prologue_edge"}), 4, "все четыре урока")
	assert_between(turns, 4, 6, "бой на 4–6 ходов Ноя")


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
	_fight(false)
	assert_eq(Head.life, 1, "Ной жив")
	assert_false(Combat.is_active())
	assert_true(WorldState.flags.has("pro_won"), "и без Ноя свои выигрывают")


func test_bad_lessons_are_data_errors() -> void:
	var errors: Array[String] = []
	var units: Array = [{"id": "g", "side": "enemy"}, {"id": "m", "side": "ours"}]
	CombatLessons.compile([{"id": "a", "target": "m", "how": "kick", "side": "up", "thought": ""},
			{"id": "a", "target": "g", "how": "stab", "side": "back", "thought": "x"}], units, "тест", errors)
	assert_eq(errors.size(), 5, "свой вместо врага, how, side, пустая строка, повторный id")
