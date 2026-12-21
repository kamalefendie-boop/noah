extends RefCounted
## Работа fuzz_world.gd: случайные команды из точек возврата; прогон A — подряд,
## прогон B — с сохранением в JSON и восстановлением посреди; отпечатки раз в минуту должны совпасть.

const STEPS: int = 3200
const SEEDS: int = 4


static func _cmds(rng: RandomNumberGenerator, _s: int) -> Array[String]:
	var out: Array[String] = []
	var r: float = rng.randf()
	if r < 0.04:
		var c: Vector2i = WorldState.noah_cell() + Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12))
		if Grid.is_walkable(c):
			out.append("move:%d,%d%s" % [c.x, c.y, ",run" if rng.randf() < 0.3 else ""])
	elif r < 0.05:
		out.append("sneak:" + ("on" if rng.randf() < 0.5 else "off"))
	elif r < 0.07:
		var av: Array[Dictionary] = Actions.available_all()
		if not av.is_empty():
			var b: Dictionary = av[rng.randi_range(0, av.size() - 1)]
			out.append("action:" + str(b["id"]))
	elif r < 0.075:
		out.append("look:%d" % rng.randi_range(0, 7))
	if Catches.offer_open():
		var opts: Array[Dictionary] = Catches.options()
		if not opts.is_empty():
			out.append("bribe:" + str(opts[rng.randi_range(0, opts.size() - 1)]["id"]))
	return out


static func _play(point: String, sd: int, cut: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sd
	Head.from_dict(JSON.parse_string(_head0) as Dictionary)
	WorldState.restore(Snapshots.for_point(point))
	Recorder.start_life()
	World.clear_queue()
	var fps: Array[String] = []
	var life: int = Head.life
	for i: int in range(STEPS):
		if Head.life != life or WorldState.arc_outcome != "":
			fps.append("end@%d" % i)
			break
		if not WorldState.dialogue.is_empty():
			var opts: Array = Dialogues.options()
			if not opts.is_empty():
				World.submit("say:" + str((opts[rng.randi_range(0, opts.size() - 1)] as Dictionary)["id"]))
		for c: String in _cmds(rng, WorldState.step):
			World.submit(c)
		World.step()
		_check(point, sd, i)
		if i == cut:
			var snap: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
			WorldState.restore(snap as Dictionary)
		if WorldState.step % Clock.STEPS_PER_MINUTE == 0:
			fps.append("%d:%s" % [WorldState.step, WorldState.fingerprint().substr(0, 12)])
	return fps


static var _head0: String = ""


static func run() -> bool:
	var root: Window = Engine.get_main_loop().root
	root.get_node("LoopManager").call("reset", "user://tool_save.json")
	root.get_node("Outcomes").call("reset", "user://tool_gift_memory.json")
	Catches.interactive = true
	Head.new_game(777, ArcData.first_point_id())
	_head0 = JSON.stringify(Head.to_dict())
	var bad: int = 0
	for rp: Dictionary in ArcData.return_points():
		var point: String = str(rp["id"])
		for k: int in range(SEEDS):
			var sd: int = 1000 + k * 7919
			var a: Array[String] = _play(point, sd, -1)
			var a2: Array[String] = _play(point, sd, -1)
			var b: Array[String] = _play(point, sd, 400 + k * 300)
			if a != a2:
				bad += 1
				print("НЕДЕТЕРМИНИЗМ %s seed %d: %s" % [point, sd, _first_diff(a, a2)])
			elif a != b:
				bad += 1
				print("СНИМОК ТЕРЯЕТ %s seed %d cut %d: %s" % [point, sd, 400 + k * 300, _first_diff(a, b)])
	print("готово, расхождений: %d" % bad)
	return true


static var _seen: Dictionary = {}


static func _bad(key: String, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		print("ИНВАРИАНТ ", text)


static func _check(point: String, sd: int, i: int) -> void:
	var at: String = "%s seed %d шаг %d (%d)" % [point, sd, i, WorldState.step]
	if not Grid.is_walkable(WorldState.noah_cell()):
		_bad("noah_cell", "Ной на непроходимой клетке %s: %s" % [WorldState.noah_cell(), at])
	if WorldState.busy_action != "" and WorldState.busy_until < WorldState.step:
		_bad("busy", "дело просрочено %s: %s" % [WorldState.busy_action, at])
	for c: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[c]
		if str(n["out"]) == "" and not Grid.is_walkable(WorldState.person_cell(c)):
			_bad("npc_cell" + c, "%s на непроходимой клетке %s: %s" % [c, WorldState.person_cell(c), at])
		if int(n["notice"]) < 0 or int(n["notice"]) > Senses.notice_full():
			_bad("notice" + c, "%s внимание %d: %s" % [c, int(n["notice"]), at])
		if int(n["chase"]) == 0 and str(n["gait"]) == "run" and Schedules.active_entry(c, WorldState.step) < 0:
			_bad("gait" + c, "%s бежит без распорядка после погони: %s" % [c, at])
	if Body.asleep() and not WorldState.path.is_empty():
		_bad("sleepwalk", "спит и идёт: %s" % at)
	var prev: Vector2i = WorldState.noah_cell()
	for p: Vector2i in WorldState.path:
		if Rules.dist(prev, p) > 1:
			_bad("path", "путь с разрывом %s→%s: %s" % [prev, p, at])
			break
		prev = p


static func _first_diff(a: Array[String], b: Array[String]) -> String:
	for i: int in range(mini(a.size(), b.size())):
		if a[i] != b[i]:
			return "%s vs %s" % [a[i], b[i]]
	return "длина %d vs %d" % [a.size(), b.size()]
