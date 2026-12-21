class_name Prologue
extends RefCounted
## Обучение до первой точки. Условия читают только мир. Память о показе нужна только игроку.

const FILE: String = "prologue.json"
static var enabled: bool = false
static var first_step: int = -1
static var _focus: Array[Dictionary] = []


static func load_arc(errors: Array[String]) -> void:
	_focus.clear()
	enabled = false
	first_step = -1
	var raw: Variant = ArcData.load_json(FILE)
	if raw is Dictionary and raw.is_empty():
		return
	if not raw is Dictionary or not raw.get("focus") is Array:
		errors.append("prologue.json: нужен список focus")
		return
	enabled = true
	var points: Array[Dictionary] = ArcData.return_points()
	if not points.is_empty():
		first_step = int(points[0]["step"])
	if first_step <= Clock.try_parse_time(str(ArcData.start().get("time", ""))):
		errors.append("prologue.json: первая точка должна быть позже начала пролога")
	var ids: Array[String] = []
	for entry: Variant in raw["focus"]:
		if not entry is Dictionary:
			errors.append("prologue.json: фокус должен быть словарём")
			continue
		var row: Dictionary = entry
		var id: String = str(row.get("id", ""))
		var at: String = "prologue.json: focus " + id
		if id.strip_edges() == "" or ids.has(id):
			errors.append(at + " — пустой или повторный id")
			continue
		ids.append(id)
		var previous: int = errors.size()
		var conditions: Array[Dictionary] = Rules.compile_conditions(row.get("if", []), at, errors)
		var head_kinds: Array[String] = []
		Rules.head_kinds(conditions, head_kinds)
		if not head_kinds.is_empty():
			errors.append(at + " — условие головы: " + ", ".join(head_kinds))
		var target: Vector2i = _target(row, at, errors)
		var button: String = str(row.get("button", ""))
		var light: String = str(row.get("light", ""))
		if button != "" and not _known_button(button):
			errors.append(at + " — неизвестная кнопка " + button)
		if light != "" and not Actions.object_cells.has(light) and not ArcData.items().has(light):
			errors.append(at + " — неизвестная вещь " + light)
		var seconds: Variant = row.get("seconds", 2.0)
		if not (seconds is int or seconds is float) or float(seconds) <= 0.0 or not is_finite(float(seconds)):
			errors.append(at + " — seconds должно быть положительным числом")
		if previous == errors.size():
			_focus.append({"id": id, "if": conditions, "cell": target, "npc": str(row.get("npc", "")),
					"seconds": float(seconds), "button": button, "light": light})


static func _target(row: Dictionary, at: String, errors: Array[String]) -> Vector2i:
	var count: int = 0
	for key: String in ["cell", "npc", "object", "zone"]:
		if row.has(key):
			count += 1
	if count != 1:
		errors.append(at + " — нужна ровно одна цель")
		return Vector2i.ZERO
	if row.has("npc") and ArcData.npcs().has(str(row["npc"])):
		return Vector2i.ZERO  # клетку человека берём в момент показа
	if row.has("object") and Actions.object_cells.has(str(row["object"])):
		return Actions.object_cells[str(row["object"])]
	if row.has("zone") and Rules.ctx()["zone_rects"].has(str(row["zone"])):
		var rect: Rect2i = Rules.ctx()["zone_rects"][str(row["zone"])]
		return rect.get_center()
	var cell: Variant = row.get("cell")
	if cell is Array and cell.size() == 2:
		for coordinate: Variant in cell:
			if not (coordinate is int or coordinate is float) or int(coordinate) != float(coordinate):
				errors.append(at + " — нужны целочисленные координаты")
				return Vector2i.ZERO
		var pos: Vector2i = Vector2i(int(cell[0]), int(cell[1]))
		if Grid.astar.region.has_point(pos):
			return pos
	errors.append(at + " — неизвестная цель или клетка за границей карты")
	return Vector2i.ZERO


static func _known_button(id: String) -> bool:
	if Actions.actions.has(id):
		return true
	if not id.begins_with("b:"):
		return false
	match id.get_slice(":", 1):
		"auto", "cache", "hide", "unhide", "unfollow", "stone":
			return id.count(":") == 1
		"pick", "stash", "unstash":
			return id.count(":") == 2 and ArcData.items().has(id.get_slice(":", 2))
		"follow", "stab", "wounds", "pay", "bribe", "attack":
			return id.count(":") == 2 and ArcData.npcs().has(id.get_slice(":", 2))
	return false


static func active() -> bool:
	return enabled and Head.current_point == "" and Head.life == 1 and WorldState.step < first_step \
			and not RunState.building and not RunState.simulating and WorldState.arc_outcome == ""


## Короткое условие может закончиться, пока камера показывает другую цель.
## Очередь ждёт в сцене, показанные фокусы сохраняются в голове.
static func collect(pending: Array[String]) -> void:
	if not active() or World.silent() or Replay.active:
		return
	for f: Dictionary in _focus:
		var id: String = str(f["id"])
		if not Head.prologue_seen.has(id) and not pending.has(id) and Rules.check(f["if"]):
			pending.append(id)


static func take_focus(pending: Array[String] = []) -> Dictionary:
	if not active() or World.silent() or Replay.active:
		return {}
	collect(pending)
	if pending.is_empty():
		return {}
	var id: String = pending.pop_front()
	for f: Dictionary in _focus:
		if f["id"] != id or Head.prologue_seen.has(id):
			continue
		var npc: String = str(f["npc"])
		var target: Vector2i = WorldState.person_cell(npc) if npc != "" else f["cell"]
		Head.prologue_seen.append(id)
		Head.dirty = true
		var button: String = f["button"]
		# При попадании нож остаётся у павшего, после отскока — на земле.
		if button == "b:pick:knife":
			for i: int in FallenState.of().bodies.size():
				var body: Dictionary = FallenState.of().bodies[i]
				if not body.knives.is_empty():
					button = "b:recover:%d" % i
					target = Vector2i(body.x, body.y)
					break
		return {"id": f["id"], "cell": target, "seconds": f["seconds"], "button": button, "light": f["light"]}
	return {}
