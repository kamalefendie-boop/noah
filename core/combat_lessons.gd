class_name CombatLessons
extends RefCounted
## Уроки начального боя (#215, #651). В данных боя — combats/*.json → lessons, по порядку:
## {id, how, side, target, thought}. how — что делает Ной: stab — удар рядом, throw — бросок, push — толчок
## туда, где враг откроется, use — предмет на поле, dodge — уворот в чужой ход, spared — не дело, а строка:
## Ноя только что спасли.
## side: у stab и throw — front, back или open (враг открыт сам по себе); у spared — spent (сил не было) или any.
## У dodge ещё wait — строка в ход Ноя, когда остался один этот урок и враг уже идёт к нему.
## target — враг этого боя; без него — любой, кто подходит. У use — предмет с combat_actions, без него — любой:
## урок ждёт, пока предмет накроет врага и не заденет своих. Текущий урок — первый незасчитанный, который можно
## сделать прямо сейчас. Только показ и обучение: мир от уроков не меняется, отметки — в голове
## (Head.prologue_seen, «lesson:<id>»), как у фокусов пролога. Строку пишет CombatHud, куда нажать — Prologue.

const HOWS: Array[String] = ["stab", "throw", "push", "use", "dodge", "spared"]
const SIDES: Dictionary[String, Array] = {"stab": ["front", "back", "open"], "throw": ["front", "back", "open"],
		"push": [""], "use": [""], "dodge": [""], "spared": ["spent", "any"]}
const MARK: String = "lesson:"
## Какая строка «спасли» сейчас и на каком ходу — только показ.
static var _spared: String = ""
static var _spared_turn: int = -1


