extends GutTest
## Второй аудит 23.12.2026 (#573): встречные расходятся, закрытый проход, сохранения, сон, экран.

var _far: Array[Vector2i] = []
var _scene: Node


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	_scene = null
	Settings.precise_key = "E"
	Clock.running = false
	LoopManager.booted = false
	TestKit.reset()


# --- проход -------------------------------------------------------------------

## Все, кроме одного бодрого, — на дальнем краю карты. Возвращает его код.
func _alone() -> String:
	if _far.is_empty():
		for x: int in range(0, 40):
			for y: int in range(0, 60):
				if Grid.is_walkable(Vector2i(x, y)):
					_far.append(Vector2i(x, y))
	var who: String = ""
	var used: int = 0
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if who == "" and int((n["states"] as Dictionary)["awake"]) == 1 and str(n["out"]) == "":
			who = code
			continue
		_stand(code, _far[used], "idle", 9000)
		used += 1
	return who


func _stand(code: String, at: Vector2i, activity: String, steps: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["x"] = at.x
	n["y"] = at.y
	n["path"] = []
	n["goto"] = [at.x, at.y, WorldState.step + steps]
	n["entry"] = -2
	n["activity"] = activity


func _send(code: String, from: Vector2i, to: Vector2i) -> void:
	_stand(code, from, "walk", 5000)
	WorldState.npcs[code]["goto"] = [to.x, to.y, WorldState.step + 5000]
	WorldState.npcs[code]["entry"] = -3


func _noah_at(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path.clear()


## Пары клеток лагеря, между которыми от 12 до 40 шагов.
func _trips(count: int) -> Array[Array]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var out: Array[Array] = []
	while out.size() < count:
		var a: Vector2i = Vector2i(rng.randi_range(55, 99), rng.randi_range(75, 109))
		var b: Vector2i = Vector2i(rng.randi_range(55, 99), rng.randi_range(75, 109))
		if not Grid.is_walkable(a) or not Grid.is_walkable(b):
			continue
		var way: int = Grid.astar.get_id_path(a, b).size()
		if way >= 12 and way <= 40:
			out.append([a, b, way])
	return out


## Навстречу друг другу по одной дороге: раньше каждый двадцатый раз не расходились никогда.
func test_noah_and_a_person_pass_each_other_head_on() -> void:
	var base: Dictionary = WorldState.snapshot()
	var worst: int = 0
	var i: int = 0
	for trip: Array in _trips(120):
		WorldState.restore(base.duplicate(true))
		var who: String = _alone()
		_noah_at(trip[0])
		WorldState.sneak = i % 3 == 2
		_send(who, trip[1], trip[0])
		World.submit("move:%d,%d%s" % [trip[1].x, trip[1].y, ",run" if i % 3 == 1 else ""])
		var steps: int = 0
		while steps < 800:
			World.step()
			steps += 1
			if WorldState.path.is_empty():
				break
		worst = maxi(worst, steps - (int(trip[2]) - 1) * [4, 2, 8][i % 3])
		i += 1
	assert_lt(worst, 100, "самая долгая заминка — не больше десяти секунд")


func test_two_people_pass_each_other_head_on() -> void:
	var base: Dictionary = WorldState.snapshot()
	var worst: int = 0
	for trip: Array in _trips(120):
		WorldState.restore(base.duplicate(true))
		var who: String = _alone()
		var two: String = ""
		for code: String in ArcData.npc_codes():
			if code != who and int((WorldState.npcs[code]["states"] as Dictionary)["awake"]) == 1:
				two = code
				break
		_noah_at(_far[60])
		_send(who, trip[1], trip[0])
		_send(two, trip[0], trip[1])
		var steps: int = 0
		while steps < 800:
			World.step()
			steps += 1
			if (WorldState.npcs[who]["path"] as Array).is_empty() and (WorldState.npcs[two]["path"] as Array).is_empty():
				break
		worst = maxi(worst, steps - (int(trip[2]) - 1) * 4)
	assert_lt(worst, 100)


## Щелчок назад, пока Ной стоит за человеком: путь — от своей клетки, а не сквозь человека.
func test_noah_turns_back_at_once_while_waiting() -> void:
	var who: String = _alone()
	var here: Vector2i = Vector2i(70, 91)
	_noah_at(here)
	_stand(who, here + Vector2i.RIGHT, "cook", 5000)
	World.submit("move:%d,%d" % [here.x + 2, here.y])
	for i: int in 6:
		World.step()
	assert_eq(WorldState.noah_cell(), here, "ждёт")
	World.submit("move:%d,%d" % [here.x - 1, here.y])
	World.step()
	assert_false(WorldState.path.has(here + Vector2i.RIGHT))
	for i: int in 5:
		World.step()
	assert_eq(WorldState.noah_cell(), here + Vector2i.LEFT)


## Коридор в клетку шириной: от left вправо на length клеток, оба конца открыты в комнаты room×3.
func _corridor(length: int, room: int) -> Vector2i:
	var left: Vector2i = Vector2i(30, 20)
	for x: int in range(left.x - room - 1, left.x + length + room + 1):
		for y: int in range(left.y - 2, left.y + 3):
			var inside: bool = y == left.y and x >= left.x and x < left.x + length
			var hall: bool = absi(y - left.y) <= 1 and (x >= left.x - room and x < left.x or x >= left.x + length and x < left.x + length + room)
			Grid.astar.set_point_solid(Vector2i(x, y), not (inside or hall))
	return left


## Левый конец ровного места: три ряда по length клеток.
func _open_strip(length: int) -> Vector2i:
	for y: int in range(75, 110):
		for x: int in range(55, 95):
			var free: bool = Perception.line_clear(Vector2i(x, y), Vector2i(x + length, y))
			for dx: int in range(-1, length + 1):
				for dy: int in [-1, 0, 1]:
					free = free and Grid.is_walkable(Vector2i(x + dx, y + dy))
			if free:
				return Vector2i(x, y)
	return Vector2i.ZERO


## Слежка прокладывает путь каждую минуту: ожидание не начинается заново, и обход Ной не бросает.
func test_follower_goes_around_a_person_in_the_way() -> void:
	var who: String = _alone()
	var other: String = ""
	for code: String in ArcData.npc_codes():
		if code != who:
			other = code
			break
	var here: Vector2i = _open_strip(7)
	assert_ne(here, Vector2i.ZERO)
	_noah_at(here)
	_stand(who, here + Vector2i.RIGHT, "cook", 5000)
	_stand(other, here + Vector2i(6, 0), "cook", 5000)
	WorldState.follow = other
	for i: int in 80:
		World.step()
	assert_eq(WorldState.follow, other, "не потерял")
	assert_lte(Grid.metres(WorldState.noah_cell(), WorldState.person_cell(other)), Actions.FOLLOW_DISTANCE)


func _walk_noah(to: Vector2i, steps: int) -> void:
	World.submit("move:%d,%d" % [to.x, to.y])
	for i: int in steps:
		World.step()


func test_idle_person_steps_out_of_the_only_way() -> void:
	var who: String = _alone()
	var left: Vector2i = _corridor(3, 20)
	_noah_at(left + Vector2i.LEFT)
	_stand(who, left + Vector2i(1, 0), "idle", 5000)
	watch_signals(Head)
	_walk_noah(left + Vector2i(6, 0), 80)
	assert_eq(WorldState.noah_cell(), left + Vector2i(6, 0), "прошёл")
	assert_signal_not_emitted(Head, "noah_thought")
	Grid.build()


## Навстречу в проходе на одного: протискиваются за пару секунд, а не ждут, пока Ноя отодвинут.
func test_they_squeeze_past_in_a_narrow_way() -> void:
	var who: String = _alone()
	var left: Vector2i = _corridor(19, 8)
	_noah_at(left)
	_send(who, left + Vector2i(18, 0), left + Vector2i(-4, 0))
	watch_signals(Perception)
	_walk_noah(left + Vector2i(22, 0), 110)
	assert_eq(WorldState.noah_cell(), left + Vector2i(22, 0))
	assert_eq(WorldState.person_cell(who), left + Vector2i(-4, 0))
	assert_signal_not_emitted(Perception, "overheard")
	Grid.build()


func test_busy_person_stops_noah_with_a_thought() -> void:
	var who: String = _alone()
	var left: Vector2i = _corridor(3, 20)
	_noah_at(left + Vector2i.LEFT)
	_stand(who, left + Vector2i(1, 0), "cook", 5000)
	watch_signals(Head)
	_walk_noah(left + Vector2i(6, 0), 80)
	assert_true(WorldState.path.is_empty(), "не стоит с путём без конца")
	assert_eq(WorldState.person_cell(who), left + Vector2i(1, 0), "занятый на месте")
	assert_signal_emitted_with_parameters(Head, "noah_thought", ["blocked", str(ArcData.load_json(Occupancy.FILE)["blocked_thought"])])
	assert_signal_emit_count(Head, "noah_thought", 1)
	Grid.build()


## Без этого прохода Ною не выбраться: выпускает и занятый.
func test_noah_is_never_locked_in() -> void:
	var who: String = _alone()
	var left: Vector2i = _corridor(3, 3)
	_noah_at(left + Vector2i(-2, 0))
	_stand(who, left + Vector2i(1, 0), "cook", 5000)
	_walk_noah(left + Vector2i(4, 0), 120)
	assert_eq(WorldState.noah_cell(), left + Vector2i(4, 0))
	Grid.build()


## Обход есть, хотя цель далеко закрывает идущий.
func test_far_walker_does_not_cancel_the_way_around() -> void:
	var who: String = _alone()
	var other: String = ""
	for code: String in ArcData.npc_codes():
		if code != who:
			other = code
			break
	var left: Vector2i = _corridor(3, 20)
	_noah_at(left + Vector2i(-8, 0))
	_stand(who, left + Vector2i(-7, 0), "cook", 5000)
	_send(other, left + Vector2i(1, 0), left + Vector2i(12, 0))
	World.step()
	assert_false((WorldState.npcs[other]["path"] as Array).is_empty(), "идёт по коридору")
	assert_gt(Occupancy.detour(WorldState.noah_cell(), left + Vector2i(6, 0), Occupancy.NOAH).size(), 0)
	_walk_noah(left + Vector2i(6, 0), 120)
	assert_eq(WorldState.noah_cell(), left + Vector2i(6, 0))
	Grid.build()


# --- кнопки, сохранения, сон ----------------------------------------------------

func test_same_things_on_a_cell_are_one_button() -> void:
	var here: Vector2i = WorldState.noah_cell()
	for i: int in 6:
		WorldState.ground.append([here.x, here.y, "stone"])
	var ids: Array[String] = []
	for a: Dictionary in Actions.available_all():
		ids.append(str(a["id"]))
	assert_eq(ids.count("b:pick:stone"), 1)


func test_waiting_scene_keeps_its_deadline_after_load() -> void:
	DramaState.of().drama = {"cycle": 0, "notice": 0, "plan": [[500, "tpl:x:0"]], "held": [], "done": [],
			"inst": {"tpl:x:0": {"t": "x", "cast": {"a": "b"}, "until": 960}}}
	var before: String = WorldState.fingerprint()
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	assert_eq(WorldState.fingerprint(), before)


func test_death_remembers_what_noah_was_caught_for() -> void:
	var zone: String = ""
	for z: Variant in ArcData.zones():
		if str((ArcData.zones()[z] as Dictionary).get("label", "")) != "":
			zone = str(z)
			break
	Head.deaths.append({"cause": "x", "step": 100, "x": 1, "y": 1, "from": "", "to": "", "new": false, "arc": Head.arc,
			"chain": [["caught", ArcData.npc_codes()[0], "zone:" + zone]]})
	var before: String = DeathChain.words(Head.deaths.back())
	Head.from_dict(JSON.parse_string(JSON.stringify(Head.to_dict())))
	assert_eq(DeathChain.words(Head.deaths.back()), before)


func test_sleeper_hears_no_rumours() -> void:
	var who: String = ArcData.npc_codes()[0]
	var subject: String = Faces.subject_of(who)
	var mark: String = Faces.traits_of(subject)[0]
	Head.faces.erase(subject)
	WorldState.noah_sleep = "bed"
	watch_signals(Head)
	Faces.hear(subject, mark)
	assert_eq(Faces.level(subject, mark), 0)
	assert_signal_not_emitted(Head, "noah_thought")
	WorldState.noah_sleep = ""
	Faces.hear(subject, mark)
	assert_eq(Faces.level(subject, mark), Faces.HEARD)


## Событие со своей мыслью: спящий её не думает, бодрый — думает.
func test_sleeper_does_not_think_about_events() -> void:
	var id: String = ""
	for e: Variant in Timeline.events:
		var ev: Dictionary = Timeline.events[e]
		if str(ev.get("thought", "")) != "" and Rules.check(ev["if"]) and (ev["then"] as Array).is_empty():
			id = str(e)
			break
	if id == "":
		id = "audit_two"
		Timeline.events[id] = {"when": [] as Array[Dictionary], "if": [] as Array[Dictionary], "then": [] as Array[Dictionary],
				"else_if": [], "else": [] as Array[Dictionary], "lines": [], "label": "", "thought": "Проверка."}
	watch_signals(Head)
	WorldState.noah_sleep = "bed"
	Timeline.fire(id)
	assert_signal_not_emitted(Head, "noah_thought")
	WorldState.noah_sleep = ""
	Timeline.fire(id)
	assert_signal_emitted(Head, "noah_thought")


# --- экран ----------------------------------------------------------------------

func _open_scene() -> void:
	Settings.load_from(TestKit.SETTINGS)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	await wait_process_frames(4)
	Clock.running = false


func test_screen_fixes() -> void:
	await _open_scene()
	var view: WorldView = _scene.get("_view")
	var hud: Hud = _scene.get("_hud")
	# Новая реплика сразу на своём месте.
	var line: Label = _scene.get("_subtitle")
	var who: String = ""
	for code: String in ArcData.npc_codes():
		if Perception.present(code) and int((WorldState.npcs[code]["states"] as Dictionary)["awake"]) == 1:
			who = code
			break
	Perception.overhear([{"id": "audit_two", "who": who, "text": "Короткая.", "fact": ""}])
	_scene.call("_show_subtitle", "«Короткая.»", who)
	await get_tree().process_frame
	await get_tree().process_frame
	var first: Rect2 = line.get_rect()
	await wait_process_frames(3)
	assert_eq(line.get_rect(), first)
	# Клавиша на кнопке точного броска — та, что в настройках.
	Settings.precise_key = "T"
	hud._refresh_inventory()
	assert_eq(hud._precise_cap.text, "T")
	# Ждёт за человеком — стоит.
	var here: Vector2i = WorldState.noah_cell()
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(here + d) and Occupancy.holder(here + d) == "":
			_stand(who, here + d, "cook", 5000)
			WorldState.path = [here + d, here + d * 2] as Array[Vector2i]
			break
	WorldState.move_started_step = WorldState.step
	WorldState.next_cell_step = WorldState.step + 4
	view.figure.animate(0.1)
	assert_eq(str(view.figure._noah_anim.current_animation), str(NoahFigure.ANIM_IDLE))


func test_spoken_line_goes_below_the_top_plates() -> void:
	var plates: Array[Rect2] = [Rect2(12, 10, 306, 66), Rect2(960, 6, 160, 90)]
	assert_eq(Wayfinding.below_plates(Rect2(26, 26, 400, 54), plates).position, Vector2(26, 82))
	assert_eq(Wayfinding.below_plates(Rect2(700, 26, 300, 54), plates).position, Vector2(700, 102))
	assert_eq(Wayfinding.below_plates(Rect2(400, 26, 300, 54), plates).position, Vector2(400, 26))


func test_caption_goes_around_the_lines_over_the_buttons() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child_autofree(box)
	box.size = Vector2(560, 60)
	var words: Label = Label.new()
	words.text = "Запомнил: слова"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(words)
	box.add_child(Label.new())
	await wait_process_frames(2)
	var rects: Array[Rect2] = preload("res://scenes/figure_labels.gd").line_rects(box)
	assert_eq(rects.size(), 1, "пустая строка места не занимает")
	assert_lt(rects[0].size.x, 300.0, "по словам, а не по ширине узла")
	assert_almost_eq(rects[0].get_center().x, 280.0, 2.0)
