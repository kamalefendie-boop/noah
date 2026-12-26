class_name Senses
## Скрытность (решено автором 10 декабря 2026): свет по клеткам, шаги и шумные места, внимание.
## Данные — senses.json, zones.json (floor, ambient, shade), npcs.json и items.json (light).
## Всё — чистые функции от WorldState и данных: свет и шум детерминированы. Кэш света — только
## ускорение, по ключу (день, какие источники горят); в мир не входит.

const BRIGHT: int = 2
const DIM: int = 1
const DARK: int = 0
const LIGHT_NAMES: Array[String] = ["dark", "dim", "bright"]

## Тесты других систем (лесенки поимок, откуп): увидел — сразу заметил, как до 10 декабря.
static var instant_notice: bool = false

static var view: Dictionary = {"bright": 9, "dim": 6, "dark": 3, "hidden": 1}
static var edge_divisor: int = 2
static var notice: Dictionary = {}
static var noise: Dictionary = {}
static var investigate: Dictionary = {}
## Источники: [{id, cell: Vector2i, bright, dim, if: [условия]}].
static var lights: Array[Dictionary] = []
## Зоны: [{zone, floor, ambient, ambient_if, has_ambient_if, shade}] — только те, где что-то задано.
static var _zones: Array[Dictionary] = []
static var _npc_lights: Dictionary = {}
static var _item_lights: Dictionary = {}
static var _cache_key: String = ""
static var _cache: PackedByteArray = PackedByteArray()
static var _w: int = 0
static var _h: int = 0

const FLOORS: Array[String] = ["gravel", "boards", "water", "grass"]


static func load_arc(errors: Array[String]) -> void:
	var d: Dictionary = ArcData.senses_data()
	view = {"bright": 9, "dim": 6, "dark": 3, "hidden": 1}
	view.merge(d.get("view", {}), true)
	edge_divisor = maxi(1, int(d.get("edge_divisor", 2)))
	notice = {"full": 96, "glance": 32, "decay": 4, "loiter_minutes": 1, "light": [1, 2, 4], "near": 4, "near_cells": 2,
			"gait": {"run": 4, "walk": 2, "sneak": 0, "still": 0}, "busy": 2, "forbidden_mult": 2, "alert_mult": 2,
			"min_react_steps": 11}
	notice.merge(d.get("notice", {}), true)
	if (notice["light"] as Array).size() != 3:
		errors.append("senses.json: notice.light — три числа: темно, полумрак, светло")
	noise = {"walk": 3, "run": 7, "floor": {}}
	noise.merge(d.get("noise", {}), true)
	for f: Variant in noise["floor"]:
		if not FLOORS.has(str(f)):
			errors.append("senses.json: noise.floor — неизвестный пол «%s» (%s)" % [f, ", ".join(FLOORS)])
	investigate = {"gap_steps": 16, "within_minutes": 10, "search_minutes": 8, "chase_minutes": 6}
	investigate.merge(d.get("investigate", {}), true)
	lights = []
	for l: Variant in d.get("lights", []):
		var ld: Dictionary = l
		var where: String = "senses.json: свет %s" % ld.get("id", "?")
		var cell: Vector2i = Vector2i(-1, -1)
		if ld.has("object"):
			var obj: String = str(ld["object"])
			if not Actions.object_cells.has(obj):
				errors.append("%s — нет предмета «%s» (objects.json)" % [where, obj])
				continue
			cell = Actions.object_cells[obj]
		else:
			var c: Array = ld.get("cell", [])
			if c.size() != 2:
				errors.append("%s — нужна клетка cell [x, y] или object" % where)
				continue
			cell = Vector2i(int(c[0]), int(c[1]))
		lights.append({"id": str(ld.get("id", "")), "cell": cell, "object": str(ld.get("object", "")),
				"bright": int(ld.get("bright", 0)),
				"dim": int(ld.get("dim", 0)), "if": Rules.compile_world_conditions(ld.get("if", []), where, errors)})
	_zones = []
	var zones: Dictionary = ArcData.zones()
	for z: Variant in zones:
		var zd: Dictionary = zones[z]
		var where: String = "zones.json: %s" % z
		var fl: String = str(zd.get("floor", ""))
		if fl != "" and not FLOORS.has(fl):
			errors.append("%s — floor бывает %s" % [where, ", ".join(FLOORS)])
		if fl != "" or zd.has("ambient") or bool(zd.get("shade", false)):
			_zones.append({"zone": str(z), "floor": fl, "ambient": int(zd.get("ambient", 0)),
					"ambient_if": Rules.compile_world_conditions(zd.get("ambient_if", []), where + " ambient_if", errors),
					"shade": bool(zd.get("shade", false))})
	_npc_lights = {}
	for code: String in ArcData.npc_codes():
		var nl: Variant = (ArcData.npcs()[code] as Dictionary).get("light", null)
		if nl is Dictionary:
			_npc_lights[code] = [int((nl as Dictionary).get("bright", 0)), int((nl as Dictionary).get("dim", 0))]
	_item_lights = {}
	var items: Dictionary = ArcData.items()
	for it: Variant in items:
		var il: Variant = (items[it] as Dictionary).get("light", null)
		if il is Dictionary:
			_item_lights[str(it)] = [int((il as Dictionary).get("bright", 0)), int((il as Dictionary).get("dim", 0))]
	_cache_key = ""
	_dyn_ready = false