static func compile(raw: Variant, units: Array, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw == null:
		return out
	if not raw is Array:
		errors.append("%s — lessons: нужен список" % where)
		return out
	var enemies: Array[String] = [""]
	for u: Variant in units:
		if str((u as Dictionary).get("side", "enemy")) == "enemy":
			enemies.append(str((u as Dictionary).get("id", "")))
	var things: Array[String] = [""]
	for o: Dictionary in ArcData.objects():
		if not (o.get("combat_actions", []) as Array).is_empty():
			things.append(str(o["id"]))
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
		var how: String = str(d.get("how", ""))
		if how == "use":
			if not things.has(str(d.get("target", ""))):
				errors.append(at + ": target — предмет с combat_actions")
		elif not enemies.has(str(d.get("target", ""))):
			errors.append(at + ": target — враг этого боя")
		if not HOWS.has(how):
			errors.append(at + ": how бывает " + ", ".join(HOWS))
		elif not SIDES[how].has(str(d.get("side", ""))):
			errors.append(at + ": side бывает «%s»" % ", ".join(SIDES[how]))
		if str(d.get("thought", "")) == "":
			errors.append(at + ": нужна строка thought")
		out.append({"id": id, "target": str(d.get("target", "")), "how": how,
				"side": str(d.get("side", "")), "thought": str(d.get("thought", "")), "wait": str(d.get("wait", ""))})
	return out


static func _list(c: Dictionary) -> Array:
	return (Combat.combats.get(str(c.get("id", "")), {}) as Dictionary).get("lessons", [])


static func done(lesson: Dictionary) -> bool:
	return Head.prologue_seen.has(MARK + str(lesson["id"]))


## Текущий урок этого боя с уже выбранной целью. Встал вопрос об уклонении — урок уворота. В свой ход — первый по
## порядку, который Ной может сделать сейчас (место — в шаге хода), иначе первый по порядку. Пусто — уроков нет.
## Действие потрачено — остаётся только удар по открытому: он и есть урок второго действия (#651).
static func current(c: Dictionary = WorldState.combat) -> Dictionary:
	if c.is_empty() or not bool(c.get("noah", false)):
		return {}
	var asking: bool = str(c.get("phase", "")) == CombatDodge.PHASE
	var first: Dictionary = {}
	var reach: Dictionary = {} if asking else CombatNoah.noah_reach()
	for l: Dictionary in _list(c):
		if not asking and l["how"] == "dodge" and not waiting(c).is_empty():
			break  # враг вот-вот ударит: сперва уворот, что дальше по списку — потом
		if done(l) or l["how"] == "spared" or asking != (l["how"] == "dodge"):
			continue
		if asking:
			return l
		var pick: Dictionary = _pick(c, l, reach)
		if pick.is_empty():
			continue
		var lesson: Dictionary = l.duplicate()
		lesson["target"] = pick["target"]
		if first.is_empty():
			first = lesson
		if pick["near"] and (l["side"] == "open" or not bool(c["acted"])):
			return lesson
	return first


## Кого и откуда: цель урока, до которой ближе; near — встать туда можно этим ходом.
static func _pick(c: Dictionary, l: Dictionary, reach: Dictionary) -> Dictionary:
	var me: Vector2i = CombatGrid.noah(c)
	if l["how"] == "use":
		return _pick_thing(l, reach, me)
	var best: Dictionary = {}
	for uid: String in ([l["target"]] if l["target"] != "" else Combat.unit_ids(c)):
		if not Combat.active(c, uid) or not Combat.opponents(c, Combat.NOAH, uid):
			continue
		var cell: Vector2i = _spot_of(c, l, uid)
		if cell == DeathMark.NO_CELL:
			continue
		var near: bool = cell == me or reach.has(cell)
		var far: int = Rules.dist(me, cell)
		if best.is_empty() or near and not best["near"] or near == best["near"] and far < int(best["far"]):
			best = {"target": uid, "cell": cell, "near": near, "far": far}
	return best


## Предмет, который с доступной клетки накроет врага, никого из своих и не самого Ноя.
static func _pick_thing(l: Dictionary, reach: Dictionary, me: Vector2i) -> Dictionary:
	var best: Dictionary = {}
	for fa: Dictionary in Combat.field_actions():
		if fa["area"] == "" or l["target"] not in ["", fa["object"]]:
			continue
		for cell: Vector2i in [me] + reach.keys():
			var far: int = _steps(me, cell)
			if Grid.metres(CombatGrid.world(cell), fa["cell"]) <= 1 and (best.is_empty() or far < int(best["far"])) \
					and _covers(fa, cell):
				best = {"target": fa["object"], "cell": cell, "near": true, "far": far}
	return best


static func _covers(fa: Dictionary, from: Vector2i) -> bool:
	var c: Dictionary = WorldState.combat
	var cells: Array[Vector2i] = Combat.field_cells(fa["object"], fa["action"], from)
	if fa["area"] == "embers" and cells.has(from):
		return false
	var foe: bool = false
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and cells.has(Combat.pos(c, uid)):
			if not Combat.opponents(c, Combat.NOAH, uid):
				return false
			foe = true
	return foe


## Что Ной сделает с предметом урока: {object, action, label, cell…} из Combat.field_actions; пусто — ничего.
static func thing(lesson: Dictionary) -> Dictionary:
	for fa: Dictionary in Combat.field_actions():
		if fa["object"] == lesson.get("target", ""):
			return fa
	return {}


## Сколько уроков засчитано в этом бою.
static func passed(c: Dictionary = WorldState.combat) -> int:
	var n: int = 0
	for l: Dictionary in _list(c):
		if done(l):
			n += 1
	return n


## Ной сделал (how) с целью uid — до того, как это на ней сказалось; засчитать первый подходящий урок.
## Сторона — по телу цели.
static func note(c: Dictionary, uid: String, how: String) -> void:
	if RunState.building or RunState.simulating:
		return
	for l: Dictionary in _list(c):
		if not done(l) and l["how"] == how and l["target"] in ["", uid] and _side_fits(c, l, uid, CombatGrid.noah(c)):
			Head.prologue_seen.append(MARK + str(l["id"]))
			Head.dirty = true
			return


static func _side_fits(c: Dictionary, l: Dictionary, uid: String, from: Vector2i) -> bool:
	match str(l["side"]):
		"":
			return true
		"open":
			return CombatOpen.state(c, uid) != ""
	return CombatStrikes.side_of(Combat.pos(c, uid), Combat.unit_dir(c, uid), from) == str(l["side"])


## Все дела уроков этого боя сделаны.
static func finished(c: Dictionary = WorldState.combat) -> bool:
	return _list(c).all(func(l: Dictionary) -> bool: return l["how"] == "spared" or done(l))


## Новый бой: строка о спасении из прошлого боя (или прошлой игры) в него не переходит.
static func begin() -> void:
	_spared = ""
	_spared_turn = -1


## Ноя спас тот, кто его прикрывает (noah_guard): строка до конца следующего хода Ноя — чем это кончилось бы.
static func note_spared(c: Dictionary) -> void:
	_spared = ""
	_spared_turn = int(c["turn"])
	var spent: bool = CombatOpen.state(c, Combat.NOAH) == "spent"
	for l: Dictionary in _list(c):
		if l["how"] == "spared" and _spared == "" and (l["side"] == "any" or spent):
			_spared = str(l["thought"])


## Строка Ноя сверху: урок, а сразу после спасения — о нём. Пусто — молчит.
static func thought(c: Dictionary = WorldState.combat) -> String:
	if c.is_empty():
		return ""
	if _spared != "" and int(c["turn"]) - _spared_turn in [0, 1] and not CombatDodge.is_asking():
		return _spared
	var l: Dictionary = current(c)
	if l.is_empty():
		return str(waiting(c).get("wait", ""))
	return l["thought"] if CombatDodge.is_asking() or can_act(l, c) else ""  # дело этого хода сделано — молчит


## Остался один уворот, а враг в этот ход дойдёт до Ноя: лучший ход — подпустить его. Пусто — нет.
static func waiting(c: Dictionary = WorldState.combat) -> Dictionary:
	if c.is_empty() or not Combat.is_noah_turn() or CombatForce.left(c) < int(CombatForce.N["dodge_new"]):
		return {}
	var out: Dictionary = {}
	for l: Dictionary in _list(c):
		if l["how"] == "dodge" and l["wait"] != "" and not done(l):
			out = l
		elif out.is_empty() and not done(l):
			return {}  # до уворота ещё есть чему учить
	if out.is_empty():
		return out
	for uid: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][uid]
		if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid) and str(u["ai"]) != "ranged" and Combat.noah_sees(uid) \
				and Rules.dist(CombatGrid.noah(c), Combat.pos(c, uid)) <= CombatFatigue.moves(c, uid) + CombatStrikes.reach(c, uid):
			return out
	return {}


