class_name DeathChain
extends RefCounted
## Строка-цепочка причины смерти (#121; каркас, раздел 2 «Подача»): как к смерти пришло — «Щука
## поймал → «Петля»», «Ласка донёс → Хорст поймал → …», «Гоблин рубил всех на пути → …». Только для
## показа: системы кладут звенья в шаге, где это случилось (note), смерть в том же шаге забирает
## звенья этого шага в запись смерти (Head.deaths → chain). Логика мира звенья не читает. Слова —
## data/death_chain.json (общие).

const FILE: String = "res://data/death_chain.json"
## Виды звеньев: поймал (поимка), донёс (донос дошёл), рубил всех на пути (в бою убил других до Ноя).
const KINDS: Array[String] = ["caught", "reported", "rampage"]
## Почему удар в бою стал смертельным (#646): о самом Ное, без имени.
const STATES: Array[String] = ["spent", "exposed", "tired", "back", "down", "held"]

## Звенья текущего шага мира: [шаг, вид, кто, за что].
static var _links: Array = []
static var _d: Dictionary = {}


static func note(kind: String, who: String, what: String = "") -> void:
	var keep: Array = []
	for l: Variant in _links:
		if int((l as Array)[0]) == WorldState.step:
			keep.append(l)
	keep.append([WorldState.step, kind, who, what])
	_links = keep


## Звенья шага смерти: [[вид, кто, за что (если известно)]], по порядку.
static func take(step: int) -> Array:
	var out: Array = []
	for l: Variant in _links:
		var a: Array = l
		if int(a[0]) == step:
			out.append([str(a[1]), str(a[2])] if str(a[3]) == "" else [str(a[1]), str(a[2]), str(a[3])])
	_links = []
	return out


## Строка цепочки для записи смерти: звенья словами и в конце — смерть; звеньев нет — пусто.
static func words(d: Dictionary) -> String:
	var chain: Array = d.get("chain", [])
	if chain.is_empty():
		return ""
	_load()
	var parts: PackedStringArray = []
	for l: Variant in chain:
		var a: Array = l
		var why: String = reason(str(a[2])) if a.size() > 2 else ""
		parts.append(str(_d.get(str(a[0]), "")).replace("{name}", who_name(str(a[1]))) + ("" if why == "" else " " + why))
	parts.append("«%s»" % ArcData.death_words(str(d.get("cause", ""))))
	return str(_d.get("sep", " → ")).join(parts)


## Как дошло до смерти — отдельной фразой перед ней: «Сивый поймал в шатре капитана. »; звеньев нет — пусто.
static func how(d: Dictionary) -> String:
	var chain: Array = d.get("chain", [])
	if chain.is_empty():
		return ""
	_load()
	var parts: PackedStringArray = []
	for l: Variant in chain:
		var a: Array = l
		var why: String = reason(str(a[2])) if a.size() > 2 else ""
		parts.append(str(_d.get(str(a[0]), "")).replace("{name}", who_name(str(a[1]))) + ("" if why == "" else " " + why))
	var text: String = ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1) + ". "


## За что поймали, словами Ноя: место («в шатре капитана»), дело («за делом: …») или донос (#620). Чего не знаем — пусто.
static func reason(what: String) -> String:
	var kind: String = what.get_slice(":", 0)
	var id: String = what.trim_prefix(kind + ":")
	match kind:
		"zone":
			return str((ArcData.zones().get(id, {}) as Dictionary).get("label", ""))
		"action":
			var label: String = Actions.label_of(id)
			return "" if label == "" else "за делом: " + label.left(1).to_lower() + label.substr(1)
		Hunts.WHAT:
			return "по доносу"
	return ""


## Имя исполнителя: человек — именем, безымянный — прозвищем Ноя или подписью вида.
static func who_name(by: String) -> String:
	if ArcData.npcs().has(by):
		return ArcData.npc_name(by)
	var nick: String = Relations.nameless_name(by)
	if nick != "":
		return nick
	if by.begins_with("kind:"):
		return str((ArcData.kinds().get(by.trim_prefix("kind:"), {}) as Dictionary).get("name", by.trim_prefix("kind:")))
	return by


static func _load() -> void:
	if _d.is_empty():
		var raw: Variant = ArcData.load_json(FILE)
		if raw is Dictionary:
			_d = raw


static func check() -> Array[String]:
	_d = {}
	_load()
	var errors: Array[String] = []
	for k: String in KINDS:
		if not str(_d.get(k, "")).contains("{name}"):
			errors.append("death_chain.json: %s — нужна строка с {name}" % k)
	for k: String in STATES:
		if str(_d.get(k, "")) == "":
			errors.append("death_chain.json: %s — нужны слова" % k)
	return errors
