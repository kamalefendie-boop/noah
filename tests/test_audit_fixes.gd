extends GutTest
## Исправления по аудиту Fable 5.2 от 10 декабря 2026 (claude/review-fable-2026-12-10-code.md).
## Номера — как в отчёте (К — код, Г — геймплей).

const COMBAT: String = "goblin_ravine"
const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Senses.instant_notice = true  # здесь проверяются лесенки и места, а не то, как быстро замечают


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	LoopManager.booted = false


func _ravine_setup() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4


func _put(code: String, cell: Vector2i, dir: int, awake: int = 1) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = awake


func _all_gone() -> void:
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()


# --- К1: взгляд в бою не по курсору -------------------------------------------

func test_k1_cursor_does_not_change_the_combat_fingerprint() -> void:
	_ravine_setup()
	Combat.start(COMBAT)
	var fp1: String = Combat.fingerprint()
	_ravine_setup()
	World.submit("look:1")  # курсор в другой стороне перед боем
	World.step()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	Combat.start(COMBAT)
	assert_eq(Combat.fingerprint(), fp1, "в начале боя взгляд — по последнему шагу, не по курсору")
	var dir: int = WorldState.noah_dir
	World.submit("look:%d" % ((dir + 4) % 8))
	World.step()
	assert_eq(posmod(WorldState.noah_dir - dir + 4, 8) - 4, -2, "назад голова не повернётся: только на 90°")
	assert_eq(WorldState.noah_heading, dir, "тело не повернулось")
	assert_true(Combat.is_noah_turn(), "поворот головы — без траты хода")
	World.submit("look:%d" % ((dir + 1) % 8))
	World.step()
	assert_eq(WorldState.noah_dir, (dir + 1) % 8, "в пределах шеи — куда смотрит курсор")


