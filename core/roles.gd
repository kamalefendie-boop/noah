class_name Roles
extends RefCounted
## Роли, шаг 1 (каркас 14.12, раздел 10; #126). Общий список ролей — data/roles.json (кто командует,
## лечит, кормит, сторожит); сюжет назначает людей (npcs.json → roles). Носитель роли — в мире:
## WorldState.role_holders хранит только изменённые (последствие role:роль=кто), остальное — из данных.
## Выбыл носитель (умер, ушёл, похищен) — роль пуста. Данные ссылаются на роль: «@роль» вместо кода
## человека (murder.json → report_to, npcs.json → snitch.to), условия role:, alive>=N.


static func data() -> Dictionary:
	return ArcData.roles_data()


static func ids() -> Array[String]:
	var out: Array[String] = []
	for r: Variant in (data().get("roles", {}) as Dictionary):
		out.append(str(r))
	return out


static func load_arc(errors: Array[String]) -> void:
	var traits: Dictionary = ArcData.traits_catalog().get("traits", {})
	for r: String in ids():
		for c: Variant in ((data()["roles"] as Dictionary)[r] as Dictionary).get("candidates", []):
			var base: String = str(c).get_slice(":", 0)
			if not traits.has(base) and base != StateSchema.TEACHES:
				errors.append("roles.json: %s — candidates: нет такой черты «%s»" % [r, c])
	var taken: Dictionary = {}
	for who: String in ArcData.npc_codes():
		for r: Variant in (ArcData.npcs()[who] as Dictionary).get("roles", []):
			if not ids().has(str(r)):
				errors.append("npcs.json: %s, roles — нет такой роли «%s» (data/roles.json)" % [who, r])
			elif taken.has(str(r)):
				errors.append("npcs.json: роль «%s» у двоих — %s и %s" % [r, taken[str(r)], who])
			else:
				taken[str(r)] = who


## Носитель роли по данным (начало арки).
static func base_holder(role: String) -> String:
	for who: String in ArcData.npc_codes():
		if ((ArcData.npcs()[who] as Dictionary).get("roles", []) as Array).has(role):
			return who
	return ""


## Носитель роли сейчас; выбыл — "" (роль пуста).
static func holder(role: String) -> String:
	var who: String = str(WorldState.role_holders.get(role, base_holder(role)))
	if who == "" or not WorldState.npcs.has(who) or str(WorldState.npcs[who]["out"]) != "":
		return ""
	return who


## «@роль» — её носитель сейчас (или ""); иначе — как есть (код человека).
static func resolve(ref: String) -> String:
	return holder(ref.substr(1)) if ref.begins_with("@") else ref


static func assign(role: String, who: String) -> void:
	WorldState.role_holders[role] = who


## Сколько людей на месте (не выбыли) — для опоры арки (alive>=N).
static func alive() -> int:
	var n: int = 0
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) == "":
			n += 1
	return n
