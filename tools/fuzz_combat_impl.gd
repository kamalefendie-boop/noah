extends RefCounted
## Работа fuzz_combat.gd: прогон A — подряд, A2 — ещё раз, B — с сохранением в JSON посреди боя.

const COMMANDS: int = 160
const SEEDS: int = 6

static var _head0: String = ""
static var _seen: Dictionary = {}


static func run() -> bool:
	var root: Window = Engine.get_main_loop().root
	root.get_node("LoopManager").call("reset", "user://tool_save.json")
	root.get_node("Outcomes").call("reset", "user://tool_gift_memory.json")
	Head.new_game(777, ArcData.first_point_id())
	_head0 = JSON.stringify(Head.to_dict())
	var ids: Array = Combat.combats.keys()
	ids.sort()
	var bad: int = 0
	var played: int = 0
	for id: Variant in ids:
		for k: int in range(SEEDS):
			var sd: int = 2000 + k * 7919
			var a: Array[String] = _play(str(id), sd, -1)
			if a.size() <= 1:
				continue
			played += 1
			var a2: Array[String] = _play(str(id), sd, -1)
			var cut: int = 3 + (k * 5) % 150
			var b: Array[String] = _play(str(id), sd, cut)
			if a != a2:
				bad += 1
				print("НЕДЕТЕРМИНИЗМ %s seed %d: %s" % [id, sd, _first_diff(a, a2)])
			elif a != b:
				bad += 1
				print("СНИМОК ТЕРЯЕТ %s seed %d cut %d: %s" % [id, sd, cut, _first_diff(a, b)])
	print("боёв сыграно %d, расхождений: %d" % [played, bad])
	return true


static func _play(id: String, sd: int, cut: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sd
	Head.from_dict(JSON.parse_string(_head0) as Dictionary)
	WorldState.restore(Snapshots.for_point(ArcData.first_point_id()))
	Recorder.start_life()
	World.clear_queue()
	var cd: Dictionary = Combat.combats[id]
	var spot: Vector2i = _noah_spot(cd)
	if spot == Vector2i(-1, -1):
		return []
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	WorldState.path = []
	WorldState.items["knives"] = 4
	Combat.start(id)
	var fps: Array[String] = ["start:" + WorldState.fingerprint().substr(0, 12)]
	var life: int = Head.life
	for i: int in range(COMMANDS):
		if not Combat.is_active() or Head.life != life:
			fps.append("end@%d:%s" % [i, WorldState.fingerprint().substr(0, 12)])
			break
		var cmd: String = _cmd(rng)
		if cmd != "":
			World.submit(cmd)
		World.step()
		_check(id, sd, i)
		if i == cut and Combat.is_active():
			var snap: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
			WorldState.restore(snap as Dictionary)
		fps.append("%d %s:%s" % [i, cmd, WorldState.fingerprint().substr(0, 12)])
	return fps


## Ной у первого бойца в месте боя: ближайшая проходимая свободная клетка на расстоянии 2–8.
static func _noah_spot(cd: Dictionary) -> Vector2i:
	var units: Array = cd.get("units", [])
	if units.is_empty():
		return Vector2i(-1, -1)
	var taken: Array[Vector2i] = []
	for u: Variant in units:
		var cell: Array = (u as Dictionary)["cell"]
		taken.append(Vector2i(int(cell[0]), int(cell[1])))
	var zone: String = str(cd.get("zone", ""))
	for r: int in range(2, 9):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at: Vector2i = taken[0] + Vector2i(dx, dy)
				if Grid.is_walkable(at) and not taken.has(at) and (zone == "" or Rules.in_zone(at, zone)):
					return at
	return Vector2i(-1, -1)


static func _cmd(rng: RandomNumberGenerator) -> String:
	var c: Dictionary = WorldState.combat
	if Combat.is_grab():
		return "cgrab:" + ["free", "hold"][rng.randi_range(0, 1)]
	if CombatDodge.is_asking():
		var to: Array[Vector2i] = CombatDodge.cells(c, CombatDodge.striker())
		var pick: int = rng.randi_range(0, to.size())
		return "cdodge:no" if pick == to.size() else "cdodge:%d,%d" % [to[pick].x, to[pick].y]
	if not Combat.is_noah_turn():
		return ""
	var foes: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid):
			foes.append(uid)
	var r: float = rng.randf()
	if r < 0.35:
		var cells: Array = CombatNoah.noah_reach().keys()
		cells.sort()
		if not cells.is_empty():
			var to: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
			return "cmove:%d,%d" % [to.x, to.y]
	elif r < 0.45 and not foes.is_empty():
		return "cstab:" + foes[rng.randi_range(0, foes.size() - 1)]
	elif r < 0.60 and not foes.is_empty():
		var part: String = ["body", "arm", "leg", "precise"][rng.randi_range(0, 3)]
		var result: String = ["hit", "miss", "auto"][rng.randi_range(0, 2)]
		return "cthrow:%s,%s,%s" % [foes[rng.randi_range(0, foes.size() - 1)], part, result]
	elif r < 0.68:
		return "cface:%d" % rng.randi_range(0, 7)
	elif r < 0.72:
		return "chide"
	return "cend"


static func _bad(key: String, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		print("ИНВАРИАНТ ", text)


static func _check(id: String, sd: int, i: int) -> void:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return
	var at: String = "%s seed %d команда %d" % [id, sd, i]
	var cells: Dictionary = {}
	for uid: String in Combat.all(c):
		if not Combat.active(c, uid):
			continue
		var p: Vector2i = Combat.pos(c, uid)
		if not CombatGrid.walkable(p, c):
			_bad("cell" + id + uid, "%s на непроходимой клетке %s: %s" % [uid, p, at])
		if cells.has(p):
			_bad("two" + id, "%s и %s на одной клетке %s: %s" % [cells[p], uid, p, at])
		cells[p] = uid


static func _first_diff(a: Array[String], b: Array[String]) -> String:
	for i: int in range(mini(a.size(), b.size())):
		if a[i] != b[i]:
			return "%s vs %s" % [a[i], b[i]]
	return "длина %d vs %d" % [a.size(), b.size()]
