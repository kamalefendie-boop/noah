class_name SoundMood
extends Node
## Звук отвечает на место и состояние Ноя (#559): стены, стадия стресса, опасность, рана, миг возврата и
## порядок громкости. Числа — data/sound_mood.json, шины — default_bus_layout.tres:
## Outside (лагерь и природа вокруг) → Ambience; MusicMood → Music; Wall… — за стеной → своя шина.
## Ползунки настроек стоят на прежних шинах и действуют на всё. Мир, слух людей и повтор этого не видят.
## Чужие шаги и голоса глушат только стены: стресс и опасность их не трогают — на слухе держится скрытность.

const DATA: String = "res://data/sound_mood.json"
const OPEN_HZ: float = 20000.0
const BEAT: float = 0.1
## Обычная шина → шина, которой правит настроение.
const MOOD_BUS: Dictionary = {"Ambience": "Outside", "Music": "MusicMood"}

var data: Dictionary = {}
var outside_db: float = 0.0
var outside_hz: float = OPEN_HZ
var music_db: float = 0.0
## Секунд до конца: провал фона после «заметил», приглушение важным звуком, тишина и музыка после возврата.
var alert_left: float = 0.0
var duck_left: float = 0.0
var silence_left: float = 0.0
var music_left: float = 0.0
## Тревожная музыка (#576): секунд ещё играть; _watched — сколько секунд подряд к Ною присматриваются.
var tense_left: float = 0.0
var _watched: float = 0.0
var _duck_db: float = 0.0
## Лагерь после тишины возврата включается разом.
var sudden: bool = false
var _breaths: Array = []
## После черноты обычный день оглушает: столько секунд лагерь громче себя, потом стихает до нормы (#604).
var loud_left: float = 0.0
var _heart_left: float = 0.0
var _wound_time: float = -1.0
var _beat: float = 0.0
var _now: Dictionary = {}
var _rooms: Dictionary = {}
var _arc: String = "?"


func _ready() -> void:
	reload()
	Perception.spotted.connect(func(who: String) -> void:
		if not Sfx.hidden() and seen_by(who):
			alert_left = num("alert", "seconds"))


func reload() -> void:
	var d: Variant = ArcData.load_json(DATA)
	data = d if d is Dictionary else {}
	_arc = "?"
	calm()


## Всё как обычно: новая игра, меню, показ смерти.
func calm() -> void:
	alert_left = 0.0
	duck_left = 0.0
	silence_left = 0.0
	loud_left = 0.0
	music_left = 0.0
	tense_left = 0.0
	_watched = 0.0
	sudden = false
	outside_db = 0.0
	outside_hz = OPEN_HZ
	music_db = 0.0
	_now = {}
	_heart_left = 0.0
	_end_wound()
	_apply()


func num(section: String, key: String, common: float = 0.0) -> float:
	return float((data.get(section, {}) as Dictionary).get(key, common))


# --- стены -----------------------------------------------------------------

## Постройка, на полу которой клетка; под открытым небом — "".
func room_of(cell: Vector2i) -> String:
	if _arc != ArcData.dir():
		_arc = ArcData.dir()
		_rooms.clear()
		var rooms: Dictionary = ArcData.map().get("rooms", {})
		for id: Variant in rooms:
			for c: Variant in rooms[id]:
				var at: Vector2i = c if c is Vector2i else Vector2i(int(c[0]), int(c[1]))
				_rooms[at] = str(id)
	return str(_rooms.get(cell, ""))


## Шина звука: bus — его обычная, noah и source — постройки, clear — от Ноя до источника видно.
static func route(bus: String, noah: String, source: String, clear: bool) -> String:
	var wall: bool = noah != source and not clear
	match bus:
		"Effects", "Voices":
			return "Wall" + bus if wall else bus
		"Ambience":
			if source == "":
				return "Outside"
			return "WallAmbience" if wall else bus
	return bus


## Шина звука события, который раздаётся в мире из at.
func bus_at(bus: String, at: Vector3) -> String:
	var noah: Vector2i = WorldState.noah_cell()
	var cell: Vector2i = Vector2i(floori(at.x), floori(at.z))
	var a: String = room_of(noah)
	var b: String = room_of(cell)
	return route(bus, a, b, a == b or Perception.line_clear(noah, cell))


# --- состояние --------------------------------------------------------------

static func seen_by(who: String) -> bool:
	return WorldState.combat.is_empty() and WorldState.npcs.has(who) and Perception.present(who) and Perception.can_see("noah", who)


