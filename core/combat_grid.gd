class_name CombatGrid
extends RefCounted

## Мир живёт на метровых клетках. В бою клетка 0,75 м: четыре клетки на три метра (#488).
## Центр клетки боя всегда лежит в какой-то клетке мира — она и решает, стена это, куст или место.
## В старых сохранениях до завершения текущего боя остаётся его прежняя сетка.
const GRID: int = CombatSchema.GRID
static var _source: AStarGrid2D
static var _kind: int = 0
static var _fine: AStarGrid2D


## Сетка боя: 1 — как в мире, 2 — по 0,5 м (бои до #488), 4 — по 0,75 м.
static func kind(c: Dictionary = WorldState.combat) -> int:
	return 2 if Grid.per_metre == 2 else int(c.get("subdivision", 1))


## Сколько клеток боя приходится на сколько метров: (клеток, метров).
static func ratio(c: Dictionary = WorldState.combat) -> Vector2i:
	return Vector2i(4, 3) if kind(c) == 4 else Vector2i(kind(c), 1)


## Клетки боя и мира совпадают: перевод координат не нужен.
static func same(c: Dictionary = WorldState.combat) -> bool:
	return kind(c) == 1 or Grid.per_metre == 2


## Дальность в метрах — в клетках боя, до ближайшей целой.
static func cells(metres: int, c: Dictionary = WorldState.combat) -> int:
	var r: Vector2i = ratio(c)
	return (2 * metres * r.x + r.y) / (2 * r.y)


## Сторона клетки боя, метры.
static func size(c: Dictionary = WorldState.combat) -> float:
	var r: Vector2i = ratio(c)
	return float(r.y) / r.x


## Клетка мира, в которой лежит центр клетки боя.
static func world(at: Vector2i, c: Dictionary = WorldState.combat) -> Vector2i:
	if same(c):
		return at
	var r: Vector2i = ratio(c)
	return Vector2i(floori(float((2 * at.x + 1) * r.y) / (2 * r.x)), floori(float((2 * at.y + 1) * r.y) / (2 * r.x)))


## Первая клетка боя внутри клетки мира. Остальные — spots().
static func from_world(cell: Vector2i, c: Dictionary = WorldState.combat) -> Vector2i:
	if same(c):
		return cell
	var r: Vector2i = ratio(c)
	return Vector2i(ceili(float(2 * cell.x * r.x - r.y) / (2 * r.y)), ceili(float(2 * cell.y * r.x - r.y) / (2 * r.y)))


## Все клетки боя, чьи центры лежат в клетке мира.
static func spots(cell: Vector2i, c: Dictionary = WorldState.combat) -> Array[Vector2i]:
	var first: Vector2i = from_world(cell, c)
	var out: Array[Vector2i] = []
	for y: int in 2:
		for x: int in 2:
			var at: Vector2i = first + Vector2i(x, y)
			if world(at, c) == cell:
				out.append(at)
	return out


## Клетки дыма и лужи вокруг точки: три на три. На сетке 0,5 м — прежние три метра.
static func area(at: Vector2i, c: Dictionary = WorldState.combat) -> Array[Vector2i]:
	var n: int = cells(1, c)
	var end: int = n + (2 if kind(c) == 2 and not same(c) else 1)
	var out: Array[Vector2i] = []
	for y: int in range(-n, end):
		for x: int in range(-n, end):
			out.append(at + Vector2i(x, y))
	return out


static func center(at: Vector2i, c: Dictionary = WorldState.combat) -> Vector3:
	var middle: Vector3 = Vector3(at.x + 0.5, 0, at.y + 0.5) * size(c)
	return Footing.fight(at, middle) if kind(c) == 4 else middle


static func pick(p: Vector3, c: Dictionary = WorldState.combat) -> Vector2i:
	return Vector2i(floori(p.x / size(c)), floori(p.z / size(c)))


## Клеток за ход. Путь в метрах на всех сетках примерно один: на 0,75 м это число из данных.
static func steps(m: int, c: Dictionary) -> int:
	return ceili(m * 1.5) if kind(c) == 2 else m