func test_k1_turning_in_combat_goes_through_the_rules() -> void:
	Head.life = 3
	_all_gone()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_heading = 0
	var g: Dictionary = {"id": "g", "name": "g", "kind": "goblin", "cell": [10, 18], "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [g],
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	var me := CombatGrid.noah()
	WorldState.combat.units.g.x = me.x + 1
	(WorldState.combat["units"]["g"]["seen"] as Dictionary)["noah"] = [me.x, me.y]
	var deaths: int = Head.deaths.size()
	World.submit("cface:4")  # спиной к гоблину
	World.step()
	assert_eq(Head.deaths.size(), deaths + 1, "повернулся спиной к держащему — удар в спину, две раны, смерть")
	assert_eq(str(Head.deaths[-1]["cause"]), "goblin_blade")


## Ревью избыточности B9: за поворот головы удара вне очереди нет; в конце хода взгляд — к телу.
func test_b9_looking_away_from_a_holder_is_not_punished() -> void:
	Head.life = 3
	_all_gone()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_heading = 0
	var g: Dictionary = {"id": "g", "name": "g", "kind": "goblin", "cell": [10, 18], "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [g],
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	var me := CombatGrid.noah()
	WorldState.combat.units.g.x = me.x + 1
	(WorldState.combat["units"]["g"]["seen"] as Dictionary)["noah"] = [me.x, me.y]
	var deaths: int = Head.deaths.size()
	World.submit("look:4")  # голова от гоблина — сколько позволяет шея
	World.step()
	assert_ne(WorldState.noah_dir, 0, "голова повернулась")
	assert_eq(WorldState.noah_heading, 0, "тело — нет")
	assert_eq(Head.deaths.size(), deaths, "за взгляд удара нет")
	assert_eq(int(WorldState.noah_wounds), 0)
	World.submit("cend")
	World.step()
	assert_eq(WorldState.noah_dir, WorldState.noah_heading, "в конце хода взгляд вернулся к телу")


# --- К2, К3: сон ---------------------------------------------------------------

func test_k2_mouse_does_not_wake_noah() -> void:
	Body.lie_down()
	World.submit("look:%d" % ((WorldState.noah_dir + 3) % 8))
	World.step()
	assert_true(Body.asleep(), "движение мыши не будит")
	World.submit("sneak:on")
	World.step()
	assert_true(Body.asleep(), "Ctrl не будит")


func test_k3_sleeping_noah_does_not_overhear() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	WorldState.noah_sleep = "collapse"
	Perception.overhear(Timeline.events["yon_gossip_d1"]["lines"])
	assert_false(Head.facts.has("sivy_drinks_evenings"))


# --- К10: слежка держит дистанцию ------------------------------------------

func test_k10_follow_keeps_its_distance() -> void:
	_all_gone()
	WorldState.noah_x = 10
	WorldState.noah_y = 18
	_put("yon", Vector2i(16, 18), 4)
	WorldState.follow = "yon"
	TestKit.steps(Clock.STEPS_PER_MINUTE * 2)
	assert_gte(Rules.dist(WorldState.noah_cell(), WorldState.person_cell("yon")), Actions.FOLLOW_DISTANCE)


# --- К13: смерть и конец арки в одном шаге -----------------------------------

func test_k13_death_and_arc_end_in_one_step_first_wins() -> void:
	var chronicle: int = Head.chronicle.size()
	LoopManager.die("debug")
	LoopManager.arc_end("averted")
	World.step()
	assert_eq(Head.chronicle.size(), chronicle, "умер раньше — исход не закреплён")
	assert_eq(WorldState.arc_outcome, "")


# --- К15: шумы шага не переживают откат ---------------------------------------

func test_k15_step_noises_cleared_on_restore() -> void:
	Perception.make_noise(WorldState.noah_cell(), 5)
	WorldState.restore(Snapshots.for_point(ArcData.first_point_id()))
	assert_eq(WorldState.noises.size(), 0)  # шумы — часть мира (аудит 11.12, Д2): откат их забирает


# --- К17, К18: выбывшие и спящие ------------------------------------------------

func test_k17_lie_not_exposed_by_a_corpse() -> void:
	_all_gone()
	_put("sivy", Vector2i(10, 18), 0)
	_put("yon", Vector2i(11, 18), 0)
	WorldState.npcs["yon"]["out"] = "dead"
	WorldState.lies = [["sivy", "yon", "horst_temper", WorldState.step, 0]]
	TestKit.steps(Dialogues.LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE + 2)
	assert_eq(int(WorldState.lies[0][4]) >= 0, true, "у мёртвого ложь не вскрывается")


## Один разговор двух людей — одно разоблачение, сколько бы Ной на того человека ни валил (#487).
func test_lies_to_one_man_are_exposed_once() -> void:
	_all_gone()
	_put("sivy", Vector2i(10, 18), 0)
	_put("yon", Vector2i(11, 18), 0)
	var s: int = WorldState.step
	WorldState.lies = [["sivy", "yon", "horst_temper", s, 0], ["sivy", "yon", "yon_sends_wine", s, 3]]
	var before: int = WorldState.witchcraft
	TestKit.steps(Dialogues.LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE + 8)
	assert_eq(WorldState.witchcraft, before + 1, "разоблачение одно")
	assert_eq(int(WorldState.lies[0][4]), -1)
	assert_eq(int(WorldState.lies[1][4]), -1)
	assert_false(Dialogues._same_lie("sivy", "yon", "horst_temper"), "вскрытую можно повторить — себе дороже")


func test_k18_gone_people_are_not_in_the_world() -> void:
	_all_gone()
	WorldState.noah_x = 10
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	_put("laska", Vector2i(12, 18), 4)
	WorldState.npcs["laska"]["out"] = "abducted"
	assert_false(Perception.can_see("noah", "laska"))
	assert_false(World.check("near:laska,noah"))
	WorldState.npcs["laska"]["out"] = "dead"
	assert_true(Perception.can_see("noah", "laska"), "тело видно")
	assert_false(World.check("near:laska,noah"), "но рядом её уже нет")


# --- К25, К29, К32 ------------------------------------------------------------

func test_k25_an_action_brings_noah_out_of_hiding() -> void:
	Head.life = 4
	WorldState.hidden = true
	for a: Dictionary in Actions.available():
		if not str(a["id"]).begins_with("b:"):
			Actions.start(str(a["id"]), WorldState.step)
			assert_false(WorldState.hidden)
			return
	pass_test("рядом нет действий из данных — проверять нечего")


func test_k29_paths_are_shortest_with_free_diagonals() -> void:
	# Сверка с поиском в ширину (каждый шаг стоит одинаково, углы занятых клеток не срезаются).
	var from: Vector2i = WorldState.noah_cell()
	var dist: Dictionary = {from: 0}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in WorldState.DIRS:
			var n: Vector2i = c + d
			if dist.has(n) or not Grid.is_walkable(n):
				continue
			if d.x != 0 and d.y != 0 and (not Grid.is_walkable(c + Vector2i(d.x, 0)) or not Grid.is_walkable(c + Vector2i(0, d.y))):
				continue
			dist[n] = int(dist[c]) + 1
			queue.append(n)
	var checked: int = 0
	for k: int in range(0, queue.size(), 7):
		var to: Vector2i = queue[k]
		assert_eq(Grid.astar.get_id_path(from, to).size() - 1, int(dist[to]), "путь до %s кратчайший" % to)
		checked += 1
	assert_gt(checked, 50)

func test_k32_noah_is_not_a_target_for_kill_or_brawl() -> void:
	for e: String in ["kill:noah", "spite:noah", "closeness:noah", "grudge:noah", "start_brawl:noah,sivy", "start_brawl:sivy,sivy"]:
		var errors: Array[String] = []
		Rules.compile_effects([e], "тест", errors)
		assert_eq(errors.size(), 1, e)


# --- К9: пассивный Ной в бою не вешает прогон --------------------------------

func test_k9_passive_noah_skips_combat_turns() -> void:
	_ravine_setup()
	RunState.building = true
	Combat.start(COMBAT)
	var s: int = WorldState.step
	for i: int in range(200):
		World.step()
	RunState.building = false
	assert_gt(WorldState.step, s, "время идёт: пассивный Ной сам заканчивает ход")


# --- К6: после поимки Ноя выгоняют, управление не отбирают ----------------------

func _caught_in_captain_tent(errand_at: int) -> void:
	_all_gone()
	WorldState.step = errand_at
	World.step()  # поручение этого часа началось
	WorldState.noah_x = 26
	WorldState.noah_y = 9
	WorldState.noah_dir = 0
	WorldState.path.clear()


func test_k6_caught_noah_is_thrown_out_and_keeps_control() -> void:
	_caught_in_captain_tent(Clock.time_to_step(2, 7, 0))  # утро: вода с брода, шатёр капитана не пропуск
	_put("yon", Vector2i(27, 9), 4)
	assert_ne(Perception.access_at(WorldState.noah_cell()), "allowed")
	World.step()
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 1, "поймал")
	assert_eq(Perception.access_at(WorldState.noah_cell()), "allowed", "выгнали туда, где можно")
	assert_eq(WorldState.noah_wounds, 0, "первый раз — подзатыльник, без раны")
	var at: Vector2i = WorldState.noah_cell()
	var to: Vector2i = at
	for d: Vector2i in WorldState.DIRS:
		if to == at and Grid.is_walkable(at + d) and Perception.access_at(at + d) == "allowed":
			to = at + d
	World.submit("move:%d,%d" % [to.x, to.y])
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_ne(WorldState.noah_cell(), at, "сразу слушается приказов")


func test_k6_horst_flogs_at_once_and_the_next_catch_is_the_noose() -> void:
	_caught_in_captain_tent(Clock.time_to_step(2, 7, 0))
	_put("horst", Vector2i(27, 9), 4)
	World.step()
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "публичная порка — рана")
	assert_true(Catches.is_outcast(), "после порки Ной изгой")
	assert_false(LoopManager.has_pending_death(), "порка не убивает здорового")
	var deaths: int = Head.deaths.size()
	WorldState.noah_x = 26
	WorldState.noah_y = 9
	WorldState.path.clear()
	WorldState.npcs["horst"]["out"] = "fled"
	_put("yon", Vector2i(27, 9), 4)
	TestKit.steps(Clock.STEPS_PER_MINUTE * 2)
	assert_eq(Head.deaths.size(), deaths + 1, "изгоя поймали снова — петля")
	assert_eq(str(Head.deaths[-1]["cause"]), "hanged")


