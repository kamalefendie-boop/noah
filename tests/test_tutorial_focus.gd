extends GutTest
## Обучение можно пройти, нажимая только туда, куда показывает точка внимания (#513): ни одной подсказки,
## которая никуда не ведёт. Игрок здесь — без графики, по Prologue.point. Содержание арки не пересказывается.


func after_each() -> void:
	WorldState.combat = {}


## Что сделает мышь в этой точке: команды мира.
func _press(p: Dictionary) -> Array[String]:
	match str(p["kind"]):
		"cell" when Combat.is_noah_turn():
			var thing: Dictionary = CombatLessons.thing(CombatLessons.current())
			return ["cuse:%s,%s" % [thing["object"], thing["action"]]]
		"cell":
			return ["move:%d,%d" % [p["cell"].x, p["cell"].y]]
		"button":
			var id: String = p["id"]
			if id.begins_with("cpush:"):
				return [id]
			return ["action:%s%s50" % [id, Actions.DOSE_SEP] if Actions.dose_of(id) != "" else "action:" + id]
		"person":
			var talks: Array[Dictionary] = Dialogues.talks_with(p["npc"])
			if talks.is_empty():
				return ["move:%d,%d" % [p["cell"].x, p["cell"].y]]
			return [str(talks[0]["id"])]
		"say":
			var options: Array[Dictionary] = Dialogues.options()
			for o: Dictionary in options:
				if o["id"] == p["id"]:
					return ["say:" + str(o["id"])]
			return ["say:" + str(options[0]["id"])]
		"hud":
			return [{"wait": "wait", "end_turn": "cend",
					"sneak": "sneak:off" if WorldState.sneak else "sneak:on"}[p["id"]]]
		"look":
			return []  # нажимать нечего: смотри
		"turn":
			return ["look:%d" % Rules.dir_towards(WorldState.noah_cell(), p["cell"])]
		"field":
			if CombatDodge.is_asking():
				return ["cdodge:%d,%d" % [p["cell"].x, p["cell"].y]]
			if p["id"] == "":
				return ["cmove:%d,%d" % [p["cell"].x, p["cell"].y]]
			if not Combat.noah_sees(p["id"]):
				return ["cface:%d" % Rules.dir_towards(CombatGrid.noah(), p["cell"])]
			return ["cstab:" + str(p["id"]) if Combat.can_stab(p["id"]) else "cthrow:%s,body,hit" % p["id"]]
	return []


## Какая арка: «Срок» проверяется так же (test_srok_tutorial).
func _begin() -> void:
	TestKit.reset(12345, true)


func test_following_the_focus_finishes_the_tutorial() -> void:
	_begin()
	LoopManager.new_game(12345)
	var follow: Callable = func() -> void: Prologue.collect()
	World.ticked.connect(follow)
	var last: String = ""
	var since: int = WorldState.step
	var idle: int = 0
	var looks: Dictionary = {}
	while Prologue.active() and Head.life == 1 and idle < 4000:
		idle += 1
		var p: Dictionary = Prologue.point()
		var key: String = "%s %s %s" % [Prologue.current().get("id", "-"), p.get("kind", ""), p.get("id", "")]
		if key != last or WorldState.wait_until >= 0 or Body.asleep():
			last = key
			since = WorldState.step
		if p.get("kind", "") == "look":
			looks[p["words"]] = int(looks.get(p["words"], 0)) + 1
		if WorldState.path.is_empty() and not p.is_empty():
			for cmd: String in _press(p):
				World.submit(cmd)
		elif p.is_empty() and Combat.is_noah_turn():
			World.submit("cend")
		elif p.is_empty() and CombatDodge.is_asking():
			World.submit("cdodge:no")
		var step: int = WorldState.step
		World.step()
		if WorldState.step != step:
			idle = 0
		if WorldState.step - since > 3 * Clock.STEPS_PER_HOUR:
			break
	World.ticked.disconnect(follow)
	assert_eq(Head.life, 1, "по подсказкам не умирают")
	assert_false(Prologue.active(), "дошли до точки ноль; застряли на: %s, %s" % [last, Clock.format_step(WorldState.step)])
	for lesson: Dictionary in ArcData.load_json("combats/prologue_edge.json")["lessons"]:
		if lesson["how"] != "spared":
			assert_has(Head.prologue_seen, CombatLessons.MARK + str(lesson["id"]), "урок боя сделан")
	for focus: Dictionary in ArcData.load_json("prologue.json")["focus"]:
		assert_has(Head.prologue_seen, focus["id"], "урок сделан")
		# Каждый цвет взгляда виден не меньше трёх секунд игры на x1 (#630).
		for look: Dictionary in focus.get("looks", []):
			assert_gt(int(looks.get(look["words"], 0)), 3 * 10, "разглядел: %s" % look["words"])
