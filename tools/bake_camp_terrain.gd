extends SceneTree
## Сетка сюжетного режима без зависимостей ядра от сцен.
func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var layout: RefCounted = load("res://scenes/levels/camp_grid.gd").new()
	var terrain: Dictionary = layout.terrain
	for key: String in ["low_cells", "bush_cells"]:
		var cells: Array = []
		for cell: Vector2i in terrain[key]:
			cells.append([cell.x, cell.y])
		terrain[key] = cells
	# Пол построек — для «внутри» (zones.json → inside).
	var rooms: Dictionary = {}
	for id: String in terrain.rooms:
		var cells: Array = []
		for cell: Vector2i in terrain.rooms[id]:
			cells.append([cell.x, cell.y])
		rooms[id] = cells
	terrain.rooms = rooms
	for arc: String in ["grey", "srok"]:
		var file := FileAccess.open("res://data/%s/painted_terrain.json" % arc, FileAccess.WRITE)
		if file == null:
			quit(1)
			return
		file.store_line(JSON.stringify(terrain))
		file.close()
	quit()
