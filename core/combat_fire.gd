class_name CombatFire
## Бой: огонь и масло (решение автора 25.12.2026, #638, #643). Лужа, которой коснулся огонь, вспыхивает
## вся сразу: в ней как в рассыпанных углях, а масла больше нет.


## Куда перекинется огонь с этих клеток: они сами и вся лужа, которой они касаются.
static func spread(c: Dictionary, cells: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = cells.duplicate()
	var at: int = 0
	while at < out.size():  # список растёт по ходу: огонь идёт по луже от клетки к клетке
		for k: Variant in c["oil"]:
			var oil: Vector2i = Vector2i(int((k as Array)[0]), int((k as Array)[1]))
			if not out.has(oil) and Rules.dist(out[at], oil) <= 1:
				out.append(oil)
		at += 1
	return out


## Вспыхнет ли масло на этих клетках само: в них или рядом угли, костёр или полная жаровня.
static func catches(c: Dictionary, cells: Array[Vector2i]) -> bool:
	for cell: Vector2i in cells:
		for d: Vector2i in [Vector2i.ZERO] + WorldState.DIRS:
			if CombatPush.fire_at(c, cell + d):
				return true
	return false


## Клетки горят EMBER_TURNS ходов, кто в них — рана, свои тоже (#609).
static func burn(c: Dictionary, cells: Array[Vector2i], source: Vector2i = Vector2i(-1,-1)) -> void:
	# После поджога масло исчезает из расчёта. Для показа и загрузки
	# помним, какие именно угли получились из разлива бочки.
	if c.has("oil_tip") and not c.has("oil_fire"):
		var from := cells.front() as Vector2i if source.x < 0 and not cells.is_empty() else source
		var zone: Array = []
		var near := Vector2i(-1,-1)
		for at: Vector2i in cells:
			if Combat.slick(c,at):
				zone.append([at.x,at.y])
				if near.x < 0 or from.distance_squared_to(at) < from.distance_squared_to(near):
					near = at
		if not zone.is_empty():
			c["oil_field"] = []
			c["oil_fire"] = {"until":int(c.turn)+Combat.EMBER_TURNS,"x":near.x,"y":near.y,"tiles":zone}
	c["oil"] = (c["oil"] as Array).filter(func(k: Array) -> bool: return not cells.has(Vector2i(int(k[0]), int(k[1]))))
	var list: Array = c.get("embers", [])
	for cell: Vector2i in cells:
		if not Combat.embers_at(c, cell):
			list.append([cell.x, cell.y, int(c["turn"]) + Combat.EMBER_TURNS])
	c["embers"] = list
	for id: String in Combat.all(c):
		if Combat.active(c, id) and cells.has(Combat.pos(c, id)):
			CombatStrikes.burn(c, id)
