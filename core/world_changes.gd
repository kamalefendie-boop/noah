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


func _init() -> void:
	_wounds = WorldState.noah_wounds
	_known = WorldState.learned.size()
	_objects = WorldState.objects.duplicate()
	_items = WorldState.items.duplicate(true)
	_ground = WorldState.ground.duplicate()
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