# --- свет -----------------------------------------------------------------

## Горят ли сейчас огни-предметы (senses.json → lights с object): по порядку lights, только они.
## Действие Ноя сравнивает до и после (Actions._finish → Perception.lights_changed, #440).
static func object_lights_lit() -> Array[bool]:
	var out: Array[bool] = []
	for l: Dictionary in lights:
		if str(l["object"]) != "":
			out.append(Rules.check(l["if"]))
	return out


## Огни-предметы по тому же порядку: [{cell, dim}].
static func object_lights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in lights:
		if str(l["object"]) != "":
			out.append({"cell": l["cell"], "dim": int(l["dim"])})
	return out


## Для одного синхронного обхода клеток. После изменения мира ключ берём заново.
static func static_light_key() -> String:
	return "day" if Clock.is_daylight(WorldState.step) else _light_key()


## Свет в клетке: 2 — светло, 1 — полумрак, 0 — темно.
static func light_at(cell: Vector2i, key: String = "") -> int:
	if key.is_empty():
		key = static_light_key()
	if key == "day":
		return DIM if _in_shade(cell) else BRIGHT
	var level: int = _static_level(cell, key)
	if level >= BRIGHT:
		return BRIGHT
	# Свет, который носят: факел дозорного, фонарь в руках Ноя.
	for code: Variant in _npc_lights:
		if not Perception.present(str(code)):
			continue
		level = maxi(level, _from_source(WorldState.person_cell(str(code)), _npc_lights[code], cell))
	var hands: String = str(WorldState.items.get("hands", ""))
	if _item_lights.has(hands):
		level = maxi(level, _from_source(WorldState.noah_cell(), _item_lights[hands], cell))
	return mini(level, BRIGHT)


## На сколько клеток видно того, кто стоит в клетке с таким светом.
static func view_for(level: int) -> int:
	return int(view[LIGHT_NAMES[clampi(level, DARK, BRIGHT)]])


## Самая большая дальность взгляда при любом свете: дальше неё не видно никого (быстрый отсев).
static func max_view() -> int:
	return maxi(maxi(int(view["bright"]), int(view["dim"])), int(view["dark"]))


static func hidden_view() -> int:
	return int(view["hidden"])


static func _in_shade(cell: Vector2i) -> bool:
	for z: Dictionary in _zones:
		if bool(z["shade"]) and Rules.in_zone(cell, str(z["zone"])):
			return true
	return false


