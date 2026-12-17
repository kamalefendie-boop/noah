class_name WorldChanges
extends RefCounted
## Сравниваем только наблюдаемые поля на границах шага, в том числе шага без
## продвижения времени. Промежуточные перекладывания одной вещи — не находки.
## Объект живёт один шаг. Восстановление снимка не создаёт новых событий.

var _wounds: int
var _known: int
var _people: Array = []
var _objects: Dictionary
var _items: Dictionary
var _ground: Array
## Лица (#247): шкалы отношений (копия FacesState.rel) и носители ролей в начале шага.
var _rel: Dictionary
var _roles: Dictionary = {}


func _init() -> void:
	_wounds = WorldState.noah_wounds
	_known = WorldState.learned.size()
	_objects = WorldState.objects.duplicate()
	_items = WorldState.items.duplicate(true)
	_ground = WorldState.ground.duplicate()
	_rel = FacesState.of().rel.duplicate(true)
	for role: String in Roles.ids():
		_roles[role] = Roles.holder(role)
	# WorldState.restore собирает людей в постоянном порядке кодов.
	for id: String in WorldState.npcs:
		var npc: Dictionary = WorldState.npcs[id]
		_people.append(npc.out)
		_people.append(npc.wounds)
		_people.append(npc.states.debt)


func finish() -> void:
	if WorldState.noah_wounds > _wounds:
		Responses.record("wounded", {"who": "noah", "cell": _cell_of("noah")})
	var i: int = 0
	for id: String in WorldState.npcs:
		var npc: Dictionary = WorldState.npcs[id]
		if npc.wounds > _people[i + 1]:
			Responses.record("wounded", {"who": id, "cell": _cell_of(id)})
		if npc.out != _people[i]:
			if npc.out == "dead":
				Responses.record("died", {"who": id, "cell": _cell_of(id)})
			elif npc.out == "":
				Responses.record("arrived", {"who": id})
			elif _people[i] == "":
				Responses.record("left", {"who": id})
		if npc.states.debt != _people[i + 2]:
			Responses.record("relation_changed", {"who": id, "other": "noah", "relation": "debt"})
		i += 3
	_faces()
	if _items != WorldState.items:
		_inventory()
	if _ground != WorldState.ground:
		var added: Array = WorldState.ground.duplicate()
		for item: Array in _ground:
			if added.has(item):
				added.erase(item)
			else:
				Responses.record("item_lost", {"cell": "%d,%d" % [item[0], item[1]], "item": item[2]})
		for item: Array in added:
			Responses.record("item_found", {"cell": "%d,%d" % [item[0], item[1]], "item": item[2]})
	for j: int in range(_known, WorldState.learned.size()):
		Responses.record("revealed", {"who": "noah", "fact": WorldState.learned[j]})
	for id: String in WorldState.objects:
		if _objects.get(id) != WorldState.objects[id]:
			Responses.record("place_changed", {"object": id, "state": WorldState.objects[id]})


## Где это случилось — для следов (WorldTraces): человек потом уходит, а след остаётся.
static func _cell_of(who: String) -> String:
	var c: Vector2i = WorldState.person_cell(who)
	return "%d,%d" % [c.x, c.y]


func _inventory() -> void:
	var now: Dictionary = WorldState.items
	var lost: Array = _items.pockets
	var found: Array = now.pockets.duplicate()
	if _items.hands != "":
		lost.append(_items.hands)
	if now.hands != "":
		found.append(now.hands)
	for id: String in lost:
		if found.has(id):
			found.erase(id)
		else:
			Responses.record("item_lost", {"who": "noah", "item": id})
	for id: String in found:
		Responses.record("item_found", {"who": "noah", "item": id})
	if now.knives != _items.knives:
		Responses.record("item_found" if now.knives > _items.knives else "item_lost",
				{"who": "noah", "slot": "knives"})


## Лица → Отклик (Г4 аудита 17.12; #247). Сдвиг доверия или страха — relation_changed: у шкал по 4–7
## ступеней, и у каждой своя подпись (relations.json → words), так что любой сдвиг и есть порог.
## Смена носителя роли (назначили, взял преемник, носитель выбыл) — role_changed. Порядок — по кодам.
func _faces() -> void:
	var now: Dictionary = FacesState.of().rel
	if now != _rel:
		var whos: Array = now.keys()
		whos.sort()
		for who: String in whos:
			var others: Array = (now[who] as Dictionary).keys()
			others.sort()
			for other: String in others:
				for scale: String in Relations.SCALES:
					var to: int = Relations.value(who, other, scale)
					var was: int = _was(who, other, scale)
					if to != was:
						Responses.record("relation_changed", {"who": who, "other": other, "relation": scale,
								"dir": "up" if to > was else "down", "level": str(to)})
	for role: String in Roles.ids():
		var holder: String = Roles.holder(role)
		if holder != str(_roles.get(role, "")):
			Responses.record("role_changed", {"role": role, "who": holder, "was": str(_roles.get(role, ""))})


## Шкала в начале шага: из копии, иначе — как в данных (Relations.value без изменений мира).
func _was(who: String, other: String, scale: String) -> int:
	var mine: Dictionary = _rel.get(who, {})
	if mine.has(other) and (mine[other] as Dictionary).has(scale):
		return int(mine[other][scale])
	var nd: Dictionary = ArcData.npcs().get(who, {})
	var base: Dictionary = nd.get("to_noah", {}) if other == Relations.NOAH else (nd.get("relations", {}) as Dictionary).get(other, {})
	return int(base.get(scale, 0))
