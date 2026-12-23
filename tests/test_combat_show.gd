extends GutTest
## Показ хода остальных (#536): новый раунд не обрывает его, ждать после него не надо, а в кадре — драка.

var _screen: SubViewport
var _arena: Node


func before_each() -> void:
	TestKit.reset(12345, true)
	_screen = SubViewport.new()
	_screen.size = Vector2i(1280, 720)
	_screen.own_world_3d = true
	add_child(_screen)
	_arena = (load("res://scenes/arena/arena.tscn") as PackedScene).instantiate()
	_screen.add_child(_arena)
	await get_tree().process_frame


func after_each() -> void:
	_screen.free()
	Engine.time_scale = 1.0
	Combat.no_quiet = false
	TestKit.reset()


func _view() -> WorldView:
	return _arena.get("_view")


## Ной только пропускает ходы; возвращает число оборванных событий показа.
func _watch(turns: int) -> Dictionary:
	var out: Dictionary = {"events": 0, "cut": 0, "idle": 0, "acting": 0}
	var serial: int = _view()._play_serial
	var idle: int = 0
	var done: int = 0
	var size: int = 0
	var last: int = 0
	for i: int in range(6000):
		var view: WorldView = _view()
		if view._play_serial != serial:
			out["cut"] = int(out["cut"]) + maxi(0, size - done)
			serial = view._play_serial
			out["events"] = int(out["events"]) + view._play.size()
			idle = 0
		done = view._play_i
		size = view._play.size()
		await get_tree().process_frame
		if not Combat.is_active():
			break
		if (_arena.get("_hud") as Hud).turn_strip.acting != "":
			out["acting"] = int(out["acting"]) + 1
		if not view.is_playing() and not Combat.is_noah_turn():
			idle += 1
			out["idle"] = maxi(int(out["idle"]), idle)
		if Combat.is_grab():
			World.submit("cgrab:center")
		elif Combat.is_noah_turn() and not view.is_playing():
			if int(WorldState.combat["turn"]) != last:
				last = int(WorldState.combat["turn"])
				if last > turns:
					break
				idle = 0
				World.submit("cend")
	return out


func test_new_round_does_not_cut_the_show() -> void:
	_arena.call("play", "ford")
	var seen: Dictionary = await _watch(3)
	assert_gt(int(seen["events"]), 10)
	assert_eq(int(seen["cut"]), 0, "показ доигран до конца")
	assert_gt(int(seen["acting"]), 0, "видно, кто ходит")


func _nearest() -> Vector2i:
	var best: Vector2i = Vector2i(9999, 9999)
	for uid: String in Combat.unit_ids(WorldState.combat):
		var at: Vector2i = Combat.pos(WorldState.combat, uid)
		if Combat.opponents(WorldState.combat, Combat.NOAH, uid) \
				and Rules.dist(at, CombatGrid.noah()) < Rules.dist(best, CombatGrid.noah()):
			best = at
	return best


## Долгий кадр — это десятки шагов мира сразу: черту нельзя проскочить и тогда.
func test_slow_frames_do_not_cut_the_show() -> void:
	_arena.call("play", "ford")
	await get_tree().process_frame
	World.submit("cend")
	World._process(3.0)
	assert_true(_view().is_playing(), "ход остальных пошёл")
	var turn: int = int(WorldState.combat["turn"])
	var serial: int = Combat.show_serial
	World._process(5.0)
	assert_eq(int(WorldState.combat["turn"]), turn, "новый ход ждёт конца показа")
	assert_eq(Combat.show_serial, serial)


func test_camera_keeps_noah_and_visible_enemies_in_frame() -> void:
	for id: String in ["duel", "chief", "protect"]:
		_arena.call("play", id)
		var camera: Camera3D = _arena.call("camera")
		# Ной смотрит, куда показывает мышь: наводим на ближнего врага, как игрок.
		for i: int in range(120):
			if i % 20 == 0:
				var mouse: InputEventMouseMotion = InputEventMouseMotion.new()
				mouse.position = camera.unproject_position(CombatGrid.center(_nearest()))
				mouse.global_position = mouse.position
				_screen.push_input(mouse)
			await get_tree().process_frame
		var free: Rect2 = Rect2(Vector2(20, 40), Vector2(1240, 560))
		assert_true(free.has_point(camera.unproject_position(_view().noah.global_position)), id + ": Ной")
		assert_true(free.has_point(camera.unproject_position(CombatGrid.center(_nearest()))), id + ": ближний враг")


func test_leaving_the_field_is_marked() -> void:
	_arena.call("play", "ford")
	await get_tree().process_frame
	assert_true(CombatCells.leaves_field(CombatGrid.from_world(Vector2i(84, 98))))
	assert_false(CombatCells.leaves_field(CombatGrid.noah()))
	_view().cells.update(CombatGrid.noah(), false)
	assert_true(_view().cells._leave.visible, "край поля рядом с Ноем нарисован")
