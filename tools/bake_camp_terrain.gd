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
	var file := FileAccess.open("res://data/grey/painted_terrain.json", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_line(JSON.stringify(terrain))
	file.close()
	quit()
