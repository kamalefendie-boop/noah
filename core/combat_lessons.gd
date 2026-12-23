class_name CombatLessons
extends RefCounted
## Уроки боя (#215; «3. Геймплей» → «Начальный бой»): фокусы пролога в бою. В данных боя —
## combats/*.json → lessons: по порядку {id, target (боец-враг), how (stab — удар рядом, throw — бросок),
## side (front — спереди, back — со спины), thought (строка Ноя)}. Текущий урок — первый
## незасчитанный, чья цель ещё в бою; засчитывается, когда Ной ударил этой цели этим способом с этой
## стороны. Только показ и обучение: мир от уроков не меняется, отметки — в голове
## (Head.prologue_seen, «lesson:<id>»), как у фокусов пролога. Интерфейс — CombatHud.

const HOWS: Array[String] = ["stab", "throw"]
const SIDES: Array[String] = ["front", "back"]
const MARK: String = "lesson:"


static func compile(raw: Variant, units: Array, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw == null:
		return out
	if not raw is Array:
		errors.append("%s — lessons: нужен список" % where)
		return out
	var enemies: Array[String] = []
	for u: Variant in units:
		if str((u as Dictionary).get("side", "enemy")) == "enemy":
			enemies.append(str((u as Dictionary).get("id", "")))
	var ids: Array[String] = []
	for l: Variant in raw:
		if not l is Dictionary:
			errors.append("%s — lessons: урок — словарь" % where)
			continue
		var d: Dictionary = l
		var id: String = str(d.get("id", ""))
		var at: String = "%s — урок %s" % [where, id]
		if id == "" or ids.has(id):
			errors.append(at + ": пустой или повторный id")
			continue
		ids.append(id)
		if not enemies.has(str(d.get("target", ""))):
			errors.append(at + ": target — враг этого боя")
		if not HOWS.has(str(d.get("how", ""))):
			errors.append(at + ": how бывает " + ", ".join(HOWS))
		if not SIDES.has(str(d.get("side", ""))):
			errors.append(at + ": side бывает " + ", ".join(SIDES))
		if str(d.get("thought", "")) == "":
			errors.append(at + ": нужна строка thought")
		out.append({"id": id, "target": str(d.get("target", "")), "how": str(d.get("how", "")),
				"side": str(d.get("side", "")), "thought": str(d.get("thought", ""))})
	return out


static func _list(c: Dictionary) -> Array:
	return (Combat.combats.get(str(c.get("id", "")), {}) as Dictionary).get("lessons", [])


static func done(lesson: Dictionary) -> bool:
	return Head.prologue_seen.has(MARK + str(lesson["id"]))


## Текущий урок этого боя: из незасчитанных, чья цель ещё в бою, — тот, что Ной может сделать прямо
## сейчас (его место в шаге хода; первым по порядку), иначе первый по порядку. Пусто — уроков нет.
## По одной цели уроки идут по порядку (#403): у гоблина 2 раны — сперва в лицо, потом добить со
## спины; удар со спины раньше времени убил бы цель следующего урока.
static func current(c: Dictionary = WorldState.combat) -> Dictionary:
	if c.is_empty() or not bool(c.get("noah", false)):
		return {}
	var first: Dictionary = {}
	var reach: Dictionary = CombatNoah.noah_reach()
	var waiting: Dictionary = {}  # цель, у которой есть незасчитанный урок раньше
	for l: Dictionary in _list(c):
		if done(l) or not Combat.active(c, str(l["target"])):
			continue
		if waiting.has(str(l["target"])):
			continue
		waiting[str(l["target"])] = true
		if first.is_empty():
			first = l
		var cell: Vector2i = _spot_of(c, l)
		if cell != DeathMark.NO_CELL and (cell == CombatGrid.noah(c) or reach.has(cell)):
			return l
	return first


## Сколько уроков засчитано в этом бою.
static func passed(c: Dictionary = WorldState.combat) -> int:
	var n: int = 0
	for l: Dictionary in _list(c):
		if done(l):
			n += 1
	return n


## Ной ударил (how) цель uid; засчитать текущий урок, если совпал. Сторона — по телу цели.
static func note(c: Dictionary, uid: String, how: String) -> void:
	if RunState.building or RunState.simulating:
		return
	var l: Dictionary = current(c)
	if l.is_empty() or str(l["target"]) != uid or str(l["how"]) != how:
		return
	var side: String = CombatStrikes.side_of(Combat.pos(c, uid), Combat.unit_dir(c, uid), CombatGrid.noah(c))
	if side == str(l["side"]):
		Head.prologue_seen.append(MARK + str(l["id"]))
		Head.dirty = true


## Куда встать для текущего урока: удар — клетка перед лицом цели или за спиной; бросок — ближайшая
## к Ною клетка с той стороны, откуда достаёт бросок. NO_CELL — места нет.
static func spot(c: Dictionary = WorldState.combat) -> Vector2i:
	var l: Dictionary = current(c)
	if l.is_empty():
		return DeathMark.NO_CELL
	return _spot_of(c, l)


static func _spot_of(c: Dictionary, l: Dictionary) -> Vector2i:
	var uid: String = str(l["target"])
	var tc: Vector2i = Combat.pos(c, uid)
	var dir: Vector2i = WorldState.DIRS[Combat.unit_dir(c, uid)]
	var me: Vector2i = CombatGrid.noah(c)
	if str(l["how"]) == "stab":
		# Прямо перед лицом или за спиной, иначе — ближайшая к Ною из клеток той же стороны рядом.
		var straight: Vector2i = tc + dir if str(l["side"]) == "front" else tc - dir
		if straight == me or _free(c, straight):
			return straight
		var near: Vector2i = DeathMark.NO_CELL
		for d: Vector2i in WorldState.DIRS:
			var cell: Vector2i = tc + d
			if (cell == me or _free(c, cell)) \
					and CombatStrikes.side_of(tc, Combat.unit_dir(c, uid), cell) == str(l["side"]) \
					and (near == DeathMark.NO_CELL or Rules.dist(me, cell) < Rules.dist(me, near)):
				near = cell
		return near
	var best: Vector2i = DeathMark.NO_CELL
	var best_d: int = 999
	var r: int = CombatGrid.cells(CombatStrikes.THROW_RANGE, c)
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell: Vector2i = tc + Vector2i(dx, dy)
			if cell == tc or not _free(c, cell) and cell != me:
				continue
			if CombatStrikes.side_of(tc, Combat.unit_dir(c, uid), cell) != str(l["side"]):
				continue
			if not CombatStrikes.can_hit_from(c, cell, tc):
				continue
			var d: int = Rules.dist(me, cell)
			if d < best_d:
				best_d = d
				best = cell
	return best


static func _free(c: Dictionary, cell: Vector2i) -> bool:
	if not CombatGrid.walkable(cell, c) or not Rules.in_zone(CombatGrid.world(cell, c), str(c["zone"])):
		return false  # за краем места боя — уже уход, а не урок
	for u: Variant in (c["units"] as Dictionary):
		if Combat.active(c, str(u)) and Combat.pos(c, str(u)) == cell:
			return false
	return true


## Клетка, куда Ной может встать этим ходом на пути к cell: она сама или ближайшая к ней. Некуда — его же.
static func step_to(cell: Vector2i, c: Dictionary = WorldState.combat) -> Vector2i:
	var reach: Dictionary = CombatNoah.noah_reach()
	if reach.has(cell):
		return cell
	var go: Vector2i = CombatGrid.noah(c)
	var best: int = 999
	for r: Variant in reach:
		if Rules.dist(r, cell) < best:
			best = Rules.dist(r, cell)
			go = r
	return go


## Что сделает игрок, который идёт по подсказке урока (для тестов и бота-тестера): дойти до клетки
## урока (или как можно ближе) и ударить, если дошёл. Пусто — урока нет или места нет.
static func tutor_commands(c: Dictionary = WorldState.combat) -> Array[String]:
	var out: Array[String] = []
	var l: Dictionary = current(c)
	var cell: Vector2i = spot(c)
	if l.is_empty() or cell == DeathMark.NO_CELL:
		return out
	var me: Vector2i = CombatGrid.noah(c)
	if cell != me:
		var go: Vector2i = step_to(cell, c)
		out.append("cmove:%d,%d" % [go.x, go.y])
		if go != cell:
			return out
	var target: String = str(l["target"])
	if str(l["how"]) == "stab":
		out.append("cstab:" + target)
	else:
		out.append("cface:%d" % Rules.dir_towards(cell, Combat.pos(c, target)))
		out.append("cthrow:%s,body,hit" % target)
	return out
