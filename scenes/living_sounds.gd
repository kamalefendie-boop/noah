class_name LivingSounds
extends Node
## Живые звуки (#538, поручение автора 23.12.2026): люди за делом, природа вокруг Ноя, голоса в бою.
## Всё — в data/living_sounds.json: занятие → звук и как часто; часть суток → природа; кто ранен → чей голос.
## Файлы и громкость — как у остальных событий: assets/sound и data/sounds.json.
## Только показ: мир, слух людей, снимки и пути этого не видят; «случай» — свой счётчик (chance), не Rng.
## Скрытные занятия (прячет, крадётся, следит) звука не имеют нарочно: звук не выдаёт того, чего Ной не знает.

const DATA: String = "res://data/living_sounds.json"
const BEAT: float = 0.1

var data: Dictionary = {}
## Код счётчика → сколько секунд до звука.
var _left: Dictionary = {}
## Код счётчика → сколько раз уже звучал.
var _turn: Dictionary = {}
var _beat: float = 0.0
var lines: GoblinLines = GoblinLines.new()
## Последнее место Ноя: куст шуршит, когда он в него входит.
var _cell: Vector2i = Vector2i(-99999, -99999)


func _ready() -> void:
	reload()


func reload() -> void:
	var d: Variant = ArcData.load_json(DATA)
	data = d if d is Dictionary else {}
	_left.clear()
	_turn.clear()
	lines = GoblinLines.new()


## Число 0..1 от имени и номера: одинаковое всегда, случайности мира не трогает.
static func chance(key: String, n: int) -> float:
	var sum: float = 0.0
	for i: int in key.length():
		sum += float(key.unicode_at(i)) * (1.0 + 0.37 * i)
	return fposmod(sin(sum * 0.731 + float(n) * 12.9898) * 43758.5453, 1.0)


## Пауза до следующего звука: между every[0] и every[1] секунд.
static func wait(every: Array, key: String, n: int) -> float:
	return lerpf(float(every[0]), float(every[1]), chance(key, n))


## Подошло ли время звука key. Первый раз — тоже после паузы: люди не звучат хором при загрузке.
func due(key: String, every: Array, delta: float) -> bool:
	if not _left.has(key):
		_left[key] = wait(every, key, 0) * chance(key + "#", 0)
		return false
	_left[key] = float(_left[key]) - delta
	if float(_left[key]) > 0.0:
		return false
	_turn[key] = int(_turn.get(key, 0)) + 1
	_left[key] = wait(every, key, int(_turn[key]))
	return true


## Раз в кадр из Sfx; сама работа — раз в BEAT секунд: чаще слуху не нужно. quiet — меню или показ смерти; часы стоят (пауза, меню человека) — тоже тишина.
func advance(delta: float, quiet: bool) -> void:
	if quiet or RunState.building or RunState.simulating or not Clock.running or Clock.paused or Clock.menu_open:
		lines.cancel_reply()
		return
	_beat += delta
	if _beat < BEAT:
		return
	var passed: float = _beat
	_beat = 0.0
	if WorldState.combat.is_empty():
		_people(passed)
		_nature(passed)
		_breath(passed)
	else:
		_foes(passed)


## Люди рядом отзываются разом, за seconds секунд: лагерь после тишины возврата (#559).
func burst(seconds: float) -> void:
	for who: String in ArcData.npc_codes():
		for row: Dictionary in life_of(who):
			var key: String = who + ":" + str((row["sounds"] as Array)[0])
			_left[key] = seconds * chance(key + "/burst", int(_turn.get(key, 0)))


