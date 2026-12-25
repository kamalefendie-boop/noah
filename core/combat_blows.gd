class_name CombatBlows
## Бой: какой удар нанесёт боец и по каким клеткам он пройдёт (решение автора 25.12.2026, #638, #645).
## У обычного бойца удар один — по виду оружия. У сильных свои: blows в данных бойца, коды — в
## data/combat.json → blows; каждый Ной узнаёт отдельно. Свой удар на ход один, известен с начала хода.

## Как ложится удар: цель и две соседние клетки по дуге; цель и клетка за ней.
const SHAPES: Array[String] = ["arc", "line"]
## Код удара -> {label, cells}.
static var KINDS: Dictionary = {}


## Свой удар бойца на этот ход; пусто — обычный.
static func own(c: Dictionary, uid: String) -> String:
	var list: Array = c["units"][uid].get("blows", [])
	return "" if list.is_empty() else str(list[Rng.combat_roll(str(c.get("start_fp", "")), uid, 3, list.size())])


## Под каким именем удар помнится: свой — своим, обычный — видом оружия.
static func kind(c: Dictionary, uid: String) -> String:
	var special: String = own(c, uid)
	return special if special != "" else CombatMemory.weapon_kind(c, uid)


## Клетки под замахом бойца по клетке at. Лёгкое оружие и копьё — только она; тяжёлое вблизи — дуга.
static func swing(c: Dictionary, uid: String, at: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [at]
	var from: Vector2i = Combat.pos(c, uid)
	if Rules.dist(from, at) != 1:
		return out
	var special: String = own(c, uid)
	var shape: String = str(KINDS[special]["cells"]) if special != "" else ("arc" if str(c["units"][uid]["weapon"]) == "heavy" else "")
	var dir: int = Rules.dir_towards(from, at)
	if shape == "line":
		out.append(at + WorldState.DIRS[dir])
	elif shape == "arc":
		for side: int in [-1, 1]:
			out.append(from + WorldState.DIRS[posmod(dir + side, 8)])
	return out


## Свой удар сильного задевает всех, кто под замахом, — и чужих, и своих.
static func sweep(c: Dictionary, uid: String, target: String) -> void:
	if own(c, uid) == "":
		return
	var under: Array[Vector2i] = swing(c, uid, Combat.pos(c, target))
	for id: String in Combat.all(c):
		if id != uid and id != target and Combat.active(c, id) and under.has(Combat.pos(c, id)):
			graze(c, uid, id)


## Замах достал того, в кого не метили. Своего за это не невзлюбят: драки внутри стороны нет.
static func graze(c: Dictionary, by: String, id: String) -> void:
	if id == Combat.NOAH:
		CombatStrikes.land(c, by, id, "", true)
		return
	var u: Dictionary = c["units"][id]
	var before: Array = [u["hurt_by"], u["grudge"]]
	CombatStrikes.land(c, by, id, "", true)
	if not Combat.opponents(c, by, id):
		u["hurt_by"] = before[0]
		u["grudge"] = before[1]


static func load_kinds(d: Dictionary, errors: Array[String]) -> void:
	KINDS = {}
	var src: Dictionary = d.get("blows", {})
	for code: String in src:
		var k: Dictionary = src[code]
		if str(k.get("label", "")) == "" or not SHAPES.has(str(k.get("cells", ""))):
			errors.append("combat.json — blows.%s: label и cells (%s)" % [code, ", ".join(SHAPES)])
			continue
		KINDS[code] = {"label": str(k["label"]), "cells": str(k["cells"])}


## Ошибки в списке ударов бойца.
static func check(list: Variant, who: String, errors: Array[String]) -> void:
	if not list is Array:
		errors.append("%s: blows — список" % who)
		return
	for code: Variant in list:
		if not KINDS.has(str(code)):
			errors.append("%s: нет удара %s (combat.json → blows)" % [who, code])
