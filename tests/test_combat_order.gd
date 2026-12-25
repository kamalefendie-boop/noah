extends GutTest
## Чужой ход (#647): то, что касается Ноя, — по одному; драка в стороне — рядом, но в верном порядке.
const Order = preload("res://scenes/combat_order.gd")

var _screen: SubViewport
var _arena: Node


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	Engine.time_scale = 1.0
	Combat.no_quiet = false
	TestKit.reset()


func _open() -> void:
	TestKit.reset(12345, true)
	_screen = SubViewport.new()
	_screen.size = Vector2i(640, 360)
	_screen.own_world_3d = true
	add_child(_screen)
	_arena = (load("res://scenes/arena/arena.tscn") as PackedScene).instantiate()
	_screen.add_child(_arena)
	await get_tree().process_frame


func _view() -> WorldView:
	return _arena.get("_view")


func _hit(who: String, target: String, killed: bool = false) -> Dictionary:
	return {"k": "hit", "who": who, "target": target, "killed": killed, "slow": target == Combat.NOAH}


func _step(who: String, x: int, slow: bool = false) -> Dictionary:
	return {"k": "step", "who": who, "cell": Vector2i(x, 0), "dir": 0, "slow": slow}


func _arrange(events: Array[Dictionary], from: Dictionary = {}, guards: Array[String] = []) -> Order:
	return Order.arrange(events, from, guards)


func _who(list: Array[Dictionary]) -> Array:
	return list.filter(func(e: Dictionary) -> bool: return e.k != "say").map(func(e: Dictionary) -> String: return e.who)


func test_data_is_whole() -> void:
	assert_eq(Order.check(), [] as Array[String])


func test_noahs_business_and_the_rest_part() -> void:
	var order: Order = _arrange([_hit("a", "b"), _step("g", 5, true), _hit("g", Combat.NOAH), _hit("w", "a")], {}, ["w"])
	assert_eq(_who(order.main), ["g", "g", "w"], "идёт к Ною, бьёт его, прикрывает его")
	assert_eq(_who(order.aside), ["a"])
	assert_eq(order.main[2].after, [0], "кто бьёт того же бойца — ждёт")


## Удар по другому в ходе того, кто шёл к Ною, — драка в стороне.
func test_blow_at_another_is_aside() -> void:
	var stray: Dictionary = _hit("g", "a")
	stray.slow = true
	var order: Order = _arrange([_step("g", 5, true), stray, _hit("h", Combat.NOAH)])
	assert_eq(_who(order.main), ["g", "h"])
	assert_eq(_who(order.aside), ["g"])


## Подошёл и ударил Ноя — подход виден так же, как удар, даже если ход начинался не ради Ноя.
func test_steps_to_noah_come_with_the_blow() -> void:
	var order: Order = _arrange([_step("g", 5), _step("g", 6), _hit("g", Combat.NOAH), _step("g", 7)])
	assert_eq(order.main.size(), 3)
	assert_eq(order.aside.size(), 1)


func test_fights_apart_do_not_wait_for_each_other() -> void:
	var order: Order = _arrange([_hit("a", "b"), _hit("c", "d"), _hit("b", "a"), _hit(Combat.NOAH, "x")])
	assert_eq(order.aside[0].after, [])
	assert_eq(order.aside[1].after, [])
	assert_eq(order.aside[2].after, [0], "ответный удар — после удара")


func test_cell_must_be_free_first() -> void:
	var order: Order = _arrange([_step("a", 2), _step("b", 1), _hit("c", "a", true), _step("d", 2), _hit("g", Combat.NOAH)],
			{"a": [1, 0, 0], "b": [0, 0, 0], "d": [3, 0, 0]})
	assert_eq(order.aside[1].after, [0], "место a освободилось")
	assert_eq(order.aside[3].after, [2], "на место убитого")


## Без Ноя в показе на главной дорожке самая длинная цепочка, остальное рядом.
func test_without_noah_the_longest_chain_leads() -> void:
	var order: Order = _arrange([_step("c", 9), _hit("a", "b"), _hit("b", "a"), _step("d", 5)])
	assert_eq(_who(order.main), ["a", "b"])
	assert_eq(_who(order.aside), ["c", "d"])


