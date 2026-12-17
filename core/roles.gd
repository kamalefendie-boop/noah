class_name Roles
extends RefCounted
## Система ролей (зовёт Relations и Faces; World — раз в минуту). Роли, шаг 1 (каркас 14.12, раздел 10; #126). Общий список ролей — data/roles.json (кто командует,
## лечит, кормит, сторожит); сюжет назначает людей (npcs.json → roles). Носитель роли — в мире:
## FacesState.of().role_holders хранит только изменённые (последствие role:роль=кто), остальное — из данных.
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
	var od: Dictionary = data().get("order", {})
	if not od.is_empty():
		if not ids().has(str(od.get("role", ""))):
			errors.append("roles.json: order.role — нет такой роли «%s»" % od.get("role", ""))
		for t: Variant in od.get("flags", {}):
			if not traits.has(str(t)):
				errors.append("roles.json: order.flags — нет такой черты «%s»" % t)


## Носитель роли по данным (начало арки).
static func base_holder(role: String) -> String:
	for who: String in ArcData.npc_codes():
		if ((ArcData.npcs()[who] as Dictionary).get("roles", []) as Array).has(role):
			return who
	return ""


## Носитель роли сейчас; выбыл — "" (роль пуста).
static func holder(role: String) -> String:
	var who: String = str(FacesState.of().role_holders.get(role, base_holder(role)))
	if who == "" or not WorldState.npcs.has(who) or str(WorldState.npcs[who]["out"]) != "":
		return ""
	return who


## «@роль» — её носитель сейчас (или ""); иначе — как есть (код человека).
static func resolve(ref: String) -> String:
	return holder(ref.substr(1)) if ref.begins_with("@") else ref


static func assign(role: String, who: String) -> void:
	FacesState.of().role_holders[role] = who


## Сколько людей на месте (не выбыли) — для опоры арки (alive>=N).
static func alive() -> int:
	var n: int = 0
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) == "":
			n += 1
	return n


# --- Смута и порядок (шаги 2–3) ------------------------------------------------

## Кто записан носителем (данные или последствие role:), даже если выбыл; "" — роль пуста насовсем.
static func assigned(role: String) -> String:
	return str(FacesState.of().role_holders.get(role, base_holder(role)))


static func in_unrest(role: String) -> bool:
	return FacesState.of().unrest.has(role)


## Раз в игровую минуту (World): носитель выбыл — смута; срок вышел — роль берёт кандидат.
static func on_minute(s: int) -> void:
	for role: String in ids():
		if in_unrest(role):
			if s >= int(FacesState.of().unrest[role]):
				_settle(role)
		elif assigned(role) != "" and holder(role) == "":
			FacesState.of().unrest[role] = s + int(data().get("unrest_minutes", 1440)) * Clock.STEPS_PER_MINUTE


## Кандидаты — живые с чертой из candidates (черта «guards:кто» подходит к «guards»); побеждает тот,
## кому остальные живые в сумме доверяют больше; равные — первый по коду.
static func _settle(role: String) -> void:
	FacesState.of().unrest.erase(role)
	var want: Array = ((data()["roles"] as Dictionary)[role] as Dictionary).get("candidates", [])
	var best: String = ""
	var best_score: int = 0
	for who: String in ArcData.npc_codes():
		if str(WorldState.npcs[who]["out"]) != "" or not _fits(who, want):
			continue
		var score: int = 0
		for other: String in ArcData.npc_codes():
			if other != who and str(WorldState.npcs[other]["out"]) == "":
				score += Relations.value(other, who, "trust")
		if best == "" or score > best_score:
			best = who
			best_score = score
	assign(role, best)


static func _fits(who: String, want: Array) -> bool:
	for t: String in Faces.traits_of(who):
		if want.has(t) or want.has(t.get_slice(":", 0)):
			return true
	return false


## Флаги порядка сейчас: черты носителя роли order.role (смута или пусто — флагов нет).
static func order_flags() -> Array[String]:
	var od: Dictionary = data().get("order", {})
	var out: Array[String] = []
	var boss: String = holder(str(od.get("role", "")))
	if boss == "" or in_unrest(str(od.get("role", ""))):
		return out
	var flags: Dictionary = od.get("flags", {})
	for t: String in Faces.traits_of(boss):
		for f: Variant in flags.get(t.get_slice(":", 0), []):
			if not out.has(str(f)):
				out.append(str(f))
	return out

