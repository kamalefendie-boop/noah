class_name Grid
extends RefCounted
## Сетка мира 1 м, для боя CombatGrid делит каждую клетку на четыре (раздел 4) — нижний слой (раздел 3 «Слои», шаг 2, #148): системы
## спрашивают проходимость и путь здесь, а не у шага мира. 8 направлений без срезания углов занятых клеток.

## Клеток на метр (map.json → per_metre, по умолчанию 1): дальности в данных и в коде — в метрах,
## координаты — в клетках. Все сравнения дальностей мира идут через metres(), обход клеток — через cells().
static var per_metre: int = 1

## Шагов мира на метр (решено). Диагональ стоит столько же, сколько прямой ход.
const STEPS_PER_CELL: Dictionary = {"run": 2, "walk": 4, "carry": 6, "sneak": 8}

static var painted_camp := false
## Клетки вещей, на которые не наступить (objects.json → solid).
static var things: Dictionary[Vector2i, bool] = {}
static var astar: AStarGrid2D = AStarGrid2D.new()
static var _low: Dictionary[Vector2i, bool] = {}
static var _bushes: Dictionary[Vector2i, bool] = {}


## Расстояние в метрах (Чебышёв, неполный метр — вверх): metres(a, b) <= n — не дальше n метров.
static func metres(a: Vector2i, b: Vector2i) -> int:
	var d: int = maxi(absi(a.x - b.x), absi(a.y - b.y))
	return d if per_metre == 1 else (d + per_metre - 1) / per_metre


static func cells(m: int) -> int:
	return m * per_metre


## Шагов мира на клетку при такой походке.
static func steps_per_cell(gait: String) -> int:
	return maxi(1, int(STEPS_PER_CELL[gait]) / per_metre)


static func in_bush(cell: Vector2i) -> bool:
	return _bushes.has(cell)


static func build() -> void:
	var terrain := ArcData.map()
	painted_camp = terrain.get("painted_camp", false)
	per_metre = clampi(int(terrain.get("per_metre", 1)), 1, 2)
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
	# Котёл и бочки занимают клетку (objects.json → solid, #506): сквозь них не ходят, но поверх видно.
	things.clear()
	for item: Dictionary in ArcData.objects():
		if bool(item.get("solid", false)):
			var pos := Vector2i(int(item["cell"][0]), int(item["cell"][1]))
			things[pos] = true
			_low[pos] = true
			if astar.is_in_boundsv(pos):
				astar.set_point_solid(pos, true)


## Куда встать, если идут к вещи, на которую не наступить: ближайшая по пути клетка рядом с ней.
## Обычная клетка — она сама.
static func beside(cell: Vector2i, from: Vector2i) -> Vector2i:
	if not things.has(cell):
		return cell
	var best: Vector2i = cell
	var least: int = 1 << 30
	for y: int in [-1, 0, 1]:
		for x: int in [-1, 0, 1]:
			var next: Vector2i = cell + Vector2i(x, y)
			if not is_walkable(next):
				continue
			var way: int = 0 if next == from else astar.get_id_path(from, next).size()
			if (way > 0 or next == from) and way < least:
				least = way
				best = next
	return best


## Низкая преграда останавливает шаг, но через неё видно стоящего человека.
static func blocks_sight(cell: Vector2i) -> bool:
	return astar.is_point_solid(cell) and not _low.has(cell)


static func is_walkable(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## Шагов мира на клетку для Ноя сейчас: крадётся сильнее ноши, тяжёлая ноша сильнее бега.
static func noah_steps_per_cell() -> int:
	if WorldState.sneak:
		return steps_per_cell("sneak")
	# С тяжёлой ношей (items.json → heavy: ведро, хворост) — медленнее, бегом тоже.
	var hands: String = str(WorldState.items["hands"])
	if hands != "" and bool(ArcData.items().get(hands, {}).get("heavy", false)):
		return steps_per_cell("carry")
	return steps_per_cell(WorldState.gait)