func test_words_stay_with_their_blow() -> void:
	var order: Order = _arrange([{"k": "say", "who": "", "text": "0"}, _hit("a", "b"), {"k": "say", "who": "b", "text": "1"},
			_hit("g", Combat.NOAH), {"k": "say", "who": "", "text": "2"}])
	assert_eq(order.main.map(func(e: Dictionary) -> String: return str(e.get("text", e.k))), ["0", "hit", "2"])
	assert_eq((order.aside[0].says as Array).map(func(e: Dictionary) -> String: return e.text), ["1"])


## Нож Ноя из засады рассекает показ: до броска кончается всё прежнее, после — остальное.
func test_ambush_knife_divides_the_show() -> void:
	var order: Order = _arrange([_step("a", 1), _step("b", 5), {"k": "knife", "who": Combat.NOAH, "slow": false}, _step("c", 7)])
	assert_eq((order.main[0].after as Array).size(), 2)
	assert_eq(order.aside[2].after, [2])


## Бой десяти: каждый кадр не больше одного дела, которое касается Ноя, никто не занят дважды сразу,
## показано всё, строки не потеряны, а целиком показ короче, чем то же самое по одному.
func test_big_fight_shows_noah_one_by_one_and_the_rest_together() -> void:
	await _open()
	_arena.call("play", "ford")
	var view: WorldView = _view()
	var told: Array[String] = []
	view.said.connect(func(text: String, _who_says: String, _word: String) -> void: told.append(text))
	var together: int = 0
	var saw: int = 0
	for pack: int in range(3):
		await get_tree().process_frame
		var serial: int = Combat.show_serial
		_face_nearest()
		WorldState.noah_wounds = 0
		World.submit("cend")
		for i: int in range(200):
			if Combat.show_serial != serial:
				break
			World.step()
		if view._play_serial != Combat.show_serial:
			view._start_play()
		var events: Array[Dictionary] = Combat.show_events.filter(func(e: Dictionary) -> bool: return e.k != "say")
		var lines: Array = Combat.show_events.filter(func(e: Dictionary) -> bool: return e.k == "say").map(
				func(e: Dictionary) -> String: return e.text)
		told.clear()
		serial = view._play_serial
		for frame: int in range(3000):
			if not view.is_playing() or view._play_serial != serial:
				break
			view._advance_play(1.0 / 60.0)
			var lanes: Array[WorldView.Motion] = ([view.motion] as Array[WorldView.Motion]) + view._lanes
			var busy: Dictionary = {}
			for lane: WorldView.Motion in lanes:
				if lane.event.is_empty():
					continue
				for uid: String in [str(lane.event.who), str(lane.event.get("target", ""))]:
					if uid != "":
						assert_false(busy.has(uid) and busy[uid] != lane, "боец %s занят дважды" % uid)
						busy[uid] = lane
				if lane != view.motion:
					assert_false(Order.near(lane.event), "дело Ноя — только на главной дорожке")
			together = maxi(together, lanes.size())
		assert_false(view.is_playing(), "показ доигран")
		assert_eq(view._shown_events.size(), events.size(), "показано всё")
		saw += events.size()
		lines.sort()
		told.sort()
		assert_eq(told, lines, "строки боя")
		if Combat.is_grab():
			World.submit("cgrab:center")
		for i: int in range(200):
			if Combat.is_noah_turn():
				break
			World.step()
		if not Combat.is_noah_turn():
			break
	assert_gt(saw, 15)
	assert_gt(together, 2, "драка в стороне идёт разом")


func _face_nearest() -> void:
	var best: Vector2i = Vector2i(9999, 9999)
	for uid: String in Combat.unit_ids(WorldState.combat):
		var at: Vector2i = Combat.pos(WorldState.combat, uid)
		if Combat.active(WorldState.combat, uid) and Combat.opponents(WorldState.combat, Combat.NOAH, uid) \
				and Rules.dist(at, CombatGrid.noah()) < Rules.dist(best, CombatGrid.noah()):
			best = at
	if best.x < 9999:
		World.submit("look:%d" % Rules.dir_towards(CombatGrid.noah(), best))


## Записи боя не тронуты: показ раскладывает копии.
func test_order_does_not_touch_the_record() -> void:
	var events: Array[Dictionary] = [_hit("a", "b"), _step("b", 3)]
	var before: String = JSON.stringify(events)
	_arrange(events)
	assert_eq(JSON.stringify(events), before)