static func _from_source(src: Vector2i, radii: Array, cell: Vector2i) -> int:
	var d: int = Grid.metres(src, cell)
	if d > int(radii[1]) and d > int(radii[0]):
		return DARK
	if d > 0 and not Perception.line_clear(src, cell):
		return DARK  # за палаткой — тень
	if d <= int(radii[0]):
		return BRIGHT
	return DIM


## Источники и зоны, у которых свет зависит от условия (if, lit_if): только они входят в ключ кэша —
## остальные горят всегда или никогда (аудит Fable 11 декабря 2026, П6: ключ из всех зон собирался
## на каждый вызов). Собираются при первом вызове после загрузки арки.
static var _dyn_ready: bool = false
static var _dyn_lights: Array[int] = []
static var _dyn_zones: Array[String] = []


## Ключ показа учитывает и переносной свет, не сбрасывая кэш неподвижных источников.
static func view_light_key(key: String = "") -> String:
	if key.is_empty():
		key = static_light_key()
	if key == "day":
		return "day"
	for code: Variant in _npc_lights:
		if Perception.present(str(code)):
			key += "|" + str(code) + str(WorldState.person_cell(str(code)))
	var hands: String = str(WorldState.items.get("hands", ""))
	if _item_lights.has(hands):
		key += "|" + hands + str(WorldState.noah_cell())
	return key


static func _light_key() -> String:
	if not _dyn_ready:
		_dyn_lights = []
		_dyn_zones = []
		for i: int in range(lights.size()):
			if not (lights[i]["if"] as Array).is_empty():
				_dyn_lights.append(i)
		for z: Variant in Perception.zone_access_data:
			if bool((Perception.zone_access_data[z] as Dictionary)["has_lit_if"]):
				_dyn_zones.append(str(z))
		_dyn_ready = true
	var key: String = "k"
	for i: int in _dyn_lights:
		key += "1" if Rules.check(lights[i]["if"]) else "0"
	for z: String in _dyn_zones:
		key += "1" if Perception.zone_lit(z) else "0"
	return key


## Ночной свет от неподвижных источников и освещённых зон — кэш по тому, какие горят.
static func _static_level(cell: Vector2i, key: String) -> int:
	if key != _cache_key or _cache.is_empty():
		_rebuild_cache(key)
	if cell.x < 0 or cell.y < 0 or cell.x >= _w or cell.y >= _h:
		return DARK
	return _cache[cell.y * _w + cell.x]


static func _rebuild_cache(key: String) -> void:
	_cache_key = key
	_w = int(Grid.astar.region.size.x)
	_h = int(Grid.astar.region.size.y)
	_cache = PackedByteArray()
	_cache.resize(_w * _h)
	_cache.fill(DARK)
	var lit_zones: Array[String] = []
	for z: Variant in Perception.zone_access_data:
		if Perception.zone_lit(str(z)):
			lit_zones.append(str(z))
	var on: Array[bool] = []
	for l: Dictionary in lights:
		on.append(Rules.check(l["if"]))
	# Только клетки освещённых зон и круга света, а не вся карта (#463).
	var zone_rects: Dictionary = Rules.ctx()["zone_rects"]
	for z: String in lit_zones:
		var r: Rect2i = Grid.astar.region.intersection(zone_rects[z])
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				_cache[y * _w + x] = BRIGHT
	for i: int in range(lights.size()):
		if not on[i]:
			continue
		var l: Dictionary = lights[i]
		var radii: Array = [l["bright"], l["dim"]]
		var far: int = Grid.cells(maxi(int(l["bright"]), int(l["dim"])))
		var r: Rect2i = Grid.astar.region.intersection(Rect2i(l["cell"], Vector2i.ONE).grow(far))
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				if _cache[y * _w + x] < BRIGHT:
					_cache[y * _w + x] = maxi(_cache[y * _w + x], _from_source(l["cell"], radii, Vector2i(x, y)))


# --- звук -----------------------------------------------------------------