## Что сейчас: stage, inside, hush, alert, danger, night, fight.
func read(state: String) -> Dictionary:
	var out: Dictionary = {"stage": str(Growth.stage().get("id", "")), "inside": room_of(WorldState.noah_cell()) != "",
			"fight": state == "combat", "hush": false, "alert": false, "watched": false,
			"night": Clock.day_part(WorldState.step) in ["night", "deep_night"]}
	if state != "camp":
		return out
	out["hush"] = WorldState.sneak and Perception.access_at(WorldState.noah_cell()) != "allowed"
	out["alert"] = alert_left > 0.0
	for who: String in ArcData.npc_codes():
		var n: Dictionary = WorldState.npcs.get(who, {})
		if n.is_empty():
			continue
		if int(n.get("chase", 0)) > 0:
			out["alert"] = true
		elif int(n.get("notice", 0)) > 0 and seen_by(who):
			out["watched"] = true
	return out


static func danger(now: Dictionary) -> bool:
	for key: String in ["fight", "hush", "alert", "watched"]:
		if bool(now.get(key, false)):
			return true
	return false


## Повод для тревоги: гонятся или только что заметили — сразу, присматриваются — через delay секунд.
func _tension(delta: float) -> void:
	tense_left = maxf(0.0, tense_left - delta)
	_watched = _watched + delta if bool(_now.get("watched", false)) else 0.0
	if bool(_now.get("fight", false)):
		tense_left = 0.0
	elif bool(_now.get("alert", false)) or _watched > num("tension", "delay", 1.0):
		tense_left = num("tension", "hold", 9.0)


## К чему стремится звук: громкость лагеря и музыки, срез лагеря. Причины складываются, срез — самый глухой.
static func wanted(d: Dictionary, now: Dictionary) -> Dictionary:
	var parts: Array[Dictionary] = [(d.get("stages", {}) as Dictionary).get(str(now.get("stage", "")), {})]
	for key: String in ["inside", "hush"]:
		if bool(now.get(key, false)):
			parts.append(d.get(key, {}))
	if bool(now.get("alert", false)):
		parts.append(d.get("alert", {}))
	var out: Dictionary = {"outside_db": 0.0, "music_db": 0.0, "outside_hz": OPEN_HZ}
	for p: Dictionary in parts:
		out["outside_db"] = float(out["outside_db"]) + float(p.get("outside_db", 0.0))
		out["music_db"] = minf(float(out["music_db"]), float(p.get("music_db", 0.0)))
		out["outside_hz"] = minf(float(out["outside_hz"]), float(p.get("outside_hz", OPEN_HZ)))
	if bool(now.get("tense", false)):  # тревожная музыка слышна и там, где тишина прогнала обычную
		out["music_db"] = 0.0
	return out


## Слышно ли сердце: стадия и повод (danger, night, always).
static func heart_beats(d: Dictionary, now: Dictionary) -> bool:
	var when: Array = ((d.get("stages", {}) as Dictionary).get(str(now.get("stage", "")), {}) as Dictionary).get("heart", [])
	return when.has("always") or (when.has("night") and bool(now.get("night", false))) or (when.has("danger") and danger(now))


# --- ход времени ------------------------------------------------------------

## Раз в кадр из Sfx. state — menu, death, camp, combat.
func advance(delta: float, state: String) -> void:
	if state in ["menu", "death"]:
		if not _now.is_empty() or _wound_time >= 0.0:
			calm()
		return
	alert_left = maxf(0.0, alert_left - delta)
	duck_left = maxf(0.0, duck_left - delta)
	music_left = maxf(0.0, music_left - delta)
	_return(delta)
	_wound(delta)
	_beat += delta
	if _now.is_empty() or _beat >= BEAT:
		_beat = 0.0
		_now = read(state)
	_tension(delta)
	_now["tense"] = tense_left > 0.0
	var goal: Dictionary = wanted(data, _now)
	var ducked: float = _duck_db if duck_left > 0.0 else 0.0
	var fall: float = num("speed", "alert", 70.0) if bool(_now["alert"]) or duck_left > 0.0 else num("speed", "fall", 16.0)
	if loud_left > 0.0:
		loud_left -= delta
		outside_db = num("back", "loud_db", 14.0)
	else:
		outside_db = _toward(outside_db, float(goal["outside_db"]) + ducked, fall, delta)
	music_db = _toward(music_db, float(goal["music_db"]) + ducked, fall, delta, num("tension", "rise", 40.0) if tense_left > 0.0 else -1.0)
	var octave: float = move_toward(log(outside_hz) / log(2.0), log(float(goal["outside_hz"])) / log(2.0), num("speed", "hz", 6.0) * delta)
	outside_hz = pow(2.0, octave)
	_apply()
	_heart(delta)


