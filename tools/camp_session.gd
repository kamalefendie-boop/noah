extends RefCounted
## Отдельная сессия для игрового прогона без сценария. Исходная арка и её снимки неизменны.
const Layout = preload("res://scenes/levels/camp_grid.gd")
var layout := Layout.new()
var roster := preload("res://tools/camp_roster.gd").new()
var config := layout.config


## Полигон разработчика: подменяет данные арки (ArcData.overlay) на время своей сессии, как тесты.
## В собранной игре не запускается — там данные арки только для чтения.
static func allowed() -> bool:
	return not OS.has_feature("template")


func prepare(profile: String) -> void:
	if not allowed():
		push_error("Полигон лагеря — только в редакторе: в собранной игре данные арки не подменяются")
		return
	DirAccess.make_dir_recursive_absolute(profile)
	LoopManager.reset(profile + "save.json")
	Outcomes.reset(profile + "gift.json")
	Snapshots.cache_dir = profile + "snapshots/"
	Snapshots.clear()
	ArcData.arcs_override = []
	roster.source = ArcData.arcs()[0].dir
	ArcData.arcs_override = [ArcData.TEST_ARC.duplicate()]
	ArcData.overlay = {}
	ArcData.use_arc(ArcData.first_arc_id())
	Clock.reset()
	World.reset()


func start() -> void:
	if not allowed():
		return
	LoopManager.boot_new(true)
	_install_layout()
	_place_party()
	Actions.finished.connect(_on_station_used)
	LoopManager.world_restored.connect(_restore_camp)


func _install_layout() -> void:
	var zones := ArcData.zones().duplicate(true)
	zones.plaza = config.plaza
	var objects := ArcData.objects().duplicate(true)
	var actions: Array = []
	for id: String in config.stations:
		var station: Dictionary = config.stations[id]
		var cell := Vector2i(layout.anchors[id])
		objects.append({"id": id, "label": station.name, "cell": [cell.x, cell.y], "states": ["camp"], "state": "camp"})
		actions.append({"id": id, "label": station.label, "target": "object:" + id,
				"duration": 0, "effects": station.effects, "requires": station.requires})
	for action: Dictionary in ArcData.actions():
		if action.id in config.keep_actions:
			actions.append(action)
	ArcData.overlay = {"map.json": layout.terrain.merged({"painted_camp": true}), "zones.json": zones,
			"objects.json": {"objects": objects}, "actions.json": {"actions": actions}}
	roster.install()
	Rules.clear_cache()
	Grid.build()
	var errors: Array[String] = []
	Schedules.load_arc(errors)
	Senses.load_arc(errors)
	Perception.load_arc(errors)
	Actions.load_arc(errors)
	World.data_errors.append_array(errors)
	for message: String in errors:
		push_error(message)
	var encounter: Dictionary = Combat.combats[config.raid.template]
	encounter.label = config.raid.label
	encounter.zone = "plaza"
	encounter.attacker = "noah"
	encounter.goals = []
	encounter.on_flee = [] as Array[Dictionary]
	var positions: Dictionary = config.raid.units
	for unit: Dictionary in encounter.units.duplicate():
		if not positions.has(unit.id):
			encounter.units.erase(unit)
			continue
		unit.cell = positions[unit.id]
		unit.dir = config.raid.enemy_heading
	Combat.no_quiet = true


func _on_station_used(id: String, _label: String) -> void:
	if id == config.raid.station:
		# Перед боем разворачиваемся от стойки в сторону нападающих.
		WorldState.noah_heading = config.raid.heading
		var occupied: Array[Vector2i] = []
		for unit: Dictionary in Combat.combats[config.raid.template].units:
			var initial: Array = config.raid.units[unit.id]
			var cell := Occupancy.free_near(Vector2i(initial[0], initial[1]), "", occupied)
			occupied.append(cell)
			unit.cell = [cell.x, cell.y]
		Combat.start(config.raid.template)


func _restore_camp(_info: Dictionary) -> void:
	if not WorldState.objects.has(config.raid.station):
		_place_party()


func _place_party() -> void:
	WorldState.noah_x = config.spawn[0]
	WorldState.noah_y = config.spawn[1]
	WorldState.path.clear()
	WorldState.step = Clock.parse_time(config.start)
	InkRecord.begin()
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step
	# В полигоне нет событий, привязанных к старым зонам и расписанию арки.
	Errands.errands.clear()
	WorldState.errand.clear()
	WorldState.auto_errand = false
	WorldState.busy_action = ""
	Thoughts.clear()
	Timeline.by_step.clear()
	Timeline.reactive.clear()
	WorldState.event_queue.clear()
	WorldState.items = {"hands": "", "pockets": [], "knives": int(config.knives)}
	Head.skills["throwing"] = int(config.throwing)
	roster.settle()
	for id: String in config.stations:
		WorldState.objects[id] = "camp"
