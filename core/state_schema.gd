class_name StateSchema
extends RefCounted
## Формы данных мира и головы, общие для нижнего слоя (раздел 4 «Слои»): состояния людей, типы
## изменений мира, запись жизни, запись летописи. Нижний слой (WorldState, Head) берёт их отсюда,
## а не из модулей, которые сами стоят выше и зовут его.

## Состояния людей (раздел 12). Числа — в пределах min..max, mood — из списка.
const NPC_STATES: Dictionary = {
	"drunk": {"min": 0, "max": 2, "default": 0},
	"mood": {"values": ["calm", "angry"], "default": "calm"},
	"awake": {"min": 0, "max": 1, "default": 1},
	"alert": {"min": 0, "max": 1, "default": 0},
	## Долг между человеком и Ноем в любую сторону (раздел 15, «Защита Ноя»): 1 — есть.
	"debt": {"min": 0, "max": 1, "default": 0},
	## Подкуплен заранее (доносчица взяла вино и молчит до конца жизни): 1 — да.
	"bribed": {"min": 0, "max": 1, "default": 0},
	## Ной ударил его жестоким словом (раздел 8, «Жестокие реплики»): 1 — до конца жизни; значок «зол».
	"hurt": {"min": 0, "max": 1, "default": 0},
}

## Исполнитель смерти, которого Ной не видел (каркас, раздел 2; #116).
const UNKNOWN_EXECUTOR: String = "unknown"

## Виды облегчения стресса (раздел 5, «Три источника облегчения»).
## important_fact — устарело (#120, шаг 3): облегчения за важный факт больше нет, вид принимается в
## данных, пока серая арка не переведена (#129). Опоры ролей: альтруист — closeness, rescue; трикстер —
## spite, deceit; злодей — revenge, threaten (запугивание сработало; до #281 звалось fear); одиночка — safety; всем — overcome.
const RELIEF_KINDS: Array[String] = ["important_fact", "rescue", "closeness", "spite", "revenge", "overcome",
		"deceit", "threaten", "safety"]
## Старые имена видов облегчения в stress.json → relief (#281: слово fear значило четыре вещи).
const RELIEF_RENAMED: Dictionary = {"fear": "threaten"}

## Типы изменений мира (Отклик, #122).
## Грани черт людей (каркас, раздел 8; #124): закрытый список.
const FACETS: Array[String] = ["threat", "anger", "guards", "weakness", "want", "fear", "routine"]
## Грани замысла (#127): желание и страх именного — из <арка>/designs.json, не из каталога черт.
const WANT: String = "want"
const FEAR: String = "fear"
const DESIGN_FACETS: Array[String] = [WANT, FEAR]
## Черта-грань «распорядок»: открывается распорядком, не проявлением.
const ROUTINE: String = "routine"
## Умение учителя (#120): черта «teaches:<навык>» в npcs.json → character — без грани, своё проявление
## обязательно; увидел Ной его за работой — навык учителя входит в колоду карт.
const TEACHES: String = "teaches"

## Поступки Ноя, которые сдвигают отношения (#125; data/relations.json → acts): закрытый список.
const RELATION_ACTS: Array[String] = ["assault", "murder", "theft", "caught", "lie_exposed", "cruel", "threat",
		"closeness", "idle", "deed"]

const CHANGE_TYPES: Array[String] = ["died", "wounded", "item_lost", "item_found", "revealed",
		"role_changed", "relation_changed", "left", "arrived", "place_changed", "noah_acted"]


static func default_states() -> Dictionary:
	var out: Dictionary = {}
	for key: String in NPC_STATES:
		out[key] = (NPC_STATES[key] as Dictionary)["default"]
	return out


## Запись жизни (Recorder) из JSON — к нужным типам.
static func life_record(d: Variant) -> Dictionary:
	var src: Dictionary = d if d is Dictionary else {}
	var cmds: Array = []
	for c: Variant in src.get("commands", []):
		var entry: Array = c
		cmds.append([int(entry[0]), int(entry[1]), str(entry[2])])
	var fps: Array = []
	for f: Variant in src.get("fingerprints", []):
		var entry: Array = f
		fps.append([int(entry[0]), str(entry[1])])
	return {"commands": cmds, "fingerprints": fps, "frozen_until": int(src.get("frozen_until", 0))}


## Запись летописи (Outcomes) из JSON — к нужным типам.
static func chronicle_record(e: Variant) -> Dictionary:
	var src: Dictionary = e
	var lines: Array = []
	for l: Variant in src.get("epilogue", []):
		lines.append(str(l))
	var legacy: Array = []
	for l: Variant in src.get("legacy", []):
		legacy.append(str(l))
	return {
		"arc": str(src.get("arc", "")),
		"outcome": str(src.get("outcome", "")),
		"title": str(src.get("title", "")),
		"text": str(src.get("text", "")),
		"epilogue": lines,
		"legacy": legacy,
		"lives": int(src.get("lives", 0)),
		"deaths": int(src.get("deaths", 0)),
		"stage": str(src.get("stage", "")),
		"cracked": bool(src.get("cracked", false)),
		"limit": bool(src.get("limit", false)),
	}
