extends RefCounted
## Распорядок из основной арки, без запуска её сюжета. Меняем только координаты мест.
const ZONES := "res://scenes/levels/camp/routine_zones.json"
var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ZONES))
var source: String


func install() -> void:
	var zones: Dictionary = ArcData.overlay["zones.json"]
	var original: Dictionary = ArcData.load_json(source + "zones.json")
	var mapped: bool = ArcData.load_json(source + "map.json").get("painted_camp", false)
	if mapped:
		for id: String in original:
			if not id.begins_with("_") and original[id] is Dictionary:
				places[id] = original[id]
	for id: String in places:
		var zone: Dictionary = zones.get(id, {"label": id.replace("_", " "), "access": "allowed"})
		if not zones.has(id) and original.has(id):
			zone.label = original[id].get("label", zone.label)
		zone.merge(places[id], true)
		zones[id] = zone
	var definitions: Dictionary = ArcData.load_json("flags.json")
	var conditions: Dictionary = ArcData.load_json(source + "flags.json")
	for group: String in ["flags", "counters"]:
		definitions[group].merge(conditions[group])
	ArcData.overlay["flags.json"] = definitions
	ArcData.overlay["activities.json"] = ArcData.load_json(source + "activities.json")
	var routines: Dictionary = ArcData.load_json(source + "schedules.json")
	if not mapped:
		_allocate(routines)
		preload("res://scenes/levels/camp_places.gd").bedrooms(zones, routines)
	ArcData.overlay["schedules.json"] = routines


## Резервируем заданные места первыми. Если несколько людей ссылаются на одну точку,
## выбираем соседнюю свободную. Смена занятия в той же зоне не переставляет человека.
func _allocate(routines: Dictionary) -> void:
	var owners: Dictionary = {}
	var assigned: Dictionary = {}
	for explicit: bool in [true, false]:
		for code: String in ArcData.npc_codes():
			for row: Dictionary in routines.get(code, []):
				var zone: String = row.at
				if zone == Schedules.AT_NOAH or not places.has(zone) or row.has("spot") != explicit:
					continue
				var points: Array = places[zone].spots
				var index := posmod(int(row.get("spot", 0)), points.size())
				var key := [zone, code, index if explicit else -1]
				if not assigned.has(key):
					var used: Dictionary = owners.get(zone, {})
					var pick := -1
					var nearest := INF
					for i: int in points.size():
						if used.has(i) and used[i] != code:
							continue
						var d := _cell(points[i]).distance_squared_to(_cell(points[index]))
						if d < nearest:
							nearest = d
							pick = i
					if pick < 0:
						World.data_errors.append("Не хватает мест в зоне " + zone)
						continue
					used[pick] = code
					owners[zone] = used
					assigned[key] = pick
				row.spot = assigned[key]
				if places[zone].has("face"):
					row.face = places[zone].face
				if row["do"] == "heal" and zone == "healer_tent":
					# Стол смотрит в сторону свободной площадки у входа.
					row.face = [53,89]


static func _cell(point: Array) -> Vector2i:
	return Vector2i(point[0], point[1])


## Начинаем с предыдущего шага, чтобы на границе смены люди вышли со своих мест пешком.
func settle() -> void:
	var previous := WorldState.step - 1
	var occupied: Array[Vector2i] = [WorldState.noah_cell()]
	OccupancyState.of().waits.clear()
	# Старые координаты не должны вытеснять соседей при повторной расстановке.
	for code: String in Schedules.codes:
		WorldState.npcs[code].out = "gone"
	for code: String in Schedules.codes:
		var npc: Dictionary = WorldState.npcs[code]
		npc.out = ""
		npc.entry = -3
		npc.activity = "idle"
		npc.states.awake = 1
		npc.path = []
		npc.goto = []
		npc.move_started_step = previous
		npc.next_cell_step = previous
		var idx := Schedules.active_entry(code, previous)
		var dest := WorldState.noah_cell()
		if idx >= 0:
			dest = Schedules.target_cell(code, Schedules.entries[code][idx])
		var cell := Occupancy.free_near(dest, code, occupied)
		occupied.append(cell)
		npc.x = cell.x
		npc.y = cell.y
	Schedules.on_step(previous)
