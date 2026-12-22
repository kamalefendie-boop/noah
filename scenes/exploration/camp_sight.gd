extends RefCounted
## Только показ людей, выбор мышью и маска местности. Не даём миру новых
## наблюдений, не меняем угол атаки, обнаружение, знания или память Ноя.

static func active() -> bool:
	return Grid.painted_camp and WorldState.combat.is_empty() and not WorldState.sneak \
			and not WorldState.hidden and not RunState.no_noah


## Направление не входит в ключ кэша кругового обзора. Смена режима — входит.
static func key() -> int:
	return -1 if active() else WorldState.noah_dir


static func clear_path(origin: Vector2i, cell: Vector2i) -> bool:
	var d := cell - origin
	if absi(d.x) == 1 and absi(d.y) == 1:
		if Grid.blocks_sight(origin + Vector2i(d.x, 0)) and Grid.blocks_sight(origin + Vector2i(0, d.y)):
			return false
	return Perception.line_clear(origin, cell)


static func sees_cell(origin: Vector2i, cell: Vector2i) -> bool:
	return Rules.dist(origin, cell) <= Perception.noah_view_range(cell) and clear_path(origin, cell)


static func person(who: String) -> bool:
	if not WorldState.npcs.has(who):
		return false
	if not active():
		return Perception.can_see("noah", who)
	if WorldState.npcs[who].out not in ["", "dead"]:
		return false
	var origin := WorldState.noah_cell()
	var cell := WorldState.person_cell(who)
	return Rules.dist(origin, cell) <= Senses.max_view() and not Perception.bush_hides(origin, cell, false) \
			and sees_cell(origin, cell)


## Растворяем фигуру только на границе дальности. Стена, куст, бой,
## скрытность, уход из мира и скачок на другую сторону карты скрывают сразу.
static func fading(cell: Vector2i) -> bool:
	if not active():
		return false
	var origin := WorldState.noah_cell()
	return Rules.dist(origin, cell) == Perception.noah_view_range(cell) + 1 \
			and not Perception.bush_hides(origin, cell, false) and clear_path(origin, cell)