## Куда встать для текущего урока; NO_CELL — некуда.
static func spot(c: Dictionary = WorldState.combat) -> Vector2i:
	var l: Dictionary = current(c)
	if l.is_empty() or l["how"] == "dodge":
		return DeathMark.NO_CELL
	if l["how"] == "use":
		return _pick(c, l, CombatNoah.noah_reach()).get("cell", DeathMark.NO_CELL)
	return _spot_of(c, l, l["target"])


## Удар — клетка перед лицом цели, за спиной или, по открытому, любая рядом; толчок — клетка, откуда враг во
## что-то влетит (не в своего и не в огонь); бросок — ближайшая к Ною с той стороны, откуда достаёт.
static func _spot_of(c: Dictionary, l: Dictionary, uid: String) -> Vector2i:
	var tc: Vector2i = Combat.pos(c, uid)
	var dir: Vector2i = WorldState.DIRS[Combat.unit_dir(c, uid)]
	var me: Vector2i = CombatGrid.noah(c)
	if l["side"] == "open" and CombatOpen.state(c, uid) == "":
		return DeathMark.NO_CELL
	if l["how"] != "throw":
		# Прямо перед лицом или за спиной, иначе — ближайшая к Ною из подходящих клеток рядом.
		var straight: Vector2i = tc + dir if str(l["side"]) == "front" else tc - dir
		if l["side"] in ["front", "back"] and (straight == me or _free(c, straight)):
			return straight
		var near: Vector2i = DeathMark.NO_CELL
		for d: Vector2i in WorldState.DIRS:
			var cell: Vector2i = tc + d
			if (cell == me or _free(c, cell)) and _side_fits(c, l, uid, cell) \
					and (l["how"] != "push" or _opens(c, uid, cell)) \
					and (near == DeathMark.NO_CELL or _steps(me, cell) < _steps(me, near)):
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
			if not _side_fits(c, l, uid, cell):
				continue
			if not CombatStrikes.can_hit_from(c, cell, tc):
				continue
			var d: int = Rules.dist(me, cell)
			if d < best_d:
				best_d = d
				best = cell
	return best


