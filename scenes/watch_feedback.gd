extends RefCounted
## Только наблюдаемые события. Не читаем цель произвольного поручения из goto.
var searches: Dictionary = {}
var discoveries: Dictionary = {}
var listeners: Dictionary = {}
var _path_key: Array = []
var _route: Array[Vector2i] = []


static func visible(who: String) -> bool:
	return WorldState.combat.is_empty() and WorldState.npcs.has(who) and Perception.present(who) \
			and Perception.can_see("noah", who) and not RunState.simulating and not RunState.building and not Replay.skipping_path()


func searching(who: String, cell: Vector2i, reason: String) -> void:
	if not visible(who):
		return
	var target: Array = WorldState.npcs[who]["goto"]
	if target.size() != 3:
		return
	searches[who] = {"cell": cell, "reason": reason, "until": int(target[2]), "time": 0.0}
	discoveries.erase(who)
	_sound("search_rustle", who)


func spotted(who: String) -> void:
	if _found(who):
		_sound("watch_call", who)


func _found(who: String) -> bool:
	if not visible(who):
		return false
	searches.erase(who)
	discoveries[who] = 0.95
	return true


## Звук — от самого человека: слышно, с какой стороны заметили или ищут (#538).
func _sound(event: String, who: String) -> void:
	Sfx.play_at(event, WorldView.cell_center(WorldState.person_cell(who)))


## Окрик поимки уже играет Sfx (caught) — здесь только знак над головой (#551).
func caught(who: String, _what: String) -> void:
	_found(who)


func advance(delta: float) -> void:
	for who: String in discoveries.keys():
		discoveries[who] -= delta
		if float(discoveries[who]) <= 0.0 or not visible(who):
			discoveries.erase(who)
	for who: String in searches.keys():
		if not visible(who):
			searches.erase(who)
			continue
		var person: Dictionary = WorldState.npcs[who]
		var g: Array = person["goto"]
		var entry: Dictionary = searches[who]
		if g.size() != 3 or int(g[2]) != entry.until or WorldState.step >= int(g[2]) \
				or Vector2i(g[0], g[1]) != entry.cell or int(person["chase"]) > 0:
			searches.erase(who)
			continue
		entry.time += delta


func state(who: String) -> String:
	var n: Dictionary = WorldState.npcs[who]
	if int(n.chase) > 0:
		return "chase"
	if discoveries.has(who):
		return "seen"
	if searches.has(who) and (n.seen as Array).is_empty():
		var event: Dictionary = searches[who]
		if event.reason == "lost" and event.time < 1.15:
			return "lost"
		if event.cell == WorldState.person_cell(who) or event.reason == "scan":
			return "scan"
		return "noise" if event.reason == "noise" else "search"
	if Perception.notice_mark(who) == "?":
		return "glance"
	return "watch" if int(n.notice) > 0 and not Senses.instant_notice else ""


static func words(kind: String) -> String:
	return {"chase": "Погоня", "seen": "Заметил", "glance": "Присматривается", "watch": "Присматривается",
			"noise": "Проверяет шум", "lost": "Потерял след", "search": "Ищет", "scan": "Осматривается"}.get(kind, "")


## Шаг шумит в начале перехода. На новом маршруте первый уже начатый
## переход не прозвучит повторно. Люди могут сменить место до прихода.
func listen(cell: Vector2i, stone: bool, run: bool, candidates: Array[String]) -> void:
	listeners.clear()
	if not WorldState.combat.is_empty() or not Grid.is_walkable(cell) or (not stone and WorldState.sneak):
		return
	var sources: Array[Vector2i] = []
	if stone:
		sources.append(cell)
	else:
		var start: Vector2i = WorldState.path[0] if Occupancy.under_way(Occupancy.NOAH) else WorldState.noah_cell()
		var key: Array = [start, cell, Grid.astar]
		if key != _path_key:
			_path_key = key
			_route = Grid.astar.get_id_path(start, cell)
			if not _route.is_empty():
				_route.pop_back()
		sources = _route
	var gait: String = "run" if run and not Body.hungry() else "walk"
	for who: String in candidates:
		if not visible(who):
			continue
		var at: Vector2i = WorldState.person_cell(who)
		for source: Vector2i in sources:
			if not stone and not (gait == "run" and Grid.in_bush(source)) and not Perception.steps_heard_at(source):
				continue
			var r: int = Actions.STONE_NOISE if stone else Senses.step_noise(gait, source)
			if source != at and r > 0 and Perception.can_hear(who, source, r):
				listeners[who] = source
				break


## У слышавшего первый шаг есть окно, в котором следующий звук вызовет проверку.
func heard_once(who: String) -> bool:
	var heard: int = int(WorldState.npcs[who].get("heard_at", 0))
	return heard > 0 and WorldState.step - heard <= Senses.steps("within_minutes") and visible(who)