## Что слышно от человека за занятием — строки [{sounds, every}]; пусто — молчит (идёт, выбыл, занятие
## без звука). woman в строке — только женщинам (true) или только мужчинам (false).
func life_of(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n: Dictionary = WorldState.npcs.get(who, {})
	if n.is_empty() or str(n["out"]) != "" or not (n["path"] as Array).is_empty() or int(n["chase"]) > 0:
		return out
	for row: Dictionary in ((data.get("people", {}) as Dictionary).get(str(n["activity"]), []) as Array):
		if not row.has("woman") or bool(row["woman"]) == is_woman(who):
			out.append(row)
	return out


static func is_woman(who: String) -> bool:
	return bool((ArcData.npcs().get(who, {}) as Dictionary).get("woman", false))


func _people(delta: float) -> void:
	for who: String in ArcData.npc_codes():
		for row: Dictionary in life_of(who):
			var sounds: Array = row["sounds"]
			var key: String = who + ":" + str(sounds[0])
			if due(key, row["every"], delta):
				Sfx.play_at(str(sounds[int(_turn[key]) % sounds.size()]), WorldView.cell_center(WorldState.person_cell(who)))


## Редкие отдельные звуки природы по части суток: вокруг Ноя (своя сторона и расстояние) или у воды (at).
func _nature(delta: float) -> void:
	var part: String = Clock.day_part(WorldState.step)
	for row: Dictionary in ((data.get("nature", {}) as Dictionary).get(part, []) as Array):
		var key: String = part + ":" + str(row["sound"])
		if due(key, row["every"], delta):
			if str(row.get("at", "")) == "water":
				if Sfx.water.near_water():
					Sfx.play_at(str(row["sound"]), Sfx.water.place())
				continue
			Sfx.play_at(str(row["sound"]), around(WorldView.cell_center(WorldState.noah_cell()), key, int(_turn[key])))


## Ной дышит тяжело, пока за ним гонятся.
func _breath(delta: float) -> void:
	var row: Dictionary = data.get("breath", {})
	if row.is_empty():
		return
	for who: String in ArcData.npc_codes():
		if int((WorldState.npcs.get(who, {}) as Dictionary).get("chase", 0)) > 0:
			if due("breath", row["every"], delta):
				Sfx.play(str(row["sound"]))
			return


## Точка вокруг Ноя: сторона и расстояние (ring, в клетках) — от номера звука.
func around(noah_at: Vector3, key: String, n: int) -> Vector3:
	var ring: Array = data.get("ring", [6, 12])
	var turn: float = TAU * chance(key + "/side", n)
	return noah_at + Vector3(cos(turn), 0.0, sin(turn)) * lerpf(float(ring[0]), float(ring[1]), chance(key + "/far", n))


## Чей это голос в бою: noah, вид бойца (goblin…), woman или man.
static func voice_kind(who: String) -> String:
	if who == Combat.NOAH:
		return "noah"
	var u: Dictionary = (WorldState.combat.get("units", {}) as Dictionary).get(who, {})
	if u.is_empty():
		return ""
	var kind: String = str(u.get("kind", ""))
	if kind != "human" and kind != "":
		return kind
	return "woman" if bool(u.get("woman", false)) else "man"


## Голос к слову над бойцом (ранен, убит…): data → voices → чей → слово. Нет такого — "".
func voice_event(who: String, word: String) -> String:
	return str((((data.get("voices", {}) as Dictionary).get(voice_kind(who), {})) as Dictionary).get(word, ""))


## Враги, которых Ной видит, подают голос, пока идёт бой. Кого не видно — молчит: крик не выдаёт засаду.
func _foes(delta: float) -> void:
	if World.skipping or Sfx.hidden():
		lines.cancel_reply()
		return
	var config: Dictionary = data.get("goblin_lines", {})
	if lines.advance(delta, config):
		return
	var row: Dictionary = data.get("foes", {})
	if row.is_empty() or not due("foes", row["every"], delta):
		return
	var codes: Array = (WorldState.combat["units"] as Dictionary).keys()
	codes.sort()
	var heard: Array[String] = []
	for uid: Variant in codes:
		if str(uid) != Combat.NOAH and (row["sounds"] as Dictionary).has(voice_kind(str(uid))) \
				and Combat.active(WorldState.combat, str(uid)) and Combat.noah_sees(str(uid)):
			heard.append(str(uid))
	if heard.is_empty():
		return
	var one: String = heard[int(_turn["foes"]) % heard.size()]
	if voice_kind(one) == "goblin":
		var every: int = int(row.get("laugh_every", 0))
		var laugh: bool = every > 0 and int(_turn["foes"]) % every == 0
		if not laugh and lines.idle(one, config):
			return
		Sfx.goblin_voice(one, str(row["laugh"] if laugh else row["sounds"]["goblin"]), true)
		return
	var at: Variant = Sfx.fighter_at(one)
	if at is Vector3:
		Sfx.play_at(str((row["sounds"] as Dictionary)[voice_kind(one)]), at as Vector3)


## Ной встал на клетку: в кусте — шорох веток.
func noah_stepped(cell: Vector2i) -> void:
	if cell != _cell and Grid.in_bush(cell):
		Sfx.play("bush_rustle")
	_cell = cell


## Снаряжение на чужом шаге: кто сейчас шагнул с клетки cell и во что одет.
func gear_step(cell: Vector2i) -> void:
	for who: String in ArcData.npc_codes():
		if not WorldState.npcs.has(who) or WorldState.person_cell(who) != cell:
			continue
		var armor: String = str((ArcData.npcs().get(who, {}) as Dictionary).get("armor", "none"))
		var event: String = str((data.get("gear", {}) as Dictionary).get(armor, ""))
		if event != "":
			Sfx.play_at(event, WorldView.cell_center(cell))
			return


## Ошибки данных: у каждой строки — звук из каталога и пауза из двух чисел.
static func check(d: Dictionary, events: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var used: Array[String] = []
	for activity: Variant in (d.get("people", {}) as Dictionary):
		for row: Dictionary in d["people"][activity]:
			_check_every(row, "people." + str(activity), errors)
			for s: Variant in row.get("sounds", []):
				used.append(str(s))
	for part: Variant in (d.get("nature", {}) as Dictionary):
		for row: Dictionary in d["nature"][part]:
			_check_every(row, "nature." + str(part), errors)
			used.append(str(row.get("sound", "")))
	for kind: Variant in (d.get("voices", {}) as Dictionary):
		for word: Variant in d["voices"][kind]:
			used.append(str(d["voices"][kind][word]))
	var breath: Dictionary = d.get("breath", {})
	if not breath.is_empty():
		_check_every(breath, "breath", errors)
		used.append(str(breath.get("sound", "")))
	var foes: Dictionary = d.get("foes", {})
	if not foes.is_empty():
		_check_every(foes, "foes", errors)
		for key: String in ["laugh", "swing"]:
			if foes.has(key):
				used.append(str(foes[key]))
		for kind: Variant in foes.get("sounds", {}):
			used.append(str(foes["sounds"][kind]))
	for armor: Variant in (d.get("gear", {}) as Dictionary):
		used.append(str(d["gear"][armor]))
	for event: String in used:
		if not events.has(event):
			errors.append("нет события «%s» в data/sounds.json" % event)
	return errors


static func _check_every(row: Dictionary, where: String, errors: Array[String]) -> void:
	var every: Array = row.get("every", [])
	if every.size() != 2 or float(every[0]) <= 0.0 or float(every[1]) < float(every[0]):
		errors.append("%s: every — две паузы в секундах, меньшая — первой" % where)
