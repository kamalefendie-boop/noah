class_name CombatSmoke
## Бой: дым как обман (решение автора 25.12.2026, #638, #644). Кто потерял Ноя в дыму, не видит, как тот
## подошёл, — и открыт для удара; ищет там, где видел в последний раз. Слепит обоих: в дыму Ной не
## узнаёт замахов и не может отдышаться. Дым — любой: горшок, костерок, котёл.
## «Потерял» — ключ blinded у бойца: есть, только пока это так.


## Стоит ли боец в самом дыму.
static func inside(c: Dictionary, id: String) -> bool:
	return Combat.smoke_between(c, Combat.pos(c, id), Combat.pos(c, id))


## Закрывает ли дым одного от другого. Вплотную видно и в дыму.
static func hides(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return Rules.dist(a, b) > 1 and Combat.smoke_between(c, a, b)


## Ной на новой клетке или дым только что лёг: кто его потерял и кто снова видит. Ной вплотную ничего
## не меняет: вынырнул из дыма у самого плеча — заметить не успели.
static func watch(c: Dictionary) -> void:
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		if not Combat.active(c, uid) or not Combat.opponents(c, uid, Combat.NOAH):
			u.erase("blinded")
		else:
			_mark(u, _blind(c, uid, CombatGrid.noah(c), u.has("blinded")))


## Черёд бойца: осмотрелся — Ной рядом или дыма между ними нет.
static func look_round(c: Dictionary, uid: String) -> void:
	if not hides(c, Combat.pos(c, uid), CombatGrid.noah(c)):
		(c["units"][uid] as Dictionary).erase("blinded")


static func _mark(u: Dictionary, blind: bool) -> void:
	if blind:
		u["blinded"] = true
	else:
		u.erase("blinded")


static func _blind(c: Dictionary, uid: String, at: Vector2i, was: bool) -> bool:
	return was if Rules.dist(Combat.pos(c, uid), at) <= 1 else hides(c, Combat.pos(c, uid), at)


## Не увидит ли боец Ноя на клетке at: сейчас или если тот дойдёт туда своим путём. Прогноз удара и сам
## удар спрашивают здесь.
static func lost(c: Dictionary, uid: String, at: Vector2i) -> bool:
	var blind: bool = (c["units"][uid] as Dictionary).has("blinded")
	if at == CombatGrid.noah(c) or (c["smoke"] as Array).is_empty() and not blind:
		return blind
	for cell: Vector2i in CombatNoah.path_for_noah(at):
		blind = _blind(c, uid, cell, blind)
	return blind


## Удар Ноя выдаёт: кто знал о нём, знает теперь, где он.
static func reveal(c: Dictionary) -> void:
	var at: Vector2i = CombatGrid.noah(c)
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		u.erase("blinded")
		if Combat.active(c, uid) and Combat.opponents(c, uid, Combat.NOAH) and (u["seen"] as Dictionary).has(Combat.NOAH):
			u["seen"][Combat.NOAH] = [at.x, at.y]
