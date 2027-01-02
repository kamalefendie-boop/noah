class_name Seeker
extends RefCounted
## Как человек ищет Ноя: идёт туда, где видит его сам или где его видят другие; не видят — туда, где Ной
## спит; потом обходит лагерь. Общее для бед (Troubles, #680) и приказов (Orders, #756). Своего состояния
## нет: что ищущий помнит (где видел Ноя в последний раз, смотрел ли уже у подстилки), хранит тот, кто зовёт.

const NOWHERE: Array[int] = [-1, -1]
## Сколько мест поближе к Ною перебирают, когда его никто не видит.
const ASKED: int = 4


## Ищущий видит Ноя сам или ему покажут. alone — никого не спрашивает.
static func knows_where(who: String, alone: bool = false) -> bool:
	return Perception.can_see(who, "noah") or not alone and pointed(who)


## Кто-то видит Ноя и покажет, где он: не друг и не тот, кто его боится.
static func pointed(who: String) -> bool:
	for code: String in ArcData.npc_codes():
		if code != who and Perception.present(code) and not Relations.friend(code) and not Relations.avoids(code) \
				and Perception.can_see(code, "noah"):
			return true
	return false


## Дошёл до Ноя: рядом и видит его; вплотную найдёт и со спины, но не спрятавшегося.
static func found(who: String, reach: int) -> bool:
	var near: int = Grid.metres(WorldState.person_cell(who), WorldState.noah_cell())
	return near <= reach and (Perception.can_see(who, "noah") or near <= 1 and not WorldState.hidden)


## Куда идти сейчас: {cell, last, bed} — и что ищущий теперь помнит. cell.x < 0 — стоять.
## bed_only — только там, где Ной спит, или где увидел сам; zone — где обходить.
static func next_step(who: String, last: Array[int], bed: bool, zone: String, s: int, bed_only: bool = false) -> Dictionary:
	var at: Vector2i = WorldState.person_cell(who)
	var goal: Vector2i = Vector2i(-1, -1)
	var mem: Array[int] = last.duplicate()
	if mem != NOWHERE:
		goal = Vector2i(mem[0], mem[1])
		if Grid.metres(at, goal) <= 1:
			mem = NOWHERE.duplicate()
	elif not bed or bed_only:
		goal = Hunts._bed_spot(who)
		bed = Grid.metres(at, goal) <= 1
	else:
		goal = corner(who, zone, s)  # там нет — обходит лагерь
		mem = [goal.x, goal.y]
	return {"cell": goal, "last": mem, "bed": bed}


## Куда заглянуть дальше: люди помнят, в какой стороне видели Ноя, — одно из ASKED мест ближе всего к нему. Ной
## спрятался — никто не знает: любое место лагеря.
static func corner(who: String, zone: String, s: int) -> Vector2i:
	var places: Array = []
	for z: String in Schedules.spots:
		var spots: Array = Schedules.spots[z]
		if not spots.is_empty() and Rules.in_zone(spots[0], zone):
			places.append([0 if WorldState.hidden else Grid.metres(spots[0], WorldState.noah_cell()), z])
	if places.is_empty():
		return Vector2i(-1, -1)
	places.sort()
	var count: int = places.size() if WorldState.hidden else mini(ASKED, places.size())
	return Schedules.spots[places[Rng.world_roll(who, s, "trouble_look", count)][1]][0]