# --- бой: К8, К12, К14, К33, Г4 ----------------------------------------------

func _merc_fight(debt: int) -> String:
	_all_gone()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_heading = 0
	_put("sivy", Vector2i(10, 19), 0)
	WorldState.set_npc_state("sivy", "debt", debt)
	# Ной должен Сивому, срок не вышел (ревью наград R5: бережёт только кредитор, пока срок не вышел).
	WorldState.npcs["sivy"]["debt_until"] = WorldState.step + 1000 if debt > 0 else 0
	var g: Dictionary = {"id": "g", "name": "g", "kind": "goblin", "cell": [12, 18], "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [g],
			"ours": ["sivy"] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return Combat.fingerprint()


func test_k8_debt_is_part_of_the_combat_position() -> void:
	var fp0: String = _merc_fight(0)
	after_each()
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	var fp1: String = _merc_fight(1)
	assert_ne(fp0, fp1, "долг меняет план — меняет и отпечаток")


func test_k14_stage_matters_only_with_superstitious_fighters() -> void:
	_ravine_setup()
	Combat.start(COMBAT)
	var fp: String = Combat.fingerprint()
	Head.stress = 4
	assert_eq(Combat.fingerprint(), fp, "в овраге нет суеверных — стадия не стирает память боя")


func test_k12_knives_left_on_the_field_can_be_picked_up_after() -> void:
	_ravine_setup()
	Combat.start(COMBAT)
	var at := CombatGrid.from_world(Vector2i(4, 36))
	(WorldState.combat["knives"] as Array).append([at.x, at.y])
	Combat._end(WorldState.combat, "win")
	var found: bool = false
	for g: Variant in WorldState.ground:
		if int((g as Array)[0]) == 4 and int((g as Array)[1]) == 36 and str((g as Array)[2]) == "knife":
			found = true
	assert_true(found, "нож лежит в мире")
	var k: int = int(WorldState.items["knives"])
	WorldState.noah_x = 4
	WorldState.noah_y = 36
	World.submit("action:b:pick:knife")
	World.step()
	assert_eq(int(WorldState.items["knives"]), k + 1, "подобрал — снова на перевязи")


func test_g4_a_death_nearby_turns_idle_goblins() -> void:
	_ravine_setup()
	Combat.start(COMBAT)
	var c: Dictionary = WorldState.combat
	var dir_before: int = int(c["units"]["g_cutter"]["dir"])
	CombatStrikes._wound(c, "g_archer", 3, "")
	assert_ne(int(c["units"]["g_cutter"]["dir"]), dir_before, "сосед упал — обернулся")
	assert_false(FallenState.of().bodies.is_empty())
	if not FallenState.of().bodies.is_empty():
		var fallen: Dictionary = FallenState.of().bodies.back()
		assert_eq(fallen["uid"], "g_archer")
		assert_eq(fallen["impact_side"], 0, "неизвестный источник удара")


func test_combat_start_drops_the_load() -> void:
	_ravine_setup()
	WorldState.items["hands"] = "bucket"
	Combat.start(COMBAT)
	assert_eq(str(WorldState.items["hands"]), "")
	var dropped: bool = false
	for g: Variant in WorldState.ground:
		if str((g as Array)[2]) == "bucket":
			dropped = true
	assert_true(dropped)


func test_heavy_load_slows_noah() -> void:
	WorldState.items["hands"] = "bucket"
	assert_eq(World.noah_steps_per_cell(), int(Grid.STEPS_PER_CELL["carry"]))
	WorldState.items["hands"] = "tray"
	WorldState.gait = "walk"
	assert_eq(World.noah_steps_per_cell(), int(Grid.STEPS_PER_CELL["walk"]))


# --- К26: вид бойца — из данных (kinds.json), не из кода ----------------------

func test_k26_kind_traits_come_from_data() -> void:
	_ravine_setup()
	Combat.start(COMBAT)
	var c: Dictionary = WorldState.combat
	var gob: String = ""
	for uid: Variant in c["units"]:
		if str((c["units"][uid] as Dictionary)["kind"]) == "goblin":
			gob = str(uid)
	assert_ne(gob, "")
	var traits: Array = (c["units"][gob] as Dictionary)["traits"]
	assert_true(traits.has("abductor") and traits.has("preys_on_weak"), "черты вида из kinds.json")


func test_k26_unknown_kind_is_a_data_error() -> void:
	var data: Dictionary = ArcData.combats()
	(data[COMBAT]["units"][0] as Dictionary)["kind"] = "gobiln"
	ArcData._cache["__combats"] = data
	var errors: Array[String] = []
	Combat.load_arc(errors)
	assert_true(", ".join(errors).contains("gobiln"), str(errors))


# --- К23: опечатки в данных — ошибки загрузки ---------------------------------

func test_k23_unknown_event_key_is_an_error() -> void:
	var data: Dictionary = ArcData.load_json("events.json")
	(data["events"][0] as Dictionary)["thn"] = ["set:massacre"]
	ArcData.overlay["events.json"] = data
	var errors: Array[String] = []
	Timeline.load_arc(errors)
	assert_true(", ".join(errors).contains("thn"), str(errors))


func test_k23_every_fact_can_be_learned() -> void:
	# Факт узнаётся, если его даёт хоть что-то: learn: в событиях, строка с fact, разговор,
	# выводы, взгляд на объект. Ищем код факта в данных вне facts.json.
	var text: String = ""
	for f: String in ["events.json", "actions.json", "deductions.json", "objects.json", "zones.json", "errands.json"]:
		text += FileAccess.get_file_as_string(ArcData.dir() + f)
	var dd: DirAccess = DirAccess.open(ArcData.dir() + "dialogues")
	for f: String in dd.get_files():
		text += FileAccess.get_file_as_string(ArcData.dir() + "dialogues/" + f)
	for f: Variant in ArcData.facts():
		var id: String = str((f as Dictionary)["id"])
		if str((f as Dictionary).get("wounds_of", "")) != "":
			continue  # узнаётся по ранам тела («Травы и раны» 3)
		assert_true(text.contains("\"" + id + "\"") or text.contains(":" + id + "\"") or text.contains(":" + id + ","),
				"факт «%s» нельзя узнать" % id)


# --- К5: действий больше пяти — видны пять, выполнить можно любое (повтор пути, бот) --------------

func test_k5_more_than_five_actions_all_work() -> void:
	var cell: Vector2i = Vector2i(WorldState.noah_x, WorldState.noah_y)
	for item: String in ["stone", "note", "coins", "oil", "file", "lantern"]:
		WorldState.ground.append([cell.x, cell.y, item])
	var all: Array[Dictionary] = Actions.available_all()
	assert_gt(all.size(), Actions.MAX_BUTTONS)
	assert_eq(Actions.available(), all.slice(0, Actions.MAX_BUTTONS), "на экране — первые пять")
	var last: String = str(all[-1]["id"])
	World.submit("action:" + last)
	World.step()
	if last.begins_with("b:pick:"):
		assert_true(WorldState.has_item(last.trim_prefix("b:pick:")), "шестое действие выполнилось")


# --- К16: сохранение не на каждый вызов, пока время стоит ----------------------

func test_k16_dialogue_requests_a_save_and_no_resave_while_time_stands() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	if not Grid.is_walkable(WorldState.noah_cell()):
		WorldState.noah_x = yon.x - 1
	var no_entries: Array[Dictionary] = []
	Schedules.entries["yon"] = no_entries
	LoopManager.booted = true
	World.submit("talk:yon")
	World.step()
	assert_true(Dialogues.is_open())
	assert_false(LoopManager.save_requested, "открытие разговора записано в конце шага")
	LoopManager.last_autosave_step = WorldState.step
	var before: int = WorldState.step
	World.apply_queued()
	assert_eq(LoopManager.last_autosave_step, before)
	assert_false(LoopManager.save_requested)


# --- К36: повторяемое реактивное событие ---------------------------------------

func test_k36_repeatable_reactive_event_fires_on_each_rise() -> void:
	var data: Dictionary = ArcData.load_json("events.json")
	(data["events"] as Array).append({"id": "test_repeat", "when": ["flag:coins_planted"],
			"then": ["count:camp_suspicion+1"], "once_per_loop": false})
	ArcData.overlay["events.json"] = data
	var errors: Array[String] = []
	Timeline.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	var base: int = int(WorldState.counters.get("camp_suspicion", 0))
	WorldState.flags["coins_planted"] = true
	TestKit.steps(3)
	assert_eq(int(WorldState.counters["camp_suspicion"]), base + 1, "сработало один раз, пока условие верно")
	WorldState.flags["coins_planted"] = false
	TestKit.steps(2)
	WorldState.flags["coins_planted"] = true
	TestKit.steps(2)
	assert_eq(int(WorldState.counters["camp_suspicion"]), base + 2, "снова стало верно — снова сработало")


# --- К28: снимки собираются при любом сочетании вариантов ----------------------

func test_k28_every_variant_combination_builds() -> void:
	TestKit.two_variants()
	var vars: Dictionary = ArcData.variants()
	var combos: Array[Dictionary] = [{}]
	for n: Variant in vars:
		var next: Array[Dictionary] = []
		for c: Dictionary in combos:
			for o: Variant in (vars[n] as Dictionary)["options"]:
				var d: Dictionary = c.duplicate()
				d[str(n)] = str(o)
				next.append(d)
		combos = next
	var built: int = 0
	var defaults: int = 0
	for chosen: Dictionary in combos:
		if Variants.is_default(chosen):
			defaults += 1  # снимки из данных (и переменные с общими снимками)
			continue
		var result: Dictionary = SnapshotBuilder.build_preserving(chosen)
		assert_eq(result["errors"], [], "варианты %s" % chosen)
		for p: Dictionary in ArcData.return_points():
			assert_true((result["snapshots"] as Dictionary).has(p["id"]), "%s: снимок %s" % [chosen, p["id"]])
		built += 1
	assert_eq(built, combos.size() - defaults)
	assert_gt(built, 0)


# --- Г1: «Подождать до…» -------------------------------------------------------

func test_g1_wait_until_the_next_part_of_the_day() -> void:
	_all_gone()
	WorldState.errand = {}
	WorldState.step = Clock.time_to_step(1, 12, 30)
	World.submit("wait")
	World.step()
	assert_eq(WorldState.wait_until, Clock.time_to_step(1, 17, 0))
	TestKit.steps(Clock.time_to_step(1, 17, 0) - WorldState.step + 2)
	assert_eq(WorldState.wait_until, -1, "дождался — ожидание кончилось само")


func test_g1_wait_stops_on_noise_and_on_a_command() -> void:
	_all_gone()
	WorldState.errand = {}
	World.submit("wait")
	World.step()
	assert_gt(WorldState.wait_until, 0)
	Perception.make_noise(Vector2i(WorldState.noah_x + 2, WorldState.noah_y), 6)
	assert_eq(WorldState.wait_until, -1, "шум рядом будит")
	World.submit("wait")
	World.step()
	World.submit("move:%d,%d" % [WorldState.noah_x + 1, WorldState.noah_y])
	World.step()
	assert_eq(WorldState.wait_until, -1, "команда игрока прерывает")


func test_g1_next_day_part_boundaries() -> void:
	assert_eq(Clock.next_day_part_step(Clock.time_to_step(1, 23, 0)), Clock.time_to_step(2, 2, 0))
	assert_eq(Clock.next_day_part_step(Clock.time_to_step(2, 5, 0)), Clock.time_to_step(2, 11, 0))
	assert_eq(Clock.next_day_part_step(Clock.time_to_step(2, 4, 59)), Clock.time_to_step(2, 5, 0))
