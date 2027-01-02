extends Node
## Восприятие и подозрение (раздел 9). Одна функция can_see / can_hear для всех.
## Считается на шагах мира, без физики: конус по взгляду, луч по клеткам сетки.

## Для интерфейса: волны звука, подслушанные реплики, поимки.
signal noise_made(cell: Vector2i, radius: int)
## Для показа: по одному goto нельзя отличить поиск от поручения или доноса.
signal search_started(who: String, cell: Vector2i, reason: String)
signal spotted(who: String)
## «Пуганый»: Ной вздрогнул от шума и уронил вещь (для интерфейса).
signal startled(item: String)
signal overheard(who: String, text: String)
signal caught(who: String, what: String)
## Нашли тело (для интерфейса и журнала событий).
signal body_found(finder: String, victim: String)
## Шаги людей, которые слышит Ной (только для показа: волны вне конуса). Мир о них не знает.
signal footstep(cell: Vector2i, radius: int)

## Половина угла конуса — 60°: cos = 0,5. Дальше 30° от взгляда — край глаза (senses.json).
const VIEW_COS: float = 0.5
## Дальность по свету — senses.json → view (Senses.view_for); констант для тестов нет (аудит В10).
## Спрятавшегося видно только вплотную — senses.json → view.hidden (Senses.hidden_view(), и в бою, В4).
## Числа ниже — data/tuning.json (Tuning, аудит В5).
## Подслушивание: целиком / обрывками; пока Ной стоит и ничего не делает — дальше (отдельной
## кнопки «подслушивать» нет, решение автора, аудит 11.12, М6).
static var HEAR_FULL: int = 3
static var HEAR_FRAGMENT: int = 7
static var HEAR_BONUS_EAVESDROP: int = 3
## На сколько метров дальше слышно того, кто кричит на весь лагерь (реплика loud, зов; #756).
static var SHOUT: int
## Шум шагов в мире и в бою — senses.json (Senses.step_noise, В4).
## «Пуганый»: громкий шум (радиус не меньше LOUD) не дальше JUMPY_NEAR клеток от Ноя —
## Ной вздрагивает и роняет то, что держит в руках. Свой шум его не пугает.
static var LOUD: int = 5
static var JUMPY_NEAR: int = 3
static var ALERT_MINUTES: int = 10
static var INVESTIGATE_MINUTES: int = 5

## Доступ зон: зона -> {access, rules [{if, access}], lit, lit_if}.
var zone_access_data: Dictionary = {}
## Шумы, на которые люди ещё не отозвались, — WorldState.noises (часть мира: шум, сделанный после
## Perception.on_step, ждёт следующего шага и переживает сохранение; аудит 11.12, Д2).


func load_arc(errors: Array[String]) -> void:
	_danger_key = []
	_danger_cache = {}
	_zone_region = Rect2i()
	_zone_masks = PackedInt64Array()
	zone_access_data = {}
	Witnesses.load_arc(errors)
	var zones: Dictionary = ArcData.zones()
	var rooms: Dictionary = (ArcData.load_json("map.json") as Dictionary).get("rooms", {})
	Catches.load_arc(errors)
	for z: Variant in zones:
		var zd: Dictionary = zones[z]
		var where: String = "zones.json: %s" % z
		var access: String = str(zd.get("access", "allowed"))
		if not ["allowed", "suspicious", "forbidden"].has(access):
			errors.append("%s — access бывает allowed, suspicious или forbidden" % where)
		var rules: Array = []
		for r: Variant in zd.get("access_rules", []):
			var rd: Dictionary = r
			if not ["allowed", "suspicious", "forbidden"].has(str(rd.get("access", ""))):
				errors.append("%s access_rules — access бывает allowed, suspicious или forbidden" % where)
			rules.append({"if": Rules.compile_world_conditions(rd.get("if", []), where, errors), "access": str(rd.get("access", access))})
		zone_access_data[str(z)] = {
			"access": access,
			"rules": rules,
			"lit": bool(zd.get("lit", false)),
			"lit_if": Rules.compile_world_conditions(zd.get("lit_if", []), where + " lit_if", errors) if zd.has("lit_if") else [],
			"has_lit_if": zd.has("lit_if"),
			"cover": bool(zd.get("cover", false)),
			"stash": bool(zd.get("stash", false)),
			"hideout": bool(zd.get("hideout", false)),
			"thought": str(zd.get("thought", "")),
			"owners": _zone_codes(zd.get("owners", []), ArcData.npcs(), where + " owners — нет человека", errors),
			"pass_items": _zone_codes(zd.get("pass_items", []), ArcData.items(), where + " pass_items — нет вещи", errors),
			"refuge": bool(zd.get("refuge", false)),
			"inside": _floor_of(str(zd.get("inside", "")), rooms, where, errors),
		}


