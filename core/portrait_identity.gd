class_name PortraitIdentity
extends RefCounted
## Внешность и имя не меняют данные мира и не расходуют его случайные числа.
## Каждая черта имеет свой ключ, поэтому добавление шрамов не поменяет носы.

static var _data: Dictionary = {}
static var _groups: Dictionary = {}
static var _seed: int = -1


static func catalog() -> Dictionary:
	if _data.is_empty():
		_data = ArcData.load_json("res://data/portrait_parts.json")
	return _data


static func _index(key: String, count: int) -> int:
	return key.sha256_text().left(8).hex_to_int() % count


static func recipe(person: String, playthrough: int) -> Dictionary:
	var data: Dictionary = catalog()
	var result: Dictionary = {}
	for part: String in data.parts:
		var key: String = "%d/%s/%s" % [playthrough, person, part]
		var chance: int = int(data.chance.get(part, 100))
		var rows: Array = data.parts[part]
		result[part] = -1 if _index(key + "/visible", 100) >= chance else _index(key, rows.size())
	return result


static func eligible(person: Dictionary) -> bool:
	return str(person.get("nameless", "")) != "" and not person.has("portrait") and not bool(person.get("woman", false))


## Только номерные подписи людей без сюжетного кода. Имена и уникальные подписи остаются авторскими.
static func numbered(unit: Dictionary) -> bool:
	if str(unit.get("npc", "")) != "" or str(unit.get("kind", "")) != "human" or bool(unit.get("woman", false)):
		return false
	var label: String = str(unit.get("name", "")).to_lower().strip_edges()
	var last: String = label.get_slice(" ", label.get_slice_count(" ") - 1)
	return last.is_valid_int() and label.trim_suffix(last).strip_edges() in catalog().roles


static func key_for(code: String) -> String:
	return ArcData.arc_id() + "/npc/" + code


static func given_name(person: String, group: String, ids: Array[String]) -> String:
	if Head.playthrough_seed != _seed:
		_groups.clear()
		_seed = Head.playthrough_seed
	ids = ids.duplicate()
	ids.sort()
	var key: String = group + ":" + JSON.stringify(ids)
	if not _groups.has(key):
		var pool: Array = catalog().names.duplicate()
		for nd: Dictionary in ArcData.npcs().values():
			pool.erase(str(nd.get("name", "")))
		var roster: Dictionary = {}
		for uid: String in ids:
			if pool.is_empty():
				break
			roster[uid] = pool.pop_at(_index("%d/%s/name" % [_seed, uid], pool.size()))
		_groups[key] = roster
	return str(_groups[key].get(person, ""))


## Состав по определению боя, чтобы потеря товарища не сменила имя выжившему.
static func unit_name(person: String, group: String, battle: Dictionary, definition: Dictionary) -> String:
	var ids: Array[String] = []
	for entry: Dictionary in definition.get("units", []):
		if numbered(entry):
			ids.append(group + str(entry.id))
	if not ids.has(person):
		ids.clear()
		for uid: String in battle.units:
			if numbered(battle.units[uid]):
				ids.append(group + uid)
	return given_name(person, group, ids)


static func npc_name(code: String, original: String) -> String:
	if Head.playthrough_seed == 0 or not eligible(ArcData.npcs().get(code, {})):
		return original
	var ids: Array[String] = []
	for uid: String in ArcData.npc_codes():
		if eligible(ArcData.npcs()[uid]):
			ids.append(key_for(uid))
	var name: String = given_name(key_for(code), ArcData.arc_id(), ids)
	return name if name != "" else original
