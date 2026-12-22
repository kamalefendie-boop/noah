class_name Grid
extends RefCounted
## Сетка мира 1 м, для боя CombatGrid делит каждую клетку на четыре (раздел 4) — нижний слой (раздел 3 «Слои», шаг 2, #148): системы
## спрашивают проходимость и путь здесь, а не у шага мира. 8 направлений без срезания углов занятых клеток.

## Шагов мира на клетку (решено). Диагональ стоит столько же, сколько прямой ход.
const STEPS_PER_CELL: Dictionary = {"run": 2, "walk": 4, "carry": 6, "sneak": 8}

static var painted_camp := false
static var astar: AStarGrid2D = AStarGrid2D.new()
static var _low: Dictionary[Vector2i, bool] = {}
static var _bushes: Dictionary[Vector2i, bool] = {}


static func in_bush(cell: Vector2i) -> bool:
	return _bushes.has(cell)


static func build() -> void:
	var terrain := ArcData.map()
	painted_camp = terrain.get("painted_camp", false)
	_bushes.clear()
	for cell: Variant in terrain.get("bush_cells", []):
		var pos: Vector2i = cell if cell is Vector2i else Vector2i(cell[0], cell[1])
		_bushes[pos] = true
	_low.clear()
	for cell: Variant in terrain.get("low_cells", []):
		var pos: Vector2i = cell if cell is Vector2i else Vector2i(cell[0], cell[1])
		_low[pos] = true
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, ArcData.map_size())
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	# Диагональ стоит как прямой шаг (решено): оценка Чебышёва, иначе путь бывает длиннее.
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	astar.jumping_enabled = false
	astar.update()
	for c: Vector2i in ArcData.blocked_cells():
		if astar.is_in_boundsv(c):
			astar.set_point_solid(c, true)


## Низкая преграда останавливает шаг, но через неё видно стоящего человека.
static func blocks_sight(cell: Vector2i) -> bool:
	return astar.is_point_solid(cell) and not _low.has(cell)


static func is_walkable(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## Шагов мира на клетку для Ноя сейчас: крадётся сильнее ноши, тяжёлая ноша сильнее бега.
static func noah_steps_per_cell() -> int:
	if WorldState.sneak:
		return int(STEPS_PER_CELL["sneak"])
	# С тяжёлой ношей (items.json → heavy: ведро, хворост) — медленнее, бегом тоже.
	var hands: String = str(WorldState.items["hands"])
	if hands != "" and bool(ArcData.items().get(hands, {}).get("heavy", false)):
		return int(STEPS_PER_CELL["carry"])
	return int(STEPS_PER_CELL[WorldState.gait])