## Номер клетки боя внутри клетки мира (0–3): вместе с клеткой мира задаёт место точно.
static func subcell(at: Vector2i, c: Dictionary = WorldState.combat) -> int:
	var d: Vector2i = at - from_world(world(at, c), c)
	return d.x + 2 * d.y


static func from_subcell(cell: Vector2i, sub: int, c: Dictionary = WorldState.combat) -> Vector2i:
	return from_world(cell, c) + Vector2i(sub & 1, sub >> 1)


static func noah(c: Dictionary = WorldState.combat) -> Vector2i:
	var at: Vector2i = WorldState.noah_cell()
	if same(c):
		return at
	var spot: Vector2i = from_subcell(at, int(c.get("subcell", 0)), c)
	if not walkable(spot, c):
		# Бой застал его у предмета: первая четверть клетки занята — встаёт на свободную (#722).
		for other: Vector2i in spots(at, c):
			if walkable(other, c):
				return other
	return spot


static func move_noah(c: Dictionary, at: Vector2i) -> void:
	var cell: Vector2i = world(at, c)
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	if not same(c):
		c["subcell"] = subcell(at, c)


static func graph(c: Dictionary) -> AStarGrid2D:
	if same(c):
		return Grid.astar
	if _source == Grid.astar and _kind == kind(c):
		return _fine
	_source = Grid.astar
	_kind = kind(c)
	_fine = AStarGrid2D.new()
	_fine.region = Rect2i(Vector2i.ZERO, from_world(_source.region.size - Vector2i.ONE, c) + Vector2i.ONE)
	# Последняя клетка мира может вмещать две клетки боя.
	for at: Vector2i in spots(_source.region.size - Vector2i.ONE, c):
		_fine.region = _fine.region.expand(at + Vector2i.ONE)
	_fine.cell_size = Vector2.ONE * size(c)
	_fine.diagonal_mode = _source.diagonal_mode
	_fine.default_compute_heuristic = _source.default_compute_heuristic
	_fine.default_estimate_heuristic = _source.default_estimate_heuristic
	_fine.update()
	for y: int in _source.region.size.y:
		for x: int in _source.region.size.x:
			var cell := Vector2i(x, y)
			if _source.is_point_solid(cell):
				for at: Vector2i in spots(cell, c):
					_fine.set_point_solid(at, true)
	if Grid.painted_camp and _kind == 4:
		for at: Vector2i in Footing.fight_closed():
			if _fine.is_in_boundsv(at):
				_fine.set_point_solid(at, true)
	return _fine


static func walkable(at: Vector2i, c: Dictionary = WorldState.combat) -> bool:
	var g: AStarGrid2D = graph(c)
	return g.is_in_boundsv(at) and not g.is_point_solid(at)


static func free_near(at: Vector2i, taken: Array[Vector2i], c: Dictionary) -> Vector2i:
	if walkable(at, c) and not taken.has(at):
		return at
	var g: AStarGrid2D = graph(c)
	for r: int in range(1, maxi(g.region.size.x, g.region.size.y) + 1):
		for d: int in range(-r, r):
			for offset: Vector2i in [Vector2i(d, -r), Vector2i(r, d), Vector2i(-d, r), Vector2i(-r, -d)]:
				var p: Vector2i = at + offset
				if walkable(p, c) and not taken.has(p):
					return p
	return Vector2i(-1, -1)


