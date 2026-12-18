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


## Слова языка условий Ролей (реестр систем, шаг 3; #235): разбор по данным и исполнение — здесь.
## role:роль, role:роль==кто / !=кто и unrest:роль|any, order:флаг (условия); role:роль=кто (последствие).
static func register_words() -> void:
	Rules.register_check_word("role", _compile_role_check, _check_role)
	Rules.register_effect_word("role", _compile_role_assign, _do_role)
	Rules.register_check_word("unrest", _compile_unrest, _check_unrest)
	Rules.register_check_word("order", _compile_order, _check_order)


static func _compile_role_check(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var rc: Dictionary = Rules.split_compare(arg)
	var rid: String = str(rc.get("lhs", arg)) if not rc.is_empty() else arg
	if not (ArcData.roles_data().get("roles", {}) as Dictionary).has(rid):
		errors.append("%s — нет такой роли «%s» (data/roles.json)" % [at, rid])
		return {}
	if rc.is_empty():
		return {"k": "role", "role": rid, "op": "!=", "value": ""}
	if not ["==", "!="].has(str(rc["op"])) or (str(rc["rhs"]) != "" and not Rules.known(str(rc["rhs"]), "persons", at, "человека", errors)):
		errors.append("%s — нужно «role:роль», «role:роль==кто» или «role:роль!=кто»" % at)
		return {}
	return {"k": "role", "role": rid, "op": rc["op"], "value": str(rc["rhs"])}


## role:роль=кто — назначить носителя; role:роль= — освободить.
static func _compile_role_assign(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var eq: int = arg.find("=")
	var rid2: String = arg.substr(0, eq) if eq > 0 else ""
	var who2: String = arg.substr(eq + 1) if eq > 0 else ""
	if eq <= 0 or not (ArcData.roles_data().get("roles", {}) as Dictionary).has(rid2) \
			or (who2 != "" and not Rules.known(who2, "persons", at, "человека", errors)):
		errors.append("%s — нужно «role:роль=кто» или «role:роль=» (роль из data/roles.json)" % at)
		return {}
	return {"k": "role", "role": rid2, "who": who2}


## unrest:роль — по роли идёт смута; unrest:any — по какой-нибудь.
static func _compile_unrest(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if arg != "any" and not (ArcData.roles_data().get("roles", {}) as Dictionary).has(arg):
		errors.append("%s — нет такой роли «%s» (data/roles.json)" % [at, arg])
		return {}
	return {"k": "unrest", "role": arg}


## order:флаг — порядок в лагере от черт главного (roles.json → order.flags).
static func _compile_order(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var known_flags: Array = []
	var od_flags: Dictionary = (ArcData.roles_data().get("order", {}) as Dictionary).get("flags", {})
	for t: Variant in od_flags:
		known_flags.append_array(od_flags[t] as Array)
	if not known_flags.has(arg):
		errors.append("%s — нет такого флага порядка «%s» (roles.json → order.flags)" % [at, arg])
		return {}
	return {"k": "order", "flag": arg}


static func _check_role(c: Dictionary) -> bool:
	var h: String = holder(str(c["role"]))
	return h == str(c["value"]) if str(c["op"]) == "==" else h != str(c["value"])


static func _do_role(e: Dictionary) -> void:
	assign(str(e["role"]), str(e["who"]))


static func _check_unrest(c: Dictionary) -> bool:
	return not FacesState.of().unrest.is_empty() if str(c["role"]) == "any" else in_unrest(str(c["role"]))


static func _check_order(c: Dictionary) -> bool:
	return order_flags().has(str(c["flag"]))


static func load_arc(errors: Array[String]) -> void:
	_base = {}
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
		var all_flags: Array = []
		for t: Variant in od.get("flags", {}):
			all_flags.append_array(od["flags"][t] as Array)
		var ladder: Variant = od.get("ladder", {})
		if not ladder is Dictionary:
			errors.append("roles.json: order.ladder — нужен словарь «флаг: сдвиг ступени»")
		else:
			for f: Variant in ladder:
				var v: Variant = (ladder as Dictionary)[f]
				if not all_flags.has(str(f)):
					errors.append("roles.json: order.ladder — нет такого флага порядка «%s»" % f)
				elif not (v is int or v is float) or int(v) != v or int(v) == 0:
					errors.append("roles.json: order.ladder.%s — нужно целое, не ноль" % f)


## Носитель роли по данным (начало арки).
static func base_holder(role: String) -> String:
	if not _base.has(role):
		_base[role] = ""
		for who: String in ArcData.npc_codes():
			if ((ArcData.npcs()[who] as Dictionary).get("roles", []) as Array).has(role):
				_base[role] = who
				break
	return str(_base[role])


## Носители ролей из данных — на арку (base_holder зовут каждый шаг; #255).
static var _base: Dictionary = {}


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


## Сдвиг ступени лесенки наказаний от порядка (#280, решение автора 17.12, 2А): сумма order.ladder по
## флагам порядка сейчас. Плюс — наказывают строже (с первой поимки ступень выше), минус — мягче.
static func ladder_shift() -> int:
	var ladder: Dictionary = (data().get("order", {}) as Dictionary).get("ladder", {})
	var out: int = 0
	for f: String in order_flags():
		out += int(ladder.get(f, 0))
	return out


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

