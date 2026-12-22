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
		# Место внутри клетки мира и сетка боя (NO-460, #488): JSON отдаёт float, отпечаток мира ждёт целое.
		for k: String in ["subcell", "subdivision"]:
			if record.has(k):
				record[k] = int(record[k])
		for mark: Dictionary in record.get("knives", []):
			mark["side"] = int(mark["side"])
		bodies.append(record)
