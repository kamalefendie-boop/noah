class_name StatePart
extends RefCounted
## Часть мира одной системы (реестр систем, шаг 2; #233). Нижний слой: только поля и их снимок.
## Откатывается вместе с миром: WorldState держит части (StateParts) и обходит их в snapshot/restore.
## Ключи снимка — на верхнем уровне, как у полей WorldState: снимки, отпечатки и сохранения не меняются.
## Пустое поле в снимок не пишется — так снимки старых арок остаются прежними.


## Имя части в WorldState.parts.
func key() -> String:
	return ""


## Записать свои поля в снимок мира.
func snapshot_into(_out: Dictionary) -> void:
	pass


## Взять свои поля из снимка (после JSON: числа — float, ключи — строки); нет поля — пусто.
func restore_from(_s: Dictionary) -> void:
	pass


## {ключ: целое} после JSON.
static func int_values(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for k: Variant in v:
			out[str(k)] = int((v as Dictionary)[k])
	return out


## {ключ: строка} после JSON.
static func str_values(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for k: Variant in v:
			out[str(k)] = str((v as Dictionary)[k])
	return out