func _toward(value: float, goal: float, fall: float, delta: float, rise: float = -1.0) -> float:
	return move_toward(value, goal, (fall if goal < value else rise if rise > 0.0 else num("speed", "rise", 5.0)) * delta)


func _heart(delta: float) -> void:
	if not Clock.running or Clock.stopped() or not heart_beats(data, _now):
		return
	_heart_left -= delta
	if _heart_left > 0.0:
		return
	_heart_left = num("heart", "danger" if danger(_now) else "calm", 1.4)
	Sfx.play("noah_heart", "", float((data["stages"][_now["stage"]] as Dictionary).get("heart_db", 0.0)))


func _apply() -> void:
	_volume("Outside", outside_db)
	_volume("MusicMood", music_db)
	var i: int = AudioServer.get_bus_index("Outside")
	if i >= 0 and AudioServer.get_bus_effect_count(i) > 0:
		(AudioServer.get_bus_effect(i, 0) as AudioEffectFilter).cutoff_hz = outside_hz


static func _volume(bus: String, db: float) -> void:
	var i: int = AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, db)


## Важный звук (duck в data/sounds.json) приглушает фон на seconds.
func duck(db: float, seconds: float) -> void:
	_duck_db = minf(db, _duck_db) if duck_left > 0.0 else db
	duck_left = maxf(duck_left, seconds)


# --- рана ---------------------------------------------------------------------

## Тяжёлая ли рана: удар в спину или осталась последняя. Смертельная — нет: у смерти свой показ.
static func heavy(word: String, wounds: int) -> bool:
	if wounds >= Combat.NOAH_WOUNDS_MAX:
		return false
	return word == "в спину" or (word == "ранен" and wounds >= Combat.NOAH_WOUNDS_MAX - Combat.WOUND_HALVES)


func hurt() -> void:
	_wound_time = 0.0


func _wound(delta: float) -> void:
	if _wound_time < 0.0:
		return
	_wound_time += delta
	var hz: float = wound_hz(data.get("wound", {}), _wound_time)
	if hz < 0.0:
		_end_wound()
		return
	var filter: AudioEffectFilter = _master_filter()
	if filter != null:
		filter.cutoff_hz = hz
		AudioServer.set_bus_effect_enabled(0, 0, hz < OPEN_HZ)


## Срез всего звука через time секунд после раны; рана отзвучала — -1.
static func wound_hz(w: Dictionary, time: float) -> float:
	var t: float = time - float(w.get("delay", 0.1))
	var hold: float = float(w.get("hold", 0.4))
	var back: float = maxf(0.01, float(w.get("back", 0.4)))
	if t < 0.0:
		return OPEN_HZ
	if t < hold:
		return float(w.get("hz", 420.0))
	if t >= hold + back:
		return -1.0
	return float(w.get("hz", 420.0)) * pow(OPEN_HZ / float(w.get("hz", 420.0)), (t - hold) / back)


func _end_wound() -> void:
	_wound_time = -1.0
	var filter: AudioEffectFilter = _master_filter()
	if filter != null:
		filter.cutoff_hz = OPEN_HZ
		AudioServer.set_bus_effect_enabled(0, 0, false)


static func _master_filter() -> AudioEffectFilter:
	return AudioServer.get_bus_effect(0, 0) as AudioEffectFilter if AudioServer.get_bus_effect_count(0) > 0 else null


# --- миг возврата ---------------------------------------------------------------

## Показ смерти кончился: тишина и дыхание, потом лагерь разом — мир не заметил, что Ной умер.
func returned() -> void:
	calm()
	silence_left = num("back", "silence", 1.6)
	music_left = num("back", "music", 14.0)
	_breaths = ((data.get("back", {}) as Dictionary).get("breaths", []) as Array).duplicate()


## Глаза распахнулись — и сразу обычный день (#522): тишины нет, вдох Ноя играет сам показ.
func awake() -> void:
	calm()
	music_left = num("back", "music", 14.0)
	_breaths = []
	sudden = true
	loud_left = num("back", "loud", 0.45)
	Sfx.life.burst(num("back", "burst_now", 0.4))


func _return(delta: float) -> void:
	if silence_left <= 0.0:
		return
	silence_left -= delta
	var passed: float = num("back", "silence", 1.6) - silence_left
	while not _breaths.is_empty() and passed >= float(_breaths[0]):
		_breaths.pop_front()
		Sfx.play("noah_breath")
	if silence_left <= 0.0:
		silence_left = 0.0
		sudden = true
		Sfx.life.burst(num("back", "burst", 1.4))
