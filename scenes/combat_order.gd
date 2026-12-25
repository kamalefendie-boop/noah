extends RefCounted
## Порядок показа чужого хода (#647). Бой уже посчитан; здесь решается только, что показать друг за
## другом, а что — одновременно. Всё, что касается Ноя, идёт по одному (main); драка в стороне (aside)
## идёт рядом и ждёт лишь тех событий, без которых выглядела бы неверно: своего прежнего действия,
## действия соперника и освободившейся клетки. Числа — data/combat_show.json.
const DATA_PATH: String = "res://data/combat_show.json"
const NUMBERS: Array[String] = ["step_near", "step_far", "turn", "pace_min", "pace_max", "budget", "lanes"]
const KINDS: Array[String] = ["hit", "grab", "step", "turn"]
static var _conf: Dictionary = {}

## То, что касается Ноя, по порядку; строки боя (say) — сразу за своим событием.
var main: Array[Dictionary] = []
## Драка в стороне по порядку; строки боя лежат в самом событии (says).
var aside: Array[Dictionary] = []
## Во сколько раз быстрее идут чужие удары в этом показе.
var pace: float = 1.0


static func conf() -> Dictionary:
	if _conf.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if data is Dictionary:
			_conf = data
		else:
			push_error("combat_show.json: не прочитать")
			_conf = {"_broken": true}
	return _conf


static func num(key: String) -> float:
	return float(conf().get(key, 1.0))


## Ошибки данных (тест).
static func check() -> Array[String]:
	var errors: Array[String] = []
	for key: String in NUMBERS:
		if not (conf().get(key) is float) or num(key) <= 0.0:
			errors.append("combat_show.json: %s — число больше 0" % key)
	if errors.is_empty() and (num("pace_min") < 1.0 or num("pace_max") < num("pace_min")):
		errors.append("combat_show.json: pace_min от 1 и не больше pace_max")
	var cost: Variant = conf().get("cost")
	for kind: String in KINDS:
		if not (cost is Dictionary) or not ((cost as Dictionary).get(kind) is float):
			errors.append("combat_show.json: cost.%s — число" % kind)
	return errors


## Касается ли событие Ноя: он бьёт или его бьют и хватают, боец идёт к нему или прикрывает его.
## slow — бой отметил ход того, чей план нацелен на Ноя; удар по другому в этом ходу — уже драка в стороне.
static func near(e: Dictionary, covering: Array[String] = []) -> bool:
	if e.has("near"):
		return bool(e["near"])
	return str(e["who"]) == Combat.NOAH or str(e.get("target", "")) == Combat.NOAH or covering.has(str(e["who"])) \
			or bool(e.get("slow", false)) and str(e["k"]) in ["step", "turn", "face"]


## Кто в этом ходу прикрывал Ноя. План бойца не меняется, пока показ хода не кончился.
static func guards() -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return out
	for uid: String in Combat.unit_ids(c):
		if CombatMemory.intent_of(c, uid).begins_with("guard"):
			out.append(uid)
	return out


## events — пачка Combat.show_events, from — где кто стоял до хода ([x, y, направление]).
static func arrange(events: Array[Dictionary], from: Dictionary, covering: Array[String] = []) -> RefCounted:
	var order: RefCounted = new()
	order.call("_arrange", events, from, covering)
	return order


func _arrange(events: Array[Dictionary], from: Dictionary, covering: Array[String]) -> void:
	var beats: Array[Dictionary] = []
	var opening: Array[Dictionary] = []
	for source: Dictionary in events:
		var e: Dictionary = source.duplicate(true)
		if str(e["k"]) == "say":
			if beats.is_empty():
				opening.append(e)
			else:
				(beats.back()["says"] as Array).append(e)
			continue
		e["n"] = beats.size()
		e["says"] = []
		e["near"] = near(e, covering)
		beats.append(e)
	_approach(beats)
	_link(beats, from)
	if not beats.is_empty() and not beats.any(func(e: Dictionary) -> bool: return e["near"]):
		_lead(beats)
	main.append_array(opening)
	for e: Dictionary in beats:
		if bool(e["near"]) or e.has("lead"):
			main.append(e)
			main.append_array(e["says"])
			e["says"] = []
		else:
			aside.append(e)
	var ends: Array[float] = _ends(beats)
	pace = clampf((0.0 if ends.is_empty() else float(ends.max())) / num("budget"), num("pace_min"), num("pace_max"))


## Шаги, которыми боец подошёл и ударил Ноя, — тоже дело Ноя, даже если план хода был другой.
func _approach(beats: Array[Dictionary]) -> void:
	var next: Dictionary = {}
	for i: int in range(beats.size() - 1, -1, -1):
		var e: Dictionary = beats[i]
		var who: String = str(e["who"])
		if str(e["k"]) in ["step", "turn"] and next.has(who):
			e["near"] = bool(e["near"]) or bool(next[who]["near"])
		next[who] = e


## after — номера событий, которые должны кончиться раньше.
func _link(beats: Array[Dictionary], from: Dictionary) -> void:
	var last: Dictionary = {}
	var at: Dictionary = {}
	var left: Dictionary = {}
	var barrier: int = -1
	for uid: Variant in from:
		at[str(uid)] = Vector2i(int(from[uid][0]), int(from[uid][1]))
	for e: Dictionary in beats:
		var n: int = e["n"]
		var after: Dictionary = {}
		if barrier >= 0:
			after[barrier] = true
		var who: String = str(e["who"])
		var target: String = str(e.get("target", ""))
		if str(e["k"]) == "knife":
			# Нож Ноя в засаде рассекает показ: до броска кончается всё прежнее, после — всё остальное.
			for i: int in range(n):
				after[i] = true
			barrier = n
		for uid: String in [who, target]:
			if last.has(uid):
				after[last[uid]] = true
		if str(e["k"]) == "step":
			if left.has(e["cell"]):
				after[left[e["cell"]]] = true
			if at.has(who):
				left[at[who]] = n
			at[who] = e["cell"]
		if bool(e.get("killed", false)) and at.has(target):
			left[at[target]] = n
		last[who] = n
		if target != "":
			last[target] = n
		after.erase(n)
		e["after"] = after.keys()


## Ноя в показе нет — на главной дорожке идёт самая длинная цепочка чужих событий.
func _lead(beats: Array[Dictionary]) -> void:
	var ends: Array[float] = _ends(beats)
	var n: int = ends.find(ends.max())
	while n >= 0:
		beats[n]["lead"] = true
		var before: int = -1
		for i: int in beats[n]["after"]:
			if before < 0 or ends[i] > ends[before]:
				before = i
		n = before


## Когда кончится каждое событие, если чужая драка идёт с обычной скоростью (секунды).
static func _ends(beats: Array[Dictionary]) -> Array[float]:
	var ends: Array[float] = []
	var cost: Dictionary = conf().get("cost", {})
	for e: Dictionary in beats:
		var start: float = 0.0
		for n: int in e["after"]:
			start = maxf(start, ends[n])
		ends.append(start + (0.0 if bool(e["near"]) else float(cost.get(str(e["k"]), 0.0))))
	return ends


## Можно ли уже начинать: всё, что должно быть раньше, показано.
static func ready(e: Dictionary, done: Dictionary) -> bool:
	for n: int in e.get("after", []):
		if not done.has(n):
			return false
	return true
