class_name FallenState
extends StatePart
## Часть мира «павшие» (бой): кто пал, где, от чего и какие ножи остались в ранах.
## Откатывается вместе с жизнью. Ножи в ранах не входят в вещи на земле: их забирают из павшего.

const KEY: String = "fallen"

## [{battle, uid, npc, impact, impact_side, kind, ai, armor, x, y, dir, knives: [{part, side}]}]
var bodies: Array[Dictionary] = []


static func of() -> FallenState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not bodies.is_empty():
		out["fallen"] = bodies.duplicate(true)


func restore_from(s: Dictionary) -> void:
	bodies = []
	for body: Dictionary in s.get("fallen", []):
		var record: Dictionary = body.duplicate(true)
		if record.has("impact_side"):
			record["impact_side"] = int(record["impact_side"])
		for k: String in ["x", "y", "dir"]:
			record[k] = int(record[k])
		# Четверть клетки боя 0,5 м (NO-460): JSON отдаёт float, отпечаток мира ждёт целое.
		if record.has("subcell"):
			record["subcell"] = int(record["subcell"])
		for mark: Dictionary in record.get("knives", []):
			mark["side"] = int(mark["side"])
		bodies.append(record)