## Пол постройки, к которой привязан доступ места (zones.json → inside, карта → rooms): двор вокруг
## палатки — просто лагерь (отыгрыш 23.12.2026, #506: ловили за то, что прошёл мимо). Нет — всё место.
static func _floor_of(id: String, rooms: Dictionary, where: String, errors: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	if id == "":
		return out
	if not rooms.has(id):
		errors.append("%s inside — нет постройки «%s» на карте" % [where, id])
	for c: Variant in rooms.get(id, []):
		out[Vector2i(int(c[0]), int(c[1]))] = true
	return out


## Действует ли доступ места в этой клетке.
func zone_covers(cell: Vector2i, zone: String) -> bool:
	var inside: Dictionary = (zone_access_data.get(zone, {}) as Dictionary).get("inside", {})
	return inside.has(cell) if not inside.is_empty() else Rules.in_zone(cell, zone)


static func _zone_codes(list: Variant, known: Dictionary, what: String, errors: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for c: Variant in (list as Array):
		if not known.has(str(c)):
			errors.append("%s «%s»" % [what, c])
			continue
		out.append(str(c))
	out.sort()
	return out


## Слово языка условий: hands:вещь — Ной держит эту вещь в руках (не в карманах).
static func register_words() -> void:
	Rules.register_check_word("hands", _compile_hands, _check_hands)


static func _compile_hands(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if not ArcData.items().has(arg):
		errors.append("%s — нет вещи «%s»" % [at, arg])
		return {}
	return {"k": "hands", "item": arg}


static func _check_hands(c: Dictionary) -> bool:
	return str(WorldState.items.get("hands", "")) == str(c["item"])


# --- зрение и слух --------------------------------------------------------

## Человек на месте: в строю (не выбыл и не убит) и не спит. Для лжи и разговоров рядом.
func present(who: String) -> bool:
	return _active(who)


func _active(who: String) -> bool:
	if who == "noah":
		return not RunState.no_noah  # «мир без Ноя» (#303): Ноя нет на месте
	var n: Dictionary = WorldState.npcs[who]
	return str(n["out"]) == "" and int((n["states"] as Dictionary)["awake"]) == 1


## Видит ли a того, кто стоит в клетке b (или человека b).
func can_see(a: String, b: String) -> bool:
	if not _active(a) or RunState.no_noah and b == "noah":
		return false
	# Выбывшего (ушёл, бежал, похищен, схвачен) в мире нет; убитый лежит телом и виден.
	if b != "noah" and not ["", "dead"].has(str(WorldState.npcs[b]["out"])):
		return false
	var pa: Vector2i = WorldState.person_cell(a)
	var pb: Vector2i = WorldState.person_cell(b)
	# Дальше самой большой дальности не видно при любом свете — без расчёта света (скорость, #255).
	if Grid.metres(pa, pb) > Senses.max_view():
		return false
	if b == "noah" and (WorldState.hidden or frozen()) and Grid.metres(pa, pb) > Senses.hidden_view():
		return false
	# Сонному Ною конус короче, спящий не видит ничего (раздел 12).
	if a == "noah" and pa != pb and Grid.metres(pa, pb) > noah_view_range(pb):
		return false
	if bush_hides(pa, pb, b == "noah"):
		return false
	if b == "noah" and crouched_behind_cover(pa, pb):
		return false
	return noah_sees_cell(pb) if a == "noah" else can_see_cell(pa, WorldState.person_dir(a), pb)


## У Ноя в пределах 1,5 м видны семь соседних клеток. Прямо за спиной остаётся слепая зона.
## Не расширяем конус чужого взгляда или сектор удара самого Ноя.
func noah_sees_cell(cell: Vector2i, light_key: String = "", penalty: int = -1) -> bool:
	var origin := WorldState.noah_cell()
	var offset := cell - origin
	if offset == Vector2i.ZERO or Grid.metres(origin, cell) > 1:
		return can_see_cell(origin, WorldState.noah_dir, cell, false, light_key)
	var straight: bool = offset.x == 0 or offset.y == 0 or absi(offset.x) == absi(offset.y)
	if straight and offset.sign() == -WorldState.DIRS[WorldState.noah_dir] or noah_view_range(cell, penalty, light_key) < 1:
		return false
	if absi(offset.x) == 1 and absi(offset.y) == 1:
		if Grid.blocks_sight(origin + Vector2i(offset.x, 0)) and Grid.blocks_sight(origin + Vector2i(0, offset.y)):
			return false
	return line_clear(origin, cell)


## Укрытие (#440): Ной крадётся (пригнулся), а между ним и смотрящим вплотную к Ною — низкая
## преграда (бочка, телега, поленница: через неё видно стоящего, Grid.blocks_sight). Со стороны
## преграды его не видно; вплотную — видно.
func crouched_behind_cover(observer: Vector2i, cell: Vector2i) -> bool:
	if not WorldState.sneak or Grid.metres(observer, cell) <= 1:
		return false
	var last: Vector2i = _cell_before(observer, cell)
	return Grid.astar.is_point_solid(last) and not Grid.blocks_sight(last)


## Клетка луча (тот же Брезенхем, что line_clear) прямо перед концом.
func _cell_before(a: Vector2i, b: Vector2i) -> Vector2i:
	# По главной оси всегда шаг. По малой — только при наклоне больше 1/2:
	# при равенстве Брезенхем делает его раньше. Не обходим весь луч второй раз.
	var d: Vector2i = b - a
	return b - Vector2i(signi(d.x) if 2 * absi(d.x) > absi(d.y) else 0,
			signi(d.y) if 2 * absi(d.y) > absi(d.x) else 0)


## Погас огонь-предмет (Ной залил или задул, #440): кто видел огонь или стоял в его свете, замечает,
## что стало темно, и идёт глянуть (не в бою). before — Senses.object_lights_lit() до действия.
func lights_changed(before: Array[bool], s: int) -> void:
	var now: Array[bool] = Senses.object_lights_lit()
	var srcs: Array[Dictionary] = Senses.object_lights()
	for i: int in range(mini(before.size(), now.size())):
		if not before[i] or now[i]:
			continue
		var cell: Vector2i = srcs[i]["cell"]
		for code: String in ArcData.npc_codes():
			if not _active(code) or _in_fight(code):
				continue
			var at: Vector2i = WorldState.person_cell(code)
			var d: int = Grid.metres(at, cell)
			var in_light: bool = d <= int(srcs[i]["dim"])
			var saw: bool = d <= Senses.max_view() and _facing(at, WorldState.person_dir(code), cell) \
					and line_clear(at, cell)
			if not (in_light or saw):
				continue
			if Faces.has_trait(code, "fears_dark"):
				_to_light(code, s)  # «Боится темноты» (#440): уходит к свету, проверять не идёт
			else:
				investigate(code, cell, s, "dark")


## Уйти к ближайшей клетке со светом (не темнее полумрака), не дальше 12 клеток, и постоять там
## search_minutes; рядом света нет — остаться и насторожиться.
func _to_light(code: String, s: int) -> void:
	Faces.showed(code, "fears_dark")
	var n: Dictionary = WorldState.npcs[code]
	(n["states"] as Dictionary)["alert"] = 1
	n["alert_until"] = maxi(int(n["alert_until"]), s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE)
	var from: Vector2i = WorldState.person_cell(code)
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if Senses.light_at(c) >= Senses.DIM:
			var walk: int = int(Grid.STEPS_PER_CELL["walk"]) * Grid.metres(from, c) * 2
			n["goto"] = [c.x, c.y, s + walk + Senses.steps("search_minutes")]
			n["entry"] = -3
			search_started.emit(code, c, "dark")
			return
		if Grid.metres(c, from) >= 12:
			continue
		for d: Vector2i in WorldState.DIRS:
			var nxt: Vector2i = c + d
			if not seen.has(nxt) and Grid.is_walkable(nxt):
				seen[nxt] = true
				queue.append(nxt)


func _in_fight(code: String) -> bool:
	return WorldState.combat.has("units") and (WorldState.combat["units"] as Dictionary).has(code)


## Клетка в конусе взгляда (120°), без учёта дальности и света.
func _facing(from: Vector2i, dir: int, cell: Vector2i) -> bool:
	if from == cell:
		return true
	var f: Vector2i = WorldState.DIRS[dir]
	var v: Vector2i = cell - from
	var dot: int = f.x * v.x + f.y * v.y
	return dot > 0 and 4 * dot * dot >= (f.x * f.x + f.y * f.y) * (v.x * v.x + v.y * v.y)


## Листва скрывает фигуру в клетке, но не закрывает обзор всех клеток за ней.
func bush_hides(observer: Vector2i, cell: Vector2i, noah: bool) -> bool:
	if not Grid.in_bush(cell):
		return false
	var still := noah and WorldState.sneak and WorldState.path.is_empty() and WorldState.busy_action == ""
	return Grid.metres(observer, cell) > (1 if still else 3)


## Дальность взгляда Ноя до клетки с учётом сна (Body.view_minus).
func noah_view_range(cell: Vector2i, penalty: int = -1, light_key: String = "") -> int:
	return maxi(0, view_range(cell, false, light_key) - (Body.view_minus() if penalty < 0 else penalty))


## Увидит ли человек Ноя, если тот окажется в клетке (для конусов; Ной в том же виде, что сейчас:
## крадётся ли, стоит ли, занят ли). Те же правила, что can_see: свет клетки, край глаза, стены,
## кусты, «Замереть». В клетке Ноя — ровно can_see. Мир не меняет.
func sees_noah_at(who: String, cell: Vector2i) -> bool:
	if cell == WorldState.noah_cell():
		return can_see(who, "noah")
	if not _active(who) or RunState.no_noah:
		return false
	var origin: Vector2i = WorldState.person_cell(who)
	var dir: int = WorldState.person_dir(who)
	if Grid.metres(origin, cell) > Senses.max_view() or not _facing(origin, dir, cell):
		return false
	return _preview_visible(origin, dir, cell, _can_freeze(), _stealth_cut(), "")


func _can_freeze() -> bool:
	return WorldState.sneak and WorldState.path.is_empty() and WorldState.busy_action == "" and Head.skill_rank("stealth") >= 1


## Клетка уже в секторе взгляда. Свет нужен и для «Замереть», и для дальности.
func _preview_visible(origin: Vector2i, dir: int, cell: Vector2i, still: bool, cut: int, light_key: String) -> bool:
	var d: int = Grid.metres(origin, cell)
	var level: int = Senses.light_at(cell, light_key)
	if still and d > Senses.hidden_view() and level < Senses.BRIGHT:
		return false
	if not _within_reach(origin, dir, cell, d, _reach(level, cut)):
		return false
	if bush_hides(origin, cell, true) or crouched_behind_cover(origin, cell):
		return false
	return origin == cell or line_clear(origin, cell)


## Чем грозит, что человек увидит Ноя в клетке (для цвета конуса): DANGER_NONE — видит, но ему всё
## равно; DANGER_NOTICE — заметит (подозрительное место: стоять нельзя, слоняться дольше порога нельзя);
## DANGER_CATCH — поймает (запретное место, подозрительное дело в руках). -1 — не увидит. Те же правила,
## что _violation, но для любой клетки; доносчицы — как ловящие (когда закладывают, игрок узнаёт сам).
const DANGER_NONE: int = 0
const DANGER_NOTICE: int = 1
const DANGER_CATCH: int = 2


## memo — доступ по набору мест (карта опасности спрашивает сотни клеток с одним набором, #463).
func danger_at(who: String, cell: Vector2i, memo: Variant = null) -> int:
	if not sees_noah_at(who, cell):
		return -1
	var fixed: int = _fixed_danger(who)
	return fixed if fixed >= 0 else _zone_danger(who, cell, memo)


## Не зависит от клетки. Отрицательный ответ означает, что нужны правила места.
func _fixed_danger(who: String) -> int:
	if Hunts.holds(who):
		return DANGER_CATCH
	if Relations.avoids(who):
		return DANGER_NONE
	if WorldState.busy_action != "" and Actions.is_suspicious_to(WorldState.busy_action, who):
		return DANGER_CATCH
	return -1


func _zone_danger(who: String, cell: Vector2i, memo: Variant) -> int:
	var acc: Dictionary = access_info_at(cell) if memo == null else _access_by_zones(cell, memo)
	var access: String = str(acc["access"])
	if access == "allowed":
		return DANGER_NONE
	var standing: bool = WorldState.path.is_empty()
	if Catches.catches_in(who, str(acc["zone"]), access):
		return DANGER_CATCH if access == "forbidden" or standing else DANGER_NOTICE
	if access == "suspicious" and not _observed(who, "zone:" + str(acc["zone"])):
		return DANGER_NOTICE
	return DANGER_NONE


## Цвет конуса по клеткам вокруг человека: {клетка: DANGER_*}, только те, где он увидит Ноя.
## Для показа и подсказки. Сбрасывается при смене шага, света, состояния Ноя или наблюдателя.
var _danger_cache: Dictionary = {}
var _danger_key: Array = []
## Границы зон постоянны до загрузки следующей карты. Один int на клетку, −1 — ещё не смотрели.
var _zone_masks: PackedInt64Array = PackedInt64Array()
var _zone_region: Rect2i


## Доступ зависит только от того, в каких местах клетка: один расчёт на набор.
func _access_by_zones(cell: Vector2i, memo: Dictionary) -> Dictionary:
	var region: Rect2i = Grid.astar.region
	if zone_access_data.size() > 63 or not region.has_point(cell):
		return access_info_at(cell)  # знаковый бит зарезервирован
	if _zone_region != region:
		_zone_region = region
		_zone_masks.resize(region.get_area())
		_zone_masks.fill(-1)
	var offset: Vector2i = cell - region.position
	var index: int = offset.y * region.size.x + offset.x
	var key: int = _zone_masks[index]
	if key == -1:
		key = 0
		var bit: int = 1
		for z: Variant in zone_access_data:
			if zone_covers(cell, str(z)):
				key |= bit
			bit <<= 1
		_zone_masks[index] = key
	# Сам доступ (тревога, пропуск, хозяин на месте) живёт только в пределах одного обхода.
	if not memo.has(key):
		memo[key] = access_info_at(cell)
	return memo[key]


func danger_map(who: String) -> Dictionary:
	var light_key: String = Senses.static_light_key()
	var key: Array = [WorldState.step, WorldState.noah_x, WorldState.noah_y, WorldState.sneak,
			WorldState.path.is_empty(), WorldState.busy_action, WorldState.hidden,
			Head.skill_rank("stealth"), str(WorldState.items.get("hands", "")), Hunts.hunter(),
			RunState.no_noah, Senses.view_light_key(light_key)]
	if key != _danger_key:
		_danger_key = key
		_danger_cache = {}
	var origin: Vector2i = WorldState.person_cell(who)
	var dir: int = WorldState.person_dir(who)
	var active: bool = _active(who) and not RunState.no_noah
	var pose: Array = [origin, dir, active]
	if _danger_cache.has(who) and _danger_cache[who].pose == pose:
		return _danger_cache[who].cells
	var out: Dictionary = {}
	if active:
		var still: bool = _can_freeze()
		var cut: int = _stealth_cut()
		var fixed: int = _fixed_danger(who)
		var noah: Vector2i = WorldState.noah_cell()
		var memo: Dictionary = {}
		var area: Rect2i = Grid.astar.region.intersection(Rect2i(origin, Vector2i.ONE).grow(Grid.cells(Senses.max_view())))
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				var cell: Vector2i = Vector2i(x, y)
				if not _facing(origin, dir, cell):
					continue  # вне конуса не увидит — без расчёта света (#463)
				if cell == noah:
					if not can_see(who, "noah"):
						continue
				elif not _preview_visible(origin, dir, cell, still, cut, light_key):
					continue
				out[cell] = fixed if fixed >= 0 else _zone_danger(who, cell, memo)
	_danger_cache[who] = {"pose": pose, "cells": out}
	return out


## «Замереть» (скрытность 1): крадётся, стоит и ничего не делает не на свету — виден только вплотную,
## даже в чужом конусе.
func frozen() -> bool:
	return _can_freeze() and Senses.light_at(WorldState.noah_cell()) < Senses.BRIGHT


func can_see_cell(from: Vector2i, dir: int, cell: Vector2i, preview_noah: bool = false, light_key: String = "") -> bool:
	if from == cell:
		return true
	if not _facing(from, dir, cell):
		return false
	var d: int = Grid.metres(from, cell)
	var reach: int = view_range(cell, preview_noah, light_key)
	return _within_reach(from, dir, cell, d, reach) and line_clear(from, cell)


func _within_reach(from: Vector2i, dir: int, cell: Vector2i, d: int, reach: int) -> bool:
	# Краем глаза видно ближе (senses.json → edge_divisor).
	return d <= reach and (d <= maxi(1, reach / Senses.edge_divisor) or in_center(from, dir, cell))


## Клетка прямо перед взглядом — не дальше 30° от него: 4·dot² ≥ 3·|f|²·|v|².
func in_center(from: Vector2i, dir: int, cell: Vector2i) -> bool:
	if from == cell:
		return true
	var f: Vector2i = WorldState.DIRS[dir]
	var v: Vector2i = cell - from
	var dot: int = f.x * v.x + f.y * v.y
	return dot > 0 and 4 * dot * dot >= 3 * (f.x * f.x + f.y * f.y) * (v.x * v.x + v.y * v.y)


## Дальность взгляда до клетки — по свету в ней (Senses.light_at: светло, полумрак, темно).
## Ноя («Скрытность»): разглядят на skills.json → stealth.numbers.view_cells клеток короче за ступень,
## но не короче, чем из-за укрытия (senses.json → view.hidden). Конусы на земле берут это отсюда же.
func view_range(cell: Vector2i, preview_noah: bool = false, light_key: String = "") -> int:
	var cut: int = _stealth_cut() if preview_noah or cell == WorldState.noah_cell() else 0
	return _reach(Senses.light_at(cell, light_key), cut)


func _stealth_cut() -> int:
	return roundi(Growth.per_rank("stealth", "view_cells"))


func _reach(level: int, cut: int) -> int:
	var reach: int = Senses.view_for(level)
	return maxi(mini(reach, Senses.hidden_view()), reach - cut) if cut > 0 else reach


## Зона освещена целиком (zones.json → lit / lit_if) — для света по клеткам (Senses).
func zone_lit(z: String) -> bool:
	var zd: Dictionary = zone_access_data.get(z, {})
	if zd.is_empty():
		return false
	if bool(zd["has_lit_if"]):
		return Rules.check(zd["lit_if"])
	return bool(zd["lit"])


## Между концами луча по клеткам (Брезенхем) нет высоких препятствий.
func line_clear(a: Vector2i, b: Vector2i) -> bool:
	if not Actions.object_closes.is_empty() and _flap_between(a, b):
		return false
	var x: int = a.x
	var y: int = a.y
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	while true:
		if x == b.x and y == b.y:
			return true
		if not (x == a.x and y == a.y) and Grid.blocks_sight(Vector2i(x, y)):
			return false
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return true


## Слышит ли: шумное место глушит звук — у того, кто шумит, или у того, кто слушает
## (что громче; senses.json, zones.json → ambient).
func can_hear(listener: String, cell: Vector2i, radius: int) -> bool:
	if not _active(listener):
		return false
	return heard_from(WorldState.person_cell(listener), cell, radius)


func heard_from(at: Vector2i, cell: Vector2i, radius: int) -> bool:
	return Grid.metres(at, cell) <= radius - maxi(Senses.ambient_at(cell), Senses.ambient_at(at))


# --- шум ------------------------------------------------------------------

## Забыть шумы, на которые ещё не отозвались (тесты).
func clear_step() -> void:
	WorldState.noises.clear()


## Шум в этом шаге. distract — отвлекающий (люди идут проверить). Люди отзываются на него в
## Perception.on_step этого шага, а если он сделан позже (поимка, бой) — следующего.
## Шаг Ноя в куст не крадучись шуршит. Пока маршрут продолжается, звук шага даёт on_step;
## на последней клетке маршрута — здесь (вызов из списка систем сразу после шага Ноя).
func bush_rustle(from: Vector2i) -> void:
	var cell: Vector2i = WorldState.noah_cell()
	if cell == from or not Grid.in_bush(cell) or WorldState.sneak or not WorldState.path.is_empty():
		return
	var lure: bool = WorldState.gait == "run"
	make_noise(cell, Senses.step_noise(WorldState.gait, cell), lure, true, lure or steps_heard_at(cell))


## heard — люди на звук отзываются; false — звук есть (волна, звук шага), но никому нет дела.
func make_noise(cell: Vector2i, radius: int, distract: bool = false, by_noah: bool = false, heard: bool = true) -> void:
	if radius <= 0:
		return
	# В шумном месте (песни у костра, вода у брода) звук глохнет у самого источника.
	var spread: int = radius - Senses.ambient_at(cell)
	if spread <= 0:
		return
	if heard:
		WorldState.noises.append([cell.x, cell.y, radius, distract])
	noise_made.emit(cell, spread)
	var noah_hears: bool = heard_from(WorldState.noah_cell(), cell, radius)
	if not by_noah and radius >= LOUD and Body.asleep() and noah_hears:
		Body.wake("noise")
	if not by_noah and noah_hears:
		Errands.stop_auto("noise")  # событие рядом — автопоручение встаёт
	if not by_noah and radius >= LOUD and Grid.metres(cell, WorldState.noah_cell()) <= JUMPY_NEAR \
			and Growth.has_scar("jumpy") and str(WorldState.items["hands"]) != "":
		var it: String = str(WorldState.items["hands"])
		WorldState.items["hands"] = ""
		WorldState.ground.append([WorldState.noah_x, WorldState.noah_y, it])
		startled.emit(it)


## На бегу задел шумный предмет рядом (objects.json → bump, #440): грохот слышат везде — это не шаги.
func _bump_objects(cell: Vector2i) -> void:
	var ids: Array = Actions.object_bump.keys()
	ids.sort()
	for id: Variant in ids:
		var at: Vector2i = Actions.object_cells[id]
		if Grid.metres(cell, at) <= 1:
			make_noise(at, int(Actions.object_bump[id]), false, true)


## Закрытый полог (objects.json → closes, #440): один внутри места, другой снаружи — не видно.
func _flap_between(a: Vector2i, b: Vector2i) -> bool:
	for id: Variant in Actions.object_closes:
		if str(WorldState.objects.get(id, "")) != "closed":
			continue
		var z: String = str(Actions.object_closes[id])
		if Rules.in_zone(a, z) != Rules.in_zone(b, z):
			return true
	return false


## Отзовутся ли люди на шаги Ноя в клетке (решение автора 21.12.2026, #436): там, где Ною быть
## можно (с пропуском поручения), всем всё равно, куда он идёт. Камень и бег через куст — всегда.
func steps_heard_at(cell: Vector2i) -> bool:
	return access_at(cell) != "allowed"


# --- доступ зон -----------------------------------------------------------

## Доступ места сейчас (решение автора 21.12.2026, #438; правила — «Исследование лагеря»):
## правила места по порядку (часть дня и прочее — access_rules), потом три понятных сдвига:
## хозяин дома (owners) — строже на ступень; тревога (нашли тело) — подозрительное становится
## запретным; ноша по делу в руках (pass_items) — мягче на ступень, но не ночью и не в тревогу.
const ACCESS_LEVELS: Array[String] = ["allowed", "suspicious", "forbidden"]
const NIGHT_PARTS: Array[String] = ["night", "deep_night"]


func zone_access(zone: String) -> String:
	var zd: Dictionary = zone_access_data.get(zone, {})
	if zd.is_empty():
		return "allowed"
	var level: int = ACCESS_LEVELS.find(zone_base_access(zone))
	for who: String in zd["owners"]:
		if Rules.check_one({"k": "at", "who": who, "zone": zone, "neg": false}):
			level = mini(2, level + 1)
			break
	var alarm: bool = Witnesses.alarm_on()
	if alarm and level == 1:
		level = 2
	if not alarm and level > 0 and (zd["pass_items"] as Array).has(str(WorldState.items.get("hands", ""))) \
			and not NIGHT_PARTS.has(Clock.day_part(WorldState.step)):
		level -= 1
	return ACCESS_LEVELS[level]


## Доступ по правилам места (zones.json → access, access_rules), без сдвигов.
func zone_base_access(zone: String) -> String:
	var zd: Dictionary = zone_access_data.get(zone, {})
	if zd.is_empty():
		return "allowed"
	for r: Variant in zd["rules"]:
		var rd: Dictionary = r
		if Rules.check(rd["if"]):
			return str(rd["access"])
	return str(zd["access"])


## Места сейчас — для границ на земле (показ, #438): [{zone, rect: [x, y, w, h], access}] по коду
## места; места, куда поручение — пропуск, — allowed. cells — пол постройки, если доступ только на нём
## (пусто — всё место). Мир не меняет.
func zones_now() -> Array[Dictionary]:
	var granted: Array = Errands.pass_zones() + Troubles.pass_zones() + Orders.pass_zones()
	var rects: Dictionary = Rules.ctx()["zone_rects"]
	var codes: Array = zone_access_data.keys()
	codes.sort()
	var out: Array[Dictionary] = []
	for z: Variant in codes:
		var r: Rect2i = rects[str(z)]
		var floor_cells: Array = (zone_access_data[z]["inside"] as Dictionary).keys()
		out.append({"zone": str(z), "rect": [r.position.x, r.position.y, r.size.x, r.size.y], "cells": floor_cells,
				"access": "allowed" if granted.has(z) else zone_access(str(z)),
				"refuge": bool(zone_access_data[z]["refuge"])})
	return out


## Доступ клетки Ноя, посчитанный один раз за проход по людям в on_step (аудит Fable 11 декабря 2026,
## П4): сбрасывается в начале прохода и после всего, что меняет мир (поимка, погоня, «пошёл проверить»).
var _loop_access: Dictionary = {}
var _in_loop: bool = false


## Самый строгий доступ в клетке Ноя с учётом пропуска поручения: {zone, access}.
func noah_access() -> Dictionary:
	return access_info_at(WorldState.noah_cell())


## Самый строгий доступ в клетке для Ноя с учётом пропуска поручения: {zone, access}.
## Убежище (zones.json → refuge: место, где Ной спит) — если в нём сейчас можно, оно перекрывает
## подозрительное вокруг (ночной лагерь), но не запретное.
func access_info_at(cell: Vector2i) -> Dictionary:
	var granted: Array = Errands.pass_zones() + Troubles.pass_zones() + Orders.pass_zones()
	var worst: Dictionary = {"zone": "", "access": "allowed"}
	var refuge: bool = false
	for z: Variant in zone_access_data:
		if granted.has(z) or not zone_covers(cell, str(z)):
			continue
		var acc: String = zone_access(str(z))
		if bool(zone_access_data[z]["refuge"]) and acc == "allowed":
			refuge = true
		if ACCESS_LEVELS.find(acc) > ACCESS_LEVELS.find(str(worst["access"])):
			worst = {"zone": str(z), "access": acc}
	if refuge and worst["access"] == "suspicious":
		return {"zone": "", "access": "allowed"}
	return worst


func zone_flag(cell: Vector2i, key: String) -> String:
	for z: Variant in zone_access_data:
		if bool(zone_access_data[z][key]) and Rules.in_zone(cell, str(z)):
			return str(z)
	return ""


# --- шаг мира -------------------------------------------------------------

func on_step(s: int) -> void:
	# Шаги Ноя шумят раз в клетку: ходьба или бег плюс пол (гравий, доски, вода громче, трава тише);
	# кто крадётся — без шума (senses.json → noise).
	if not WorldState.path.is_empty() and not WorldState.sneak and s == WorldState.move_started_step:
		var cell := WorldState.noah_cell()
		var lure: bool = Grid.in_bush(cell) and WorldState.gait == "run"
		make_noise(cell, Senses.step_noise(WorldState.gait, cell), lure, true, lure or steps_heard_at(cell))
		if WorldState.gait == "run":
			_bump_objects(cell)
	_footsteps(s)
	_react_to_noises(s)
	WorldState.noises.clear()
	_loop_access = {}
	_in_loop = true
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if int(n["alert_until"]) > 0 and s >= int(n["alert_until"]):
			n["alert_until"] = 0
			(n["states"] as Dictionary)["alert"] = 0
			_loop_access = {}
		if WorldState.combat.is_empty():
			_watch_noah(code, s)
	_in_loop = false
	if s % Clock.STEPS_PER_MINUTE == 0:
		Witnesses.minute(s)


## Шаги людей: Ной слышит их вне конуса (волны), если звук до него доходит. Только показ:
## мир и люди от этого не меняются, в прогонах без графики не считается.
func _footsteps(s: int) -> void:
	if RunState.building or RunState.simulating:
		return
	var noah: Vector2i = WorldState.noah_cell()
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if (n["path"] as Array).is_empty() or s != int(n["move_started_step"]) or str(n["out"]) != "":
			continue
		var cell: Vector2i = Vector2i(int(n["x"]), int(n["y"]))
		var r: int = Senses.step_noise(str(n["gait"]), cell)
		if heard_from(noah, cell, r):
			footstep.emit(cell, r - Senses.ambient_at(cell))


func _react_to_noises(s: int) -> void:
	var gap: int = Senses.steps("gap_steps")
	var within: int = Senses.steps("within_minutes")
	for noise: Variant in WorldState.noises:
		var e: Array = noise
		var cell: Vector2i = Vector2i(int(e[0]), int(e[1]))
		_wake_sleepers(cell, int(e[2]), s)
		for code: String in ArcData.npc_codes():
			if not can_hear(code, cell, int(e[2])):
				continue
			var n: Dictionary = WorldState.npcs[code]
			if WorldState.person_cell(code) == cell:
				continue
			n["dir"] = Rules.dir_towards(WorldState.person_cell(code), cell)
			(n["states"] as Dictionary)["alert"] = 1
			n["alert_until"] = s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE
			if bool(e[3]):
				_check_noise(code, cell, s, true)
				continue
			# «Злит шум ночью» (#440): ночью идёт на шум с первого звука.
			if Faces.has_trait(code, "hates_night_noise") and NIGHT_PARTS.has(Clock.day_part(s)):
				Faces.showed(code, "hates_night_noise")
				_check_noise(code, cell, s, false)
				n["heard_last"] = s
				continue
			# Услышал второй звук (после тишины) не позже минуты после первого — идёт проверить.
			if s - int(n["heard_last"]) > gap:
				if int(n["heard_at"]) > 0 and s - int(n["heard_at"]) <= within:
					_check_noise(code, cell, s, false)
					n["heard_at"] = 0
				else:
					n["heard_at"] = s
			n["heard_last"] = s


## Громкий шум рядом будит спящего (#440): шум не тише LOUD, спящий не дальше половины радиуса (за
## вычетом шумного места). Кто «Крепко спит» — не просыпается; свалившийся от сонной травы — тоже.
## Проснувшийся отзывается на шум, как все; распорядок потом снова уложит его спать.
func _wake_sleepers(cell: Vector2i, radius: int, s: int) -> void:
	if radius < LOUD:
		return
	for code: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs[code]
		if str(n["out"]) != "" or int((n["states"] as Dictionary)["awake"]) != 0 or int(n["knocked_until"]) > s:
			continue
		if _in_fight(code) or not heard_from(WorldState.person_cell(code), cell, radius / 2 + 1):
			continue
		if Faces.has_trait(code, "sound_sleeper"):
			Faces.showed(code, "sound_sleeper")  # грохот рядом, а он спит
			continue
		(n["states"] as Dictionary)["awake"] = 1
		n["activity"] = "idle"
		n["entry"] = -3


## Пойти проверить шум — раз в час на человека (решение автора, аудит 11.12, М7б): кто уже ходил на
## шум в последний час игры (npcs[].noise_until), второй раз не идёт — насторожен (уже) и оглядывается
## на месте. Отвлекающий шум (камень, драка) уводит и от дела; цель сменилась — путь заново (К4).
func _check_noise(code: String, cell: Vector2i, s: int, distract: bool) -> void:
	var n: Dictionary = WorldState.npcs[code]
	if s < int(n["noise_until"]):
		_look_around(code, s)
		return
	if distract:
		var g: Array = n["goto"]
		if g.size() < 2 or int(g[0]) != cell.x or int(g[1]) != cell.y:
			n["entry"] = -3  # Schedules проложит путь к новой цели (иначе шёл бы к прежнему шуму)
		n["goto"] = [cell.x, cell.y, s + INVESTIGATE_MINUTES * Clock.STEPS_PER_MINUTE]
		search_started.emit(code, cell, "noise")
	elif not investigate(code, cell, s):
		return  # занят делом — не пошёл, час не начался
	n["noise_until"] = s + Clock.STEPS_PER_HOUR


## Оглядеться на месте (уже ходил на шум): стоит, где стоял, и оглядывается (Schedules, SEARCH_TURN_STEPS)
## search_minutes. Кто уже куда-то идёт по делу, так и идёт.
func _look_around(code: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	if not (n["goto"] as Array).is_empty() or int(n["chase"]) > 0 or not _active(code):
		return
	var here: Vector2i = WorldState.person_cell(code)
	n["goto"] = [here.x, here.y, s + Senses.steps("search_minutes")]
	search_started.emit(code, here, "scan")
	n["entry"] = -3


## Пойти посмотреть, что там: дойти до клетки и поискать там (senses.json → investigate).
## Тот, кто уже куда-то идёт по делу (проверить шум, доложить, гонится), не отвлекается. Вернёт, пошёл ли.
func investigate(code: String, cell: Vector2i, s: int, reason: String = "noise") -> bool:
	var n: Dictionary = WorldState.npcs[code]
	if not (n["goto"] as Array).is_empty() or int(n["chase"]) > 0 or not _active(code):
		return false
	var walk: int = int(Grid.STEPS_PER_CELL["walk"]) * Grid.metres(WorldState.person_cell(code), cell) * 2
	n["goto"] = [cell.x, cell.y, s + walk + Senses.steps("search_minutes")]
	search_started.emit(code, cell, reason)
	n["entry"] = -3
	(n["states"] as Dictionary)["alert"] = 1
	n["alert_until"] = maxi(int(n["alert_until"]), s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE)
	return true


## Замечают не сразу (решено автором 10 декабря 2026): пока человек видит Ноя там, где за это ловят
## или где подозрительно стоять, копится внимание (Senses.notice_rate: свет, близость, бег, дело,
## запретное место, насторожен ли, краем глаза или прямо). «?» — оборачивается к Ною; полное —
## увидел: поимка или подозрение. Не дошло до полного — «показалось»: насторожен и идёт глянуть.
func _watch_noah(code: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	# Поймавший сам минуту не ловит повторно: та же поимка не считается дважды.
	if s < int(n["cooldown"]) or Catches.offer_open():
		return
	if int(n["chase"]) > 0:
		_chase(code, s)
		_loop_access = {}
		return
	var active: bool = _active(code)
	if not active and not (n["eyed"] as Array).is_empty():
		n["eyed"] = []
	var v: Dictionary = _violation(code, _eyed_long(code, s)) if active else {}
	if v.is_empty() or not can_see(code, "noah"):
		if int(n["notice"]) > 0:
			_loop_access = {}  # может пойти проверить — насторожен (условия доступа могут читать alert)
		_lose_sight(code, s)
		return
	n["seen"] = [WorldState.noah_x, WorldState.noah_y]
	var before: int = int(n["notice"])
	# За подозрительным делом сразу оборачиваются. Уже накопленное внимание не теряется.
	var now: int = Senses.notice_glance() if v.get("action", false) and before < Senses.notice_glance() \
			else Senses.notice_after(before, Senses.notice_rate(code, bool(v["forbidden"])))
	n["notice"] = now
	if before < Senses.notice_glance() and now >= Senses.notice_glance():
		n["dir"] = Rules.dir_towards(WorldState.person_cell(code), WorldState.noah_cell())  # «?» — обернулся
		Trace.write("notice", [code, "glance", str(v["what"])])
		if Faces.has_trait(code, "guards_things") and Senses._in_own_place(code, WorldState.noah_cell()):
			Faces.showed(code, "guards_things")  # у своих вещей обернулся сразу
	if now < Senses.notice_full():
		return
	n["notice"] = 0
	n["seen"] = []
	_loop_access = {}  # поимка или «заметил» меняют мир — доступ дальше считается заново
	if str(v["kind"]) == "observe":
		observe(code, str(v["what"]), s)
		Trace.write("notice", [code, "reset"])
	elif Catches.warned(code, str(v["what"]), s):
		return
	elif str(v["what"]) == Hunts.WHAT:
		Errands.stop_auto("noticed")
		_start_chase(code, Hunts.WHAT, s)  # издалека не наказать — бежит за Ноем (#620)
	elif Head.skill_rank("stealth") >= 2 and _unclear_sight(code):
		_start_chase(code, str(v["what"]), s)  # «Не разглядели»: сначала надо подойти
	else:
		_spotted(code, str(v["what"]), s)


## За что этот человек сейчас взялся бы: {what, kind: catch | observe, forbidden} или {}.
## За дело ловят те, кому оно подозрительно (actions.json → suspicious_to). За место — только там,
## где этот человек ловит (npcs.json → catch_zones): в запретной зоне — даже на ходу, в подозрительной —
## если Ной стоит или пробыл на виду дольше порога, хоть и двигаясь (eyed_long).
## Остальные в подозрительной зоне только замечают (раз на место за жизнь).
func _violation(code: String, eyed_long: bool = false) -> Dictionary:
	if Hunts.holds(code):
		return {"what": Hunts.WHAT, "kind": "catch", "forbidden": true}  # послан за Ноем (#620)
	if Relations.avoids(code):
		return {}  # боится Ноя — не ловит его (#125)
	if WorldState.busy_action != "" and Actions.is_suspicious_to(WorldState.busy_action, code):
		return {"what": "action:" + WorldState.busy_action, "kind": "catch", "forbidden": true, "action": true}
	var acc: Dictionary = _access_now()
	var standing: bool = WorldState.path.is_empty()
	var what: String = "zone:" + str(acc["zone"])
	if acc["access"] != "allowed" and Catches.catches_in(code, str(acc["zone"]), str(acc["access"])) \
			and (acc["access"] == "forbidden" or standing or eyed_long):
		return {"what": what, "kind": "catch", "forbidden": acc["access"] == "forbidden"}
	if acc["access"] == "suspicious" and standing and not _observed(code, what):
		return {"what": what, "kind": "observe", "forbidden": false}
	return {}


## Доступ клетки Ноя: внутри прохода по людям — посчитанный раз (_loop_access), иначе заново.
func _access_now() -> Dictionary:
	if _loop_access.is_empty() or not _in_loop:
		_loop_access = noah_access()
	return _loop_access


## Ной в подозрительной зоне, где этот человек ловит, и у него на виду: с какого шага (npcs[].eyed —
## [шаг, зона]; пропал из виду, ушёл из зоны — заново). Порог в игровых минутах.
func _eyed_long(code: String, s: int) -> bool:
	var n: Dictionary = WorldState.npcs[code]
	var acc: Dictionary = _access_now()
	var zone: String = str(acc["zone"])
	var e: Array = n["eyed"]
	if acc["access"] != "suspicious" or not Catches.catches_in(code, zone, "suspicious") or not can_see(code, "noah"):
		if not e.is_empty():
			n["eyed"] = []
		return false
	if e.size() != 2 or str(e[1]) != zone:
		n["eyed"] = [s, zone]
		return false
	return s - int(e[0]) > int(Senses.notice["loiter_minutes"]) * Clock.STEPS_PER_MINUTE


func _observed(code: String, what: String) -> bool:
	for o: Variant in WorldState.observations:
		var e: Array = o
		if e[1] == code and e[2] == what:
			return true
	return false


## Ной пропал из виду (или перестал делать то, за что берутся): внимание спадает. Если уже
## оборачивался («?») — «показалось»: насторожен и идёт глянуть туда, где видел.
func _lose_sight(code: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var cur: int = int(n["notice"])
	if cur <= 0:
		return
	var seen: Array = n["seen"]
	if cur >= Senses.notice_glance() and seen.size() == 2:
		investigate(code, Vector2i(int(seen[0]), int(seen[1])), s, "glimpse")
	n["seen"] = []
	var remaining: int = maxi(0, cur - int(Senses.notice["decay"]))
	n["notice"] = remaining
	if cur >= Senses.notice_glance() and remaining < Senses.notice_glance():
		Trace.write("notice", [code, "reset"])


## Заметил издалека или со спины (Ной стоит к нему спиной): не разглядел, кто это.
func _unclear_sight(code: String) -> bool:
	var me: Vector2i = WorldState.person_cell(code)
	var noah: Vector2i = WorldState.noah_cell()
	if Grid.metres(me, noah) > int(Senses.notice["near_cells"]):
		return true
	var f: Vector2i = WorldState.DIRS[WorldState.noah_dir]
	var v: Vector2i = me - noah
	return f.x * v.x + f.y * v.y <= 0


## «Не разглядели» (скрытность 2): увидел, но надо подойти. Бежит к Ною; дошёл вплотную, пока видит, —
## поимка; Ной ушёл из конуса раньше — поимки нет, человек только насторожен и ищет.
func _start_chase(code: String, what: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["chase"] = s + maxi(1, Senses.steps("chase_minutes"))
	n["chase_what"] = what
	spotted.emit(code)
	Trace.write("notice", [code, "chase", what])
	n["seen"] = [WorldState.noah_x, WorldState.noah_y]
	n["gait"] = "run"
	n["goto"] = [WorldState.noah_x, WorldState.noah_y, int(n["chase"])]
	n["entry"] = -3
	(n["states"] as Dictionary)["alert"] = 1
	n["alert_until"] = maxi(int(n["alert_until"]), s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE)


func _chase(code: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var noah: Vector2i = WorldState.noah_cell()
	if s >= int(n["chase"]) or not _active(code) or not can_see(code, "noah"):
		_end_chase(code, s)
		return
	if Grid.metres(WorldState.person_cell(code), noah) <= 1:
		var what: String = str(n["chase_what"])
		n["chase"] = 0
		n["chase_what"] = ""
		n["gait"] = "walk"  # догнал — больше не бежит (без записи распорядка бежал бы и дальше)
		n["goto"] = []
		n["entry"] = -3
		_spotted(code, what, s)
		return
	n["seen"] = [noah.x, noah.y]
	var g: Array = n["goto"]
	if g.size() < 3 or int(g[0]) != noah.x or int(g[1]) != noah.y:
		n["goto"] = [noah.x, noah.y, int(n["chase"])]
		n["entry"] = -3


## Не догнал: насторожен и ищет там, где видел последним.
func _end_chase(code: String, s: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["chase"] = 0
	n["chase_what"] = ""
	n["gait"] = "walk"
	n["goto"] = []
	n["entry"] = -3
	var seen: Array = n["seen"]
	n["seen"] = []
	if seen.size() == 2:
		investigate(code, Vector2i(int(seen[0]), int(seen[1])), s, "lost")
	Trace.write("notice", [code, "reset"])


## Для интерфейса: «?» — обернулся и присматривается, «!» — гонится; иначе пусто.
func notice_mark(code: String) -> String:
	var n: Dictionary = WorldState.npcs[code]
	if int(n["chase"]) > 0:
		return "!"
	return "?" if int(n["notice"]) >= Senses.notice_glance() and not Senses.instant_notice else ""


## Увидел Ноя там, где за это ловят. Доносчица (snitch) не ловит сама: заложит — поимка за того,
## кому донесла; промолчит — ничего. Донос засчитывается, только если тот, кому доносят, рядом с ней
## и на ногах (не выбыл, не спит, не дальше Rules.NEAR_CELLS); нет его — ничего (решение автора,
## аудит 11.12, М4).
func _spotted(code: String, what: String, s: int) -> void:
	if not Catches.is_snitch(code):
		catch(code, what, s)
		return
	WorldState.npcs[code]["cooldown"] = s + Clock.STEPS_PER_MINUTE
	if not Catches.snitches_now(code):
		Trace.write("notice", [code, "reset"])
		return
	var to: String = Catches.snitch_target(code)
	if to == "" or not present(to) or Grid.metres(WorldState.person_cell(code), WorldState.person_cell(to)) > Rules.NEAR_CELLS:
		Trace.write("notice", [code, "reset"])
		return
	WorldState.observations.append([s, code, "snitched:" + what])
	catch(to, what, s, code)


## Заметил Ноя в подозрительном месте: запись (раз на место за жизнь), человек насторожен.
## Отдельного подозрения у человека нет (ревью избыточности B2): каждый помнит только свои поимки.
func observe(code: String, what: String, s: int) -> void:
	if _observed(code, what):
		return
	WorldState.observations.append([s, code, what])
	var n: Dictionary = WorldState.npcs[code]
	(n["states"] as Dictionary)["alert"] = 1
	n["alert_until"] = maxi(int(n["alert_until"]), s + ALERT_MINUTES * Clock.STEPS_PER_MINUTE)
	spotted.emit(code)
	Errands.stop_auto("noticed")


## Поймал Ноя: действие прервано; что дальше — Catches (откуп или лесенка поймавшего:
## затрещина, побои, публичная порка, петля). Из места Ноя выгоняют: он сразу оказывается на
## ближайшей клетке, где ему можно быть, и дальше снова сам по себе — управление у игрока не
## отбирается (решено автором 10 декабря 2026).
func catch(code: String, what: String, s: int, watcher: String = "") -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["cooldown"] = s + Clock.STEPS_PER_MINUTE
	n["eyed"] = []
	n["dir"] = Rules.dir_towards(WorldState.person_cell(code), WorldState.noah_cell())
	WorldState.observations.append([s, code, "caught:" + what])
	RunState.save_requested = true  # поимка (и порка по лесенке) — сразу в сохранение (аудит 11.12, Д4)
	# Поимка — память этого человека (лесенка, Catches), не подозрение лагеря: лагерь помнит
	# только громкое — порку, тело, брошенное поручение (ревью избыточности B2).
	Actions.interrupt()
	Body.wake("caught")
	Errands.stop_auto("caught")
	WorldState.hidden = false
	Trace.write("notice", [watcher if watcher != "" else code, "caught", what])
	caught.emit(code, what)
	Catches.handle(code, what, s)


## Выгнать Ноя из места, где ему нельзя быть: на ближайшую клетку, где можно (не после смерти
## и не в бою). Ночью это чаще всего его место для сна (#438): пойманного ночью гонят спать.
func throw_out(s: int) -> void:
	if DeathMark.pending() or not WorldState.combat.is_empty():
		return
	if access_at(WorldState.noah_cell()) == "allowed":
		return
	var to: Vector2i = nearest_allowed(WorldState.noah_cell())
	if to == Vector2i(-1, -1):
		return
	WorldState.path.clear()
	WorldState.follow = ""
	WorldState.noah_x = to.x
	WorldState.noah_y = to.y
	WorldState.move_started_step = s


## Доступ места для Ноя в клетке (с пропуском поручения): самый строгий из зон.
func access_at(cell: Vector2i) -> String:
	return str(access_info_at(cell)["access"])


## Мысль Ноя у входа в место (zones.json → thought) самой строгой зоны на клетке; нет — "".
## Только интерфейс («Граница мест видна»).
func zone_thought(cell: Vector2i) -> String:
	var z: String = str(access_info_at(cell)["zone"])
	return "" if z == "" else str(zone_access_data[z]["thought"])


## Ближайшая проходимая клетка, где Ною можно быть (поиск в ширину, не дальше 40 клеток).
func nearest_allowed(from: Vector2i) -> Vector2i:
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c != from and access_at(c) == "allowed":
			return c
		if Grid.metres(c, from) >= 40:
			continue
		for d: Vector2i in WorldState.DIRS:
			var nxt: Vector2i = c + d
			if not seen.has(nxt) and Grid.is_walkable(nxt):
				seen[nxt] = true
				queue.append(nxt)
	return Vector2i(-1, -1)


## Ной стоит и ничего не делает (не идёт, не занят действием) — слышит дальше на HEAR_BONUS_EAVESDROP.
func listening() -> bool:
	return WorldState.path.is_empty() and WorldState.busy_action == ""


## Реплики события: кто из говорящих слышен Ною и насколько.
func overhear(lines: Array, louder: int = 0) -> void:
	if Body.asleep() or DeathMark.pending():
		return  # спящий ничего не слышит: «поспать — значит пропустить ночь»; умерший — тоже (К5)
	var bonus: int = louder + (HEAR_BONUS_EAVESDROP if listening() else 0)
	var last_voice := ""
	for l: Variant in lines:
		var previous := last_voice
		last_voice = ""
		var line: Dictionary = l
		var who: String = str(line["who"])
		if who != "noah" and (str(WorldState.npcs[who]["out"]) != "" or WorldState.npc_state(who, "awake") == 0):
			continue  # выбыл или спит — не говорит (#487)
		var d: int = Grid.metres(WorldState.person_cell(who), WorldState.noah_cell())
		var far: int = bonus + (SHOUT if bool(line.get("loud", false)) else 0)
		if d > HEAR_FRAGMENT + far:
			continue
		var heard: String = Knowledge.hear_line(line, d, HEAR_FULL + far)
		# Повтор должен встать на том же шаге, даже если в голове фраза уже сложилась.
		if not RunState.building and not RunState.simulating:
			var id: String = str(line["id"])
			var full: bool = d <= HEAR_FULL + far or not str(line["text"]).contains("|")
			# Оба голоса одной беседы, без скачка через пропущенную реплику.
			if lines.size()>1 and who!="noah" and not heard.strip_edges().is_empty() and can_see("noah",who):
				last_voice = who
				if previous!="" and previous!=who:
					Head.life_pages.conversation(previous,who)
			if not WorldState.heard_lines.has(id) or (full and not WorldState.heard_lines[id]):
				WorldState.heard_lines[id] = full
				Errands.stop_auto("heard")
		overheard.emit(who, Relations.say(heard))  # {noah} — прозвище Ноя в этой жизни (#125)