## Чиста ли линия. В обе стороны одинаково (#706): лучи туда и обратно идут по разным клеткам, и хватает
## одного чистого — иначе Ной бросал бы нож в того, кто его «не видит».
static func clear(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return _line(c, a, b) or _line(c, b, a)


static func _line(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if same(c):
		return Perception.line_clear(a, b)
	# На дальних лучах между одинаково стоящими клетками сохраняем линию мира.
	# Иначе диагональ ошибочно захватывает соседнюю стену в точке касания.
	var n: int = ratio(c).x
	if Rules.dist(a, b) > cells(1, c) and (b - a) % n == Vector2i.ZERO:
		return Perception.line_clear(world(a, c), world(b, c))
	if not Actions.object_closes.is_empty() and Perception._flap_between(world(a, c), world(b, c)):
		return false
	# Линия Брезенхэма совпадает с проверкой дыма в Combat.smoke_between.
	var span := (b - a).abs()
	var direction := (b - a).sign()
	var err: int = span.x - span.y
	var at := a
	while at != b:
		var twice: int = 2 * err
		if twice >= -span.y:
			err -= span.y
			at.x += direction.x
		if twice <= span.x:
			err += span.x
			at.y += direction.y
		if at != b and Grid.blocks_sight(world(at, c)):
			return false
	return true


## Клетки между a и b по той линии, что чиста; без концов.
static func between(c: Dictionary, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var back: bool = not _line(c, a, b)
	var at: Vector2i = b if back else a
	var to: Vector2i = a if back else b
	var span: Vector2i = (to - at).abs()
	var direction: Vector2i = (to - at).sign()
	var err: int = span.x - span.y
	while at != to:
		var twice: int = 2 * err
		if twice >= -span.y:
			err -= span.y
			at.x += direction.x
		if twice <= span.x:
			err += span.x
			at.y += direction.y
		if at != to:
			out.append(at)
	if back:
		out.reverse()
	return out


## Видна ли клетка, если повернуться к ней: свет и стены, без направления взгляда.
static func in_sight(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return a == b or Rules.dist(a, b) <= cells(Perception.view_range(world(b, c)), c) and clear(c, a, b)


static func sees(c: Dictionary, a: Vector2i, dir: int, b: Vector2i) -> bool:
	if same(c):
		return Perception.can_see_cell(a, dir, b)
	if a == b:
		return true
	var d: int = Rules.dist(a, b)
	var near: int = cells(1, c)
	var reach: int = cells(Perception.view_range(world(b, c)), c)
	var f: Vector2i = WorldState.DIRS[dir]
	var v: Vector2i = b - a
	var dot: int = f.x * v.x + f.y * v.y
	if d > reach or dot <= 0 or 4 * dot * dot < f.length_squared() * v.length_squared():
		return false
	if d > near and not Perception.in_center(a, dir, b) and d > maxi(near, reach / Senses.edge_divisor):
		return false
	return clear(c, a, b)


static func visible(c: Dictionary, cell: Vector2i) -> bool:
	if same(c):
		return Perception.noah_sees_cell(cell)
	var a: Vector2i = noah(c)
	var v: Vector2i = cell - a
	# Сохраняем метровую зону бокового зрения. На целых смещениях
	# используем тот же сектор, что и при исследовании.
	if v % ratio(c).x == Vector2i.ZERO:
		var there: Vector2i = world(cell, c)
		if Perception.noah_sees_cell(there):
			return clear(c, a, cell)
		# Мир смотрит только от Ноя. Закрыт один этот луч — видно, как и Ноя оттуда (#706).
		return not Perception.line_clear(world(a, c), there) and sees(c, a, WorldState.noah_dir, cell)
	if v.length_squared() > 2:
		# Соседняя клетка мира видна сбоку так же, как до боя: с началом боя человек рядом не пропадает.
		var tile: Vector2i = world(cell, c)
		if kind(c) == 4 and Rules.dist(tile, WorldState.noah_cell()) == 1 and Perception.noah_sees_cell(tile):
			return clear(c, a, cell)
		return sees(c, a, WorldState.noah_dir, cell)
	if v == -WorldState.DIRS[WorldState.noah_dir] or Perception.noah_view_range(world(cell, c)) < 1:
		return false
	if v.x != 0 and v.y != 0 and Grid.blocks_sight(world(a + Vector2i(v.x, 0), c)) and Grid.blocks_sight(world(a + Vector2i(0, v.y), c)):
		return false
	return clear(c, a, cell)