static func floor_at(cell: Vector2i) -> String:
	for z: Dictionary in _zones:
		if str(z["floor"]) != "" and Rules.in_zone(cell, str(z["zone"])):
			return str(z["floor"])
	return ""


## Шумное место глушит звук на столько клеток (самое шумное из зон клетки).
static func ambient_at(cell: Vector2i) -> int:
	var a: int = 0
	for z: Dictionary in _zones:
		if int(z["ambient"]) > a and Rules.in_zone(cell, str(z["zone"])) \
				and ((z["ambient_if"] as Array).is_empty() or Rules.check(z["ambient_if"])):
			a = int(z["ambient"])
	return a


## Шаг на этой клетке: ходьба или бег плюс пол. Крадётся — без шума.
static func step_noise(gait: String, cell: Vector2i) -> int:
	var base: int = int(noise.get("run" if gait == "run" else "walk", 3))
	if Grid.in_bush(cell):
		return base + 1
	return maxi(0, base + int((noise["floor"] as Dictionary).get(floor_at(cell), 0)))


# --- внимание -------------------------------------------------------------

static func notice_full() -> int:
	return 1 if instant_notice else int(notice["full"])


static func notice_glance() -> int:
	return 1 if instant_notice else int(notice["glance"])


## Внимание после шага: + rate, но от «?» до полного — не меньше min_react_steps шагов при любых
## множителях (решение автора 21.12.2026, #436: игрок успевает среагировать на «?»).
static func notice_after(before: int, rate: int) -> int:
	var now: int = mini(notice_full(), before + rate)
	if instant_notice:
		return now
	var cap: int = maxi(1, (notice_full() - notice_glance()) / maxi(1, int(notice["min_react_steps"])))
	# Перешёл «?» — встаёт ровно на нём: отсчёт до поимки идёт с того шага, когда «?» показался.
	return mini(now, notice_glance() if before < notice_glance() else before + cap)


## Сколько внимания за шаг: свет клетки Ноя, близость, как он движется, занят ли делом,
## запретное место, насторожен ли смотрящий, краем глаза или прямо.
static func notice_rate(watcher: String, forbidden: bool) -> int:
	if instant_notice:
		return 1
	var noah: Vector2i = WorldState.noah_cell()
	var me: Vector2i = WorldState.person_cell(watcher)
	var rate: int = int((notice["light"] as Array)[light_at(noah)])
	if Grid.metres(me, noah) <= int(notice["near_cells"]):
		rate += int(notice["near"])
	var gait: Dictionary = notice["gait"]
	if WorldState.busy_action != "":
		rate += int(notice["busy"])
	elif WorldState.path.is_empty():
		rate += int(gait.get("still", 0))
	elif WorldState.sneak:
		rate += int(gait.get("sneak", 0))
	else:
		rate += int(gait.get("run" if WorldState.gait == "run" else "walk", 0))
	if forbidden:
		rate = roundi(rate * float(notice["forbidden_mult"]))
	# «Злят чужие у его вещей» (#440): в его месте (zones.json → owners) замечает вдвое быстрее.
	if Faces.has_trait(watcher, "guards_things") and _in_own_place(watcher, noah):
		rate *= 2
	if int(WorldState.npc_state(watcher, "alert")) > 0:
		rate = roundi(rate * float(notice["alert_mult"]))
	if not Perception.in_center(me, WorldState.person_dir(watcher), noah):
		rate = maxi(1, rate / edge_divisor)
	return maxi(1, rate)


static func _in_own_place(who: String, cell: Vector2i) -> bool:
	for z: Variant in Perception.zone_access_data:
		if (Perception.zone_access_data[z]["owners"] as Array).has(who) and Rules.in_zone(cell, str(z)):
			return true
	return false


static func steps(key: String) -> int:
	var v: int = int(investigate.get(key, 0))
	return v if key == "gap_steps" else v * Clock.STEPS_PER_MINUTE
