class_name CombatGrid
extends RefCounted

## Мир сохраняет метровые координаты. В бою каждое поле мира даёт четыре клетки.
## В старых сохранениях до завершения текущего боя остаётся прежняя сетка.
const DIVISIONS: int = CombatSchema.DIVISIONS
static var _source: AStarGrid2D
static var _fine: AStarGrid2D


## Клеток боя на метр: дальности.
static func factor(c: Dictionary = WorldState.combat) -> int:
	return DIVISIONS if Grid.per_metre == DIVISIONS or c.get("subdivision", 1) == DIVISIONS else 1


## Клеток боя на клетку мира: координаты. Мир на той же сетке 0,5 м — перевода нет.
static func split(c: Dictionary = WorldState.combat) -> int:
	return 1 if Grid.per_metre == DIVISIONS else factor(c)


static func world(at: Vector2i, c: Dictionary = WorldState.combat) -> Vector2i:
	return at if split(c) == 1 else Vector2i(at.x >> 1, at.y >> 1)


static func center(at: Vector2i, c: Dictionary = WorldState.combat) -> Vector3:
	return Vector3(at.x + 0.5, 0, at.y + 0.5) / factor(c)


static func pick(p: Vector3, c: Dictionary = WorldState.combat) -> Vector2i:
	var n: int = factor(c)
	return Vector2i(floori(p.x * n), floori(p.z * n))


static func steps(m: int, c: Dictionary) -> int:
	return ceili(m * 1.5) if factor(c) == DIVISIONS else m


static func noah(c: Dictionary = WorldState.combat) -> Vector2i:
	var at: Vector2i = WorldState.noah_cell()
	if split(c) == 1:
		return at
	var sub: int = int(c.get("subcell", 0))
	return at * DIVISIONS + Vector2i(sub & 1, sub >> 1)


static func move_noah(c: Dictionary, at: Vector2i) -> void:
	var cell: Vector2i = world(at, c)
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	if split(c) == DIVISIONS:
		c["subcell"] = (at.x & 1) + 2 * (at.y & 1)


static func graph(c: Dictionary) -> AStarGrid2D:
	if split(c) == 1:
		return Grid.astar
	if _source == Grid.astar:
		return _fine
	_source = Grid.astar
	_fine = AStarGrid2D.new()
	_fine.region = Rect2i(Vector2i.ZERO, _source.region.size * DIVISIONS)
	_fine.cell_size = Vector2.ONE / DIVISIONS
	_fine.diagonal_mode = _source.diagonal_mode
	_fine.default_compute_heuristic = _source.default_compute_heuristic
	_fine.default_estimate_heuristic = _source.default_estimate_heuristic
	_fine.update()
	for y: int in _source.region.size.y:
		for x: int in _source.region.size.x:
			var at := Vector2i(x, y)
			if _source.is_point_solid(at):
				_fine.fill_solid_region(Rect2i(at * DIVISIONS, Vector2i.ONE * DIVISIONS))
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


static func clear(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if split(c) == 1:
		return Perception.line_clear(a, b)
	# На дальних лучах между одинаковыми четвертями сохраняем линию мира.
	# Иначе диагональ ошибочно захватывает соседнюю стену в точке касания.
	if Rules.dist(a, b) > DIVISIONS and (b-a) % DIVISIONS == Vector2i.ZERO:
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


static func sees(c: Dictionary, a: Vector2i, dir: int, b: Vector2i) -> bool:
	if split(c) == 1:
		return Perception.can_see_cell(a, dir, b)
	if a == b:
		return true
	var d: int = Rules.dist(a, b)
	var reach: int = Perception.view_range(world(b, c)) * DIVISIONS
	var f: Vector2i = WorldState.DIRS[dir]
	var v: Vector2i = b - a
	var dot: int = f.x * v.x + f.y * v.y
	if d > reach or dot <= 0 or 4 * dot * dot < f.length_squared() * v.length_squared():
		return false
	if d > DIVISIONS and not Perception.in_center(a, dir, b) and d > maxi(DIVISIONS, reach / Senses.edge_divisor):
		return false
	return clear(c, a, b)


static func visible(c: Dictionary, cell: Vector2i) -> bool:
	if split(c) == 1:
		return Perception.noah_sees_cell(cell)
	var a: Vector2i = noah(c)
	var v: Vector2i = cell - a
	# Сохраняем метровую зону бокового зрения. На целых смещениях
	# используем тот же сектор, что и при исследовании.
	if v.x % DIVISIONS == 0 and v.y % DIVISIONS == 0:
		return Perception.noah_sees_cell(world(cell, c)) and clear(c, a, cell)
	if v == Vector2i.ZERO or v.length_squared() > 2:
		return sees(c, a, WorldState.noah_dir, cell)
	if v == -WorldState.DIRS[WorldState.noah_dir] or Perception.noah_view_range(world(cell, c)) < 1:
		return false
	if v.x != 0 and v.y != 0 and Grid.blocks_sight(world(a + Vector2i(v.x, 0), c)) and Grid.blocks_sight(world(a + Vector2i(0, v.y), c)):
		return false
	return clear(c, a, cell)