## Прямая клетка ближе угловой: иначе из двух соседних по порядку берётся дальняя.
static func _steps(a: Vector2i, b: Vector2i) -> int:
	return Rules.dist(a, b) * 100 + absi(a.x - b.x) + absi(a.y - b.y)


static func _opens(c: Dictionary, uid: String, from: Vector2i) -> bool:
	var out: Dictionary = CombatPush.outcome(c, uid, from)
	if not bool(out["open"]) or out["kind"] == CombatPush.FIRE:
		return false
	return out["other"] == "" or Combat.opponents(c, Combat.NOAH, out["other"])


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


## Куда уйти из-под удара по подсказке: где рядом меньше врагов.
static func dodge_cell(c: Dictionary = WorldState.combat) -> Vector2i:
	var best: Vector2i = DeathMark.NO_CELL
	var least: int = 999
	for cell: Vector2i in CombatDodge.cells(c, CombatDodge.striker()):
		var foes: int = 0
		for uid: String in Combat.unit_ids(c):
			if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid) and Rules.dist(cell, Combat.pos(c, uid)) <= 1:
				foes += 1
		if foes < least:
			least = foes
			best = cell
	return best


## Можно ли сейчас делать этот урок действием: первое действие цело, а по открытому — и вторым, за силы.
static func can_act(lesson: Dictionary, c: Dictionary = WorldState.combat) -> bool:
	return not lesson.is_empty() and (not bool(c["acted"]) or lesson["side"] == "open" and Combat.action_ready(c))


## Одна команда игрока, который идёт по подсказкам (для тестов и бота-тестера): встать, повернуться, сделать
## дело урока, ответить на удар; делать нечего — конец хода.
static func tutor_next(c: Dictionary = WorldState.combat) -> String:
	if CombatDodge.is_asking():
		var to: Vector2i = dodge_cell(c)
		return "cdodge:%d,%d" % [to.x, to.y]
	var l: Dictionary = current(c)
	var cell: Vector2i = spot(c)
	if not can_act(l, c) or cell == DeathMark.NO_CELL:
		return "cend"
	var me: Vector2i = CombatGrid.noah(c)
	if cell != me:
		var go: Vector2i = step_to(cell, c)
		return "cend" if go == me else "cmove:%d,%d" % [go.x, go.y]
	var target: String = l["target"]
	if l["how"] == "use":
		return "cuse:%s,%s" % [target, thing(l)["action"]]
	if not Combat.noah_sees(target):
		return "cface:%d" % Rules.dir_towards(me, Combat.pos(c, target))
	match str(l["how"]):
		"stab":
			return "cstab:" + target if Combat.can_stab(target) else "cend"
		"push":
			return "cpush:" + target if CombatPush.can_push(target) else "cend"
	return "cthrow:%s,body,hit" % target
