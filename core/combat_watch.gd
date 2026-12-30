class_name CombatWatch
## Бой: кто метит в Ноя, провожает его взглядом (решение автора 30.12.2026, #732). После каждого шага Ноя такой
## враг поворачивается к нему: обойти того, кто на тебя смотрит, и ударить в спину нельзя.
## Не следит: метит в другого; занят противником рядом; сбит, лежит или выдохся; Ноя не видит — дым, куст,
## темнота, стена, затаился. Спину свободному противнику ради Ноя не подставит.
## Прогноз (раны, лучшая сторона, удары вслед) спрашивает здесь же, куда враг будет смотреть, когда Ной дойдёт.


## Метит ли uid в Ноя и свободен ли следить за ним, где бы тот ни встал.
static func aims(c: Dictionary, uid: String) -> bool:
	return Combat.active(c, uid) and not Combat.civilian(c, uid) and Combat.opponents(c, uid, Combat.NOAH) \
			and str((c["units"][uid]["plan"] as Dictionary).get("target", "")) == Combat.NOAH \
			and CombatOpen.state(c, uid) == "" and not CombatStrikes.busy(c, uid, Combat.NOAH)


## Следит ли uid за Ноем, пока тот на at, а сам смотрит по dir. bush — видел, как Ной вошёл в этот куст.
static func follows(c: Dictionary, uid: String, at: Vector2i, dir: int, bush: bool = false) -> bool:
	if not aims(c, uid):
		return false
	var from: Vector2i = Combat.pos(c, uid)
	return (bush or not Combat.concealed(c, uid, Combat.NOAH, from, at)) and Combat.see(c, from, dir, at) \
			and not CombatSmoke.lost(c, uid, at)


## Куда uid смотрит, когда Ной перешёл с before на cell.
static func turned(c: Dictionary, uid: String, before: Vector2i, cell: Vector2i, dir: int, bush: bool = false) -> int:
	if not follows(c, uid, before, dir, bush):
		return dir
	var next: int = Rules.dir_towards(Combat.pos(c, uid), cell)
	return dir if next == dir or _bares_back(c, uid, dir, next) else next


## Повернувшись, подставил бы спину или бок тому, кто держит его под ударом.
static func _bares_back(c: Dictionary, uid: String, old: int, dir: int) -> bool:
	return Combat.strikers_on_turn(c, uid, Combat.pos(c, uid), old, dir).any(func(a: String) -> bool: return a != Combat.NOAH)


## Кто сейчас следит за Ноем и куда повернётся после его шага на cell: спрашивать до шага, поворачивать — после.
static func before_step(c: Dictionary, cell: Vector2i) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for uid: String in Combat.unit_ids(c):
		var dir: int = Combat.unit_dir(c, uid)
		var next: int = turned(c, uid, CombatGrid.noah(c), cell, dir)
		if next != dir:
			out[uid] = next
	return out


static func turn(c: Dictionary, to: Dictionary[String, int]) -> void:
	for uid: String in to:
		if Combat.active(c, uid):
			Combat.face_to(c, uid, to[uid])
			CombatUndo.followed(uid, to[uid])


## Куда uid будет смотреть, когда Ной придёт на cell (только прогноз). path — его путь туда; пусто — ближайший.
static func facing(c: Dictionary, uid: String, cell: Vector2i, path: Array[Vector2i] = []) -> int:
	var dir: int = Combat.unit_dir(c, uid)
	var at: Vector2i = CombatGrid.noah(c)
	if cell == at or not is_same(c, WorldState.combat) or not Combat.is_noah_turn() or not aims(c, uid):
		return dir
	var way: Array[Vector2i] = path if not path.is_empty() else CombatNoah.path_for_noah(cell)
	if way.is_empty():
		way = [cell]
	return walk(c, uid, way)[-1]


## Куда uid смотрит после каждого шага Ноя по path (только прогноз).
static func walk(c: Dictionary, uid: String, path: Array[Vector2i]) -> Array[int]:
	var out: Array[int] = []
	var dir: int = Combat.unit_dir(c, uid)
	var at: Vector2i = CombatGrid.noah(c)
	var bush: bool = (c["units"][uid] as Dictionary).get("watching_bush", false)
	for next: Vector2i in path:
		var sees: bool = follows(c, uid, at, dir, bush)
		bush = sees and Grid.in_bush(CombatGrid.world(next, c)) and Combat.see(c, Combat.pos(c, uid), dir, next)
		if sees:
			dir = turned(c, uid, at, next, dir, true)
		out.append(dir)
		at = next
	return out
