class_name GossipState
extends StatePart
## Часть мира Сплетен (Gossip; #279). Откатывается вместе с миром.

const KEY: String = "gossip"

## Кто что знает о делах других людей в этой жизни: кто (или noah) -> ["о_ком.поступок"], по порядку.
var knows: Dictionary = {}
## Молва о людях: сколько минут пара «a|b» пробыла вместе, пока одному есть что рассказать.
var talk: Dictionary = {}
## Наговоры Ноя (шаг 2): [собеседник, о ком, поступок, минут рядом (-1 — вскрылся), сдвиг доверия, сдвиг страха].
var lies: Array = []


## Часть Сплетен в мире сейчас.
static func of() -> GossipState:
	return WorldState.part(KEY)


func key() -> String:
	return KEY


func snapshot_into(out: Dictionary) -> void:
	if not knows.is_empty():
		out["gossip_knows"] = knows.duplicate(true)
	if not talk.is_empty():
		out["gossip_talk"] = talk.duplicate()
	if not lies.is_empty():
		out["gossip_lies"] = lies.duplicate(true)


func restore_from(s: Dictionary) -> void:
	knows = {}
	var src: Dictionary = s.get("gossip_knows", {})
	for who: Variant in src:
		var list: Array = []
		for k: Variant in src[who]:
			list.append(str(k))
		knows[str(who)] = list
	talk = int_values(s.get("gossip_talk", {}))
	lies = []
	for l: Variant in s.get("gossip_lies", []):
		var a: Array = l
		lies.append([str(a[0]), str(a[1]), str(a[2]), int(a[3]), int(a[4]), int(a[5])])
