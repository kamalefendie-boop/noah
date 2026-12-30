class_name CombatStrikes
## Бой: удары, броня, броски, раны, удары вне очереди и зоны удара.
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

static var THROW_RANGE: int  # data/combat.json (аудит В5)

## Ширина зоны мини-игры (доля полосы): широкая, узкая; поправки.
static var ZONE_WIDE: float  # data/combat.json (аудит В5)

static var ZONE_NARROW: float  # data/combat.json (аудит В5)
## Нижний предел окна обычного броска, если пробить вообще можно (ревью UX, U16).
static var ZONE_FLOOR: float  # data/combat.json (аудит В5)

static var ZONE_SKILL_STEP: float  # data/combat.json (аудит В5)

static var ZONE_NIGHT: float  # data/combat.json (аудит В5)

## Дальше скольких клеток бросок считается «далёким» (штраф ZONE_FAR); «Метание» сдвигает порог
## на skills.json → throwing.numbers.far_cells за ступень (far_cells()).
static var FAR_CELLS: int  # data/combat.json (аудит В5)

static func armor_of(c: Dictionary, id: String) -> String:
	return "none" if id == Combat.NOAH else str(c["units"][id]["armor"])


## Броня против конкретного удара: щит спереди (armor_front) закрывает только перёд, и только пока боец не открыт.
static func _armor_vs(c: Dictionary, target: String, attacker: String, from: Vector2i = CombatOpen.NONE) -> String:
	if target != Combat.NOAH and bool(c["units"][target]["armor_front"]):
		var at: Vector2i = Combat.pos(c, attacker) if from == CombatOpen.NONE else from
		if side_of(Combat.pos(c, target), CombatOpen.facing(c, target, attacker, at), at) != "front" or CombatOpen.why(c, target, attacker, at) != "":
			return "none"
	return armor_of(c, target)


## Громкое рядом с Ноем (удар тяжёлым, чья-то смерть): «Пуганый» вздрагивает.
static func _loud(c: Dictionary, cell: Vector2i, by: String, death: bool = false) -> void:
	# «Пуганый» вздрагивает один раз за бой — от первого громкого (решено автором 13 декабря 2026).
	if not bool(c["noah"]) or by == Combat.NOAH or bool(c["startled"]) or bool(c["jumped"]) or not Combat.active(c, Combat.NOAH):
		return
	# «Онемевший» (шрам «кошмаров»): смерть и кровь рядом больше не пугают — только шум.
	if death and Growth.has_scar("numb"):
		return
	if Growth.has_scar("jumpy") and Rules.dist(cell, CombatGrid.noah(c)) <= CombatGrid.cells(Perception.JUMPY_NEAR, c):
		c["startled"] = true
		c["jumped"] = true
		Combat.tell("Ной вздрагивает", Combat.NOAH, "вздрогнул")


## С какой стороны удар по телу цели (решено автором 13 декабря 2026): по восьми направлениям от
## тела цели (у Ноя — noah_heading) к бьющему; удар издали — по направлению от цели к бьющему.
## Спереди — три клетки перед лицом, сбоку — две (слева и справа), сзади — три.
static func side_of(target_cell: Vector2i, target_dir: int, from: Vector2i) -> String:
	var rel: int = posmod(Rules.dir_towards(target_cell, from) - target_dir, 8)
	if rel <= 1 or rel == 7:
		return "front"
	if rel == 2 or rel == 6:
		return "side"
	return "back"


## Ран от броска ножа по таблице (combat.json → wounds.throw); 0 — нож не возьмёт. from — откуда бросит,
## если не с места. «Метание» 2, «В щель доспеха»: броня держит на ступень хуже. Готового бросок не
## добивает: последнюю рану он наносит только открытому — издалека Ной мешает, убивает вблизи.
static func throw_wounds(c: Dictionary, uid: String, from: Vector2i = CombatOpen.NONE) -> int:
	var armor: String = _armor_vs(c, uid, Combat.NOAH, from)
	if Head.skill_rank("throwing") >= 2:
		armor = CombatOpen.ARMORS[maxi(CombatOpen.ARMORS.find(armor) - 1, 0)]
	var open: bool = CombatOpen.why(c, uid, Combat.NOAH, from) != ""
	var n: int = CombatOpen.wounds("throw", armor, open)
	return 0 if not open and n >= Combat.wounds_left(c, uid) else n


## Обычный бросок сбивает удар любому, кого не убил, даже если ранить нельзя: готов с последней раной, латы
## (решение автора 27.12.2026, #706). Второй нож тому, кто и так не ударит, ничего не добавит.
static func throw_stops(c: Dictionary, uid: String) -> bool:
	return int(c["units"][uid]["lost"]) <= 0 and not Combat.civilian(c, uid)


## Ширина полосы броска: -1 — полосы нет, итог по таблице; 0 — бросать незачем. Полоса — только в точном
## броске (mode precise): он готового врага не ранит, а открывает.
static func throw_zone(uid: String, mode: String = "body") -> float:
	var c: Dictionary = WorldState.combat
	if mode != "precise":
		return -1.0 if throw_wounds(c, uid) > 0 or throw_stops(c, uid) else 0.0
	return 0.0 if CombatOpen.why(c, uid, Combat.NOAH) != "" else _precise_zone(uid)


## Порог «далеко» для броска Ноя: FAR_CELLS плюс клетка (число из данных) за ступень «Метания».
static func far_cells() -> int:
	return FAR_CELLS + roundi(Growth.per_rank("throwing", "far_cells"))


static func _precise_zone(uid: String) -> float:
	var u: Dictionary = WorldState.combat["units"][uid]
	var base: float = ZONE_WIDE if _armor_vs(WorldState.combat, uid, Combat.NOAH) == "none" else ZONE_NARROW
	base += ZONE_SKILL_STEP * Head.skill_rank("throwing")
	# Темнота сужает зону: цель в тёмной клетке (свет по клеткам, Senses).
	if Senses.light_at(CombatGrid.world(Vector2i(int(u["x"]), int(u["y"])))) == Senses.DARK:
		base -= ZONE_NIGHT
	if Rules.dist(CombatGrid.noah(), Vector2i(int(u["x"]), int(u["y"]))) > CombatGrid.cells(far_cells()):
		base -= Combat.ZONE_FAR
	# «Холодные руки» (шрам «на грани»): стресс больше не сужает полосу броска.
	if Growth.stage_index() >= 1 and not Growth.has_scar("cold_hands"):
		base -= Combat.ZONE_TREMOR
	return clampf(base, ZONE_FLOOR, 0.9)


## Первый бросок из укрытия попадает наверняка (концепт, «Скрытность в бою»): мини-игры нет.
static func sure_hit() -> bool:
	return WorldState.hidden


## Ной бьёт только чужих: удар по своим — отдельная история (раздел 9).
static func enemy_of_noah(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return (c["units"] as Dictionary).has(uid) and str(c["units"][uid]["side"]) != Combat.OURS and str(c["units"][uid]["out"]) == ""


## Что Ной может бросить сейчас: нож и вещи с боевым эффектом (items.json → combat), по порядку.
static func throwables() -> Array[String]:
	var out: Array[String] = []
	if int(WorldState.items["knives"]) > 0:
		out.append("knife")
	var have: Array = [WorldState.items["hands"]] + (WorldState.items["pockets"] as Array)
	for it: Variant in have:
		var id: String = str(it)
		if id != "" and item_effect(id) != "" and not out.has(id):
			out.append(id)
	return out


static func item_effect(id: String) -> String:
	return str((ArcData.items().get(id, {}) as Dictionary).get("combat", ""))


static func can_hit_from(c: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	return Rules.dist(from, to) <= CombatGrid.cells(THROW_RANGE, c) and CombatGrid.clear(c, from, to) and not Combat.smoke_between(c, from, to)


static func can_throw(uid: String, item: String = "knife", mode: String = "body") -> bool:
	return can_target_throw(uid, item) and (item != Combat.KNIFE_ITEM or throw_zone(uid, mode) != 0.0)


## У цели в пределах броска броня может не пропускать нож. Интерфейс объяснит это при клике.
static func can_target_throw(uid: String, item: String = "knife") -> bool:
	var c: Dictionary = WorldState.combat
	# «Метание» 3: два ножа за действие — после первого ножа можно метнуть второй.
	var second: bool = item == "knife" and bool(c["second_knife"])
	if not Combat.is_noah_turn() or not enemy_of_noah(uid) or (not Combat.action_ready(c) and not second) \
			or not CombatHolds.holder_in(c).is_empty():
		return false
	if item == "knife":
		if int(WorldState.items["knives"]) <= 0 or not second and not may_strike(c, uid):
			return false
	elif item_effect(item) == "" or not WorldState.has_item(item):
		return false
	if not Combat.sees(c, Combat.NOAH, uid, true):
		return false  # бросок — только в того, кого Ной видит (за спиной, в дыму, затаившийся — нет)
	return can_hit_from(c, CombatGrid.noah(c), Combat.pos(c, uid))


## Вторым действием Ной бьёт только открытого: два удара по готовому за ход — уже боец, а он не боец.
static func may_strike(c: Dictionary, uid: String, from: Vector2i = CombatOpen.NONE) -> bool:
	return not bool(c["acted"]) or CombatOpen.why(c, uid, Combat.NOAH, from) != ""


## Удар рядом. Схваченный Ной бьёт только держащего (даже своего) — со ступенью «Нож вблизи» 2.
static func can_stab(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not Combat.action_ready(c):
		return false
	var holder: String = CombatHolds.holder_in(c)
	if holder != "":
		# Схваченный бьёт только держащего — и своего тоже: на глазах отряда это
		# убийство или нападение в лагере (Witnesses.crime).
		if uid != holder or Head.skill_rank("knife_close") < 2:
			return false
	elif not enemy_of_noah(uid):
		return false
	if not may_strike(c, uid):
		return false
	if int(WorldState.items["knives"]) <= 0:
		return false  # удар ножом — только если есть хотя бы один нож
	return Rules.dist(CombatGrid.noah(c), Combat.pos(c, uid)) == 1


## result — ввод игрока из мини-игры (hit / miss; auto — без мини-игры), пишется вместе с командой.
static func noah_throw(uid: String, part: String, result: String, item: String) -> void:
	if item != "knife" or part != "precise":
		part = "body"
	if not can_throw(uid, item, part):
		if can_target_throw(uid, item):
			Trace.write("blocked", ["cthrow", "no_zone"])  # нож не возьмёт (U14а): ни полосы, ни траты ножа
		return
	var c: Dictionary = WorldState.combat
	if not CombatNoah.face(c, Rules.dir_towards(CombatGrid.noah(c), Combat.pos(c, uid))):
		return
	CombatLessons.note(c, uid, "throw")  # урок начального боя (#215): только отметка в голове
	if bool(c["acted"]) and bool(c["second_knife"]):
		c["second_knife"] = false  # второй нож того же действия
	else:
		Combat.spend_action(c)
		c["second_knife"] = item == "knife" and Head.skill_rank("throwing") >= 3
	throw(c, uid, part, result, item)


## Бросок Ноя (свой ход или засада).
static func throw(c: Dictionary, uid: String, part: String, result: String, item: String) -> void:
	var u: Dictionary = c["units"][uid]
	var cell: Vector2i = Combat.pos(c, uid)
	var precise: bool = part == "precise"
	var blow: int = 0 if precise else throw_wounds(c, uid)
	var hit: bool = sure_hit() or result in ["hit", "precise"] if precise else blow > 0
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	CombatMemory.note_turn(c)  # Ной нападает — ход не пустой
	Combat.turn(c, Combat.NOAH, Rules.dir_towards(CombatGrid.noah(c), cell))
	if not Combat.active(c, Combat.NOAH):
		return
	# Бросок из укрытия с навыком не выдаёт Ноя; камень — никогда: слышен стук, а не кто бросил.
	var reveal: bool = not (in_cover and Head.skill_rank("throwing") >= 1) and item_effect(item) != "stun"
	if reveal:
		WorldState.hidden = false
		(u["seen"] as Dictionary)[Combat.NOAH] = [CombatGrid.noah(c).x, CombatGrid.noah(c).y]
	if item != "knife":
		WorldState.take_item(item)
		_throw_item(c, uid, item)
		return
	WorldState.items["knives"] = int(WorldState.items["knives"]) - 1
	if reveal:
		CombatSmoke.reveal(c)
	Combat.knife_event = {"target": uid, "cell": cell, "part": part, "hit": hit}
	if not CombatGrid.same(c):
		Combat.knife_event["offset"] = CombatGrid.center(cell, c) - CombatGrid.center(CombatGrid.noah(c), c)
	if Combat.showing:
		Combat.knife_event["serial"] = Combat.show_serial
		Combat.show({"k": "knife", "who": Combat.NOAH})
	if blow == 0:  # не ранил — лежит у его ног
		(c["knives"] as Array).append([cell.x, cell.y])
		if precise and hit:
			CombatOpen.expose(c, uid, "aimed")
			Combat.tell("%s сбит броском и открыт" % u["name"], uid, "открыт")
		elif not precise:
			u["lost"] = maxi(1, int(u["lost"]))
			Combat.tell("Нож сбил удар: %s" % u["name"], uid, "не ударит")
		else:
			Combat.tell("Нож мимо: %s" % u["name"], uid, "мимо")
		return
	# Нож у раненого, а не среди доступных для подбора. Сторона относительно
	# бойца сохраняется при поворотах, в том числе после загрузки.
	var side: int = posmod(Rules.dir_towards(cell, CombatGrid.noah(c)) - int(u["dir"]), 8)
	if not u.has("embedded_knives"):
		u["embedded_knives"] = []
	var mark: Dictionary = {"part": part, "side": side}
	(u["embedded_knives"] as Array).append(mark)
	Combat.knife_event["mark"] = mark
	_wound(c, uid, blow, Combat.NOAH if reveal else "", true)
	Combat.knife_event["killed"] = str(u["out"]) == "dead"
	CombatFatigue.knock(c, uid)
	if str(u["out"]) == "":
		u["lost"] = 1  # рана от броска: до конца своего хода не бьёт


## Брошенная вещь: камень стучит за спиной у цели, и она оборачивается; горшок даёт дым 3×3, масло —
## лужу 3×3: кто в ней — падает, а рядом с огнём она вспыхивает.
static func _throw_item(c: Dictionary, uid: String, item: String) -> void:
	var u: Dictionary = c["units"][uid]
	var at: Vector2i = Combat.pos(c, uid)
	match item_effect(item):
		"stun":
			Combat.tell("%s оборачивается на стук" % u["name"], uid, "обернулся")
			Combat.face_to(c, uid, Rules.dir_towards(CombatGrid.noah(c), at))
		"smoke", "oil":
			Combat.area(c, item_effect(item), at, str(u["name"]))


static func noah_stab(uid: String) -> void:
	if not can_stab(uid):
		return
	var c: Dictionary = WorldState.combat
	if not CombatNoah.face(c, Rules.dir_towards(CombatGrid.noah(c), Combat.pos(c, uid))):
		return
	Combat.spend_action(c)
	CombatLessons.note(c, uid, "stab")  # урок начального боя (#215): только отметка в голове
	if Combat.active(c, uid):
		_noah_hit(c, uid)


## Удар Ноя ножом вблизи (свой ход или вне очереди). Броня — правило Ноя.
static func _noah_hit(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var n: int = noah_blow(c, uid)
	(u["seen"] as Dictionary)[Combat.NOAH] = [CombatGrid.noah(c).x, CombatGrid.noah(c).y]
	WorldState.hidden = false
	CombatSmoke.reveal(c)
	CombatMemory.note_turn(c)  # Ной нападает — ход не пустой
	if n == 0:
		Combat.tell("Нож не берёт: %s" % u["name"], uid, "не берёт")
		u["hurt_by"] = Combat.NOAH
		Rescues.note_acted(str(u["npc"]))
		CombatFatigue.knock(c, uid)
		return
	_wound(c, uid, n, Combat.NOAH)
	CombatFatigue.knock(c, uid)


## Сколько ран нанесёт удар Ноя ножом вблизи по uid прямо сейчас или с клетки from (0 — нож не берёт).
## «Нож вблизи»: 1 «добить лежащего» — упавшему ещё одна; 2 «В щель» — тот, кто держит Ноя, открыт, а
## того, кто держит или не видит, не спасают и латы; 3 «Наверняка» — со спины по не видящему три.
static func noah_blow(c: Dictionary, uid: String, from: Vector2i = CombatOpen.NONE) -> int:
	var rank: int = Head.skill_rank("knife_close")
	var why: String = CombatOpen.why(c, uid, Combat.NOAH, from)
	var holds: bool = uid == CombatHolds.holder_in(c)
	if why == "" and holds and rank >= 2:
		why = "holds"
	var armor: String = _armor_vs(c, uid, Combat.NOAH, from)
	if rank >= 2 and why in ["back", "unseen", "holds"]:
		armor = "none"
	var n: int = CombatOpen.wounds("light", armor, why != "")
	if why == "down" and rank >= 1:
		n += 1
	return maxi(n, 3) if why == "back" and rank >= 3 else n


## Люди лагеря в этом бою, которые сейчас видят Ноя (свидетели убийства в лагере, раздел 9):
## коды из npcs.json, а безымянные свои — одной отметкой Witnesses.SQUAD.
static func _npc_witnesses(c: Dictionary, target: String) -> Array:
	var out: Array = []
	for id: String in Combat.unit_ids(c):
		var u: Dictionary = c["units"][id]
		if id == target or not Combat.active(c, id) or not Combat.sees(c, id, Combat.NOAH):
			continue
		if str(u["npc"]) != "":
			out.append(str(u["npc"]))
		elif str(u["kind"]) == "human" and str(u["side"]) == Combat.OURS and not out.has(Witnesses.SQUAD):
			out.append(Witnesses.SQUAD)
	return out


## Человек лагеря (код из npcs.json или безымянный свой) — для убийства в лагере; «~имя» у безымянных.
static func _ours_person(u: Dictionary) -> String:
	if str(u["npc"]) != "":
		return str(u["npc"])
	if str(u["kind"]) == "human" and str(u["side"]) == Combat.OURS:
		return "~" + str(u["name"])
	return ""


## Рана бойцу или Ною. by — кто ранил (пусто — не знает кто); noah_hand — ранил Ной, даже если жертва
## этого не знает (бросок из укрытия): свой удар «Пуганого» не пугает. cause — причина смерти Ноя
## вместо причины бьющего (щит из мяса: удар по держащему пришёлся в Ноя).
static func _wound(c: Dictionary, target: String, n: int, by: String, noah_hand: bool = false, cause_override: String = "") -> void:
	if target == Combat.NOAH:
		WorldState.noah_wounds += n * Combat.WOUND_HALVES
		var cause: String = str(c["units"][by]["cause"]) if (c["units"] as Dictionary).has(by) else Combat.fallback_cause()
		if cause_override != "":
			cause = cause_override
		# Отравленная рана сама не проходит: не вылечат за N часов — смерть от яда.
		var killer: String = Combat.executor(by)
		if (c["units"] as Dictionary).has(by) and int(c["units"][by]["poison_hours"]) > 0:
			# «Травы и раны» 3: срок дольше. Отравил тот, кто ранил (#116).
			WorldState.poison(Growth.poison_hours(int(c["units"][by]["poison_hours"])), "poison", killer)
		Combat.tell("%s %sранит Ноя" % [c["units"][by]["name"] if (c["units"] as Dictionary).has(by) else "Кто-то",
				"тяжело " if n >= 2 else ""], Combat.NOAH, "ранен")
		if WorldState.noah_wounds >= Combat.NOAH_WOUNDS_MAX and bool(c["noah"]):
			# Откуда пришёл удар — только для показа смерти (падение назад или вперёд).
			var from: Vector2i = CombatGrid.world(Combat.pos(c, by), c) if (c["units"] as Dictionary).has(by) else DeathMark.NO_CELL
			# Строка-цепочка (#121): убийца до Ноя уже убил других в этом бою — «рубил всех на пути».
			if (c["units"] as Dictionary).has(by) and int((c["units"][by] as Dictionary).get("killed", 0)) > 0:
				DeathChain.note("rampage", killer)
			DeathMark.mark(cause if cause != "" else Combat.fallback_cause(), from, killer)
		return
	_wound_unit(c, target, n, by, noah_hand)


## Угли под ногами (#609): одна рана, броня не спасает. Рассыпал их Ной.
static func burn(c: Dictionary, target: String) -> void:
	if target != Combat.NOAH:
		_wound_unit(c, target, 1, "", true)
		return
	WorldState.noah_wounds += Combat.WOUND_HALVES
	Combat.tell("Ной обжёгся об угли", Combat.NOAH, "ранен")
	if WorldState.noah_wounds >= Combat.NOAH_WOUNDS_MAX and bool(c["noah"]):
		DeathMark.mark(Combat.BURN_CAUSE, DeathMark.NO_CELL, "")


static func _wound_unit(c: Dictionary, target: String, n: int, by: String, noah_hand: bool, intercepted: bool = false) -> void:
	var u: Dictionary = c["units"][target]
	if u["out"] == "dead":
		return
	u["wounds"] = int(u["wounds"]) + n
	u["worked"] = true  # раны утомляют, как и удары (#707)
	if by == Combat.NOAH or noah_hand:
		_mark_avengers(c, target)
		if Combat.unit_side(c, target) != Combat.OURS:
			c["noah_earned"] = true  # очко за бой целиком, даже если потом сбежит (#694)
		Rescues.note_acted(str(u["npc"]))  # журнал Отклика (#141)
	if by != "":
		u["hurt_by"] = by
		u["grudge"] = by
		var bp: Vector2i = Combat.pos(c, by)
		(u["seen"] as Dictionary)[by] = [bp.x, bp.y]
	if int(u["wounds"]) >= int(u["wounds_max"]):
		u["out"] = "dead"
		if is_same(c, WorldState.combat) or is_same(c, WorldState.quiet_combat):
			# Павший записывается и в затихшем бою: его ножи остаются в нём, а не падают на землю.
			# Последний удар нужен и после извлечения ножей, когда нападавшего уже нет.
			var source: Dictionary = c["units"].get(by, {})
			# При неизвестном источнике оставляем стандартный сектор падения.
			var angle: int = 0
			if noah_hand or by == Combat.NOAH or not source.is_empty():
				var origin: Vector2i = CombatGrid.noah(c) if noah_hand else Combat.pos(c, by)
				angle = posmod(Rules.dir_towards(Combat.pos(c, target), origin) - int(u["dir"]), 8)
			var impact: String = "arrow" if source.get("ai") == "ranged" else str(source.get("weapon", "knife"))
			var ground := CombatGrid.world(Combat.pos(c, target), c)
			FallenState.of().bodies.append({"battle": c["id"], "uid": target, "npc": u["npc"],
					"impact": impact, "impact_side": angle,
					"kind": u["kind"], "ai": u["ai"], "armor": u["armor"],
					"x": ground.x, "y": ground.y, "dir": u["dir"], "knives": u.get("embedded_knives", [])})
			if not CombatGrid.same(c):
				var record: Dictionary = FallenState.of().bodies.back()
				record["subcell"] = CombatGrid.subcell(Combat.pos(c, target), c)
				record["subdivision"] = CombatGrid.kind(c)
			u.erase("embedded_knives")
		if (c["units"] as Dictionary).has(by):
			var bu: Dictionary = c["units"][by]
			bu["killed"] = int(bu.get("killed", 0)) + 1  # сколько убил в этом бою (строка-цепочка, #121)
		if intercepted:
			Combat.tell("%s прикрывает Ноя. %s убит" % [Combat.unit_name(c, by), u["name"]], by, "прикрыл")
		else:
			Combat.tell("%s убит" % u["name"], target, "убит")
		CombatHolds.release(c, target)
		# Нож, бросок из укрытия или огонь (#679): жертва может и не знать, кто её убил, — Ной знает.
		if (by == Combat.NOAH or noah_hand) and _ours_person(u) != "":
			Growth.on_kill(str(u["npc"]))  # безымянный свой — жестокость без обиды
			Witnesses.crime(_ours_person(u), CombatGrid.world(Combat.pos(c, target), c), true, _npc_witnesses(c, target))
		_loud(c, Combat.pos(c, target), Combat.NOAH if noah_hand else by, true)
		Combat.death_noise(c, Combat.pos(c, target))
	else:
		Combat.tell("%s %sранен" % [u["name"], "тяжело " if n >= 2 else ""], target, "ранен")
		# Ной ранил человека лагеря (например, того, кто прикрылся им): тот знает, кто бил.
		if by == Combat.NOAH and _ours_person(u) != "":
			Witnesses.crime(_ours_person(u), CombatGrid.world(Combat.pos(c, target), c), false, _npc_witnesses(c, target))
	if bool(c["until_wound"]):
		c["ended"] = true
	Combat.sync(c, target)


## «Кто режет наших — того бьют первым» (решено автором 13 декабря 2026): кто видит Ноя в миг,
## когда тот ранит или убивает бойца его стороны, до конца боя ставит Ноя первой целью.
static func _mark_avengers(c: Dictionary, victim: String) -> void:
	var side: String = Combat.unit_side(c, victim)
	if side == Combat.OURS:
		return
	var saw: PackedStringArray = []
	for w: String in Combat.unit_ids(c):
		if w == victim or not Combat.active(c, w) or Combat.unit_side(c, w) != side or Combat.civilian(c, w):
			continue
		if Combat.sees(c, w, Combat.NOAH) and not (c["avengers"] as Array).has(w):
			(c["avengers"] as Array).append(w)
			saw.append(str(c["units"][w]["name"]))
	if saw.size() == 1:
		Combat.tell("%s видел, как Ной режет своих" % saw[0])
	elif not saw.is_empty():
		Combat.tell("Враги видели, как Ной режет своих: %d" % saw.size())


# --- вне очереди: атака по возможности и зона удара ----------------------


## Может ли боец ответить вне очереди: в бою, дерётся, не открыт (лежит, сбит, выдохся), реакция за ход не потрачена,
## действие не потеряно (ранен броском, «вздрогнул»). Ной — ещё и не затаившись и с ножом. Стрелок вне очереди не
## бьёт: из лука вплотную не ударить (#679).
static func can_react(c: Dictionary, a: String) -> bool:
	if a == Combat.NOAH:
		return Combat.active(c, Combat.NOAH) and not bool(c["noah_reacted"]) and not WorldState.hidden \
				and not bool(c["startled"]) and int(WorldState.items["knives"]) > 0 \
				and CombatOpen.state(c, Combat.NOAH) == ""
	if not Combat.active(c, a) or Combat.civilian(c, a) or CombatOpen.state(c, a) != "" or str(c["units"][a]["carry"]) != "" \
			or str(c["units"][a]["ai"]) == "ranged":
		return false  # руки заняты — тащит женщину
	return not bool(c["units"][a]["reacted"]) and int(c["units"][a]["lost"]) <= 0


static func reach(c: Dictionary, a: String) -> int:
	return 1 if a == Combat.NOAH else maxi(1, int(c["units"][a]["reach"]))


## Ближе этого боец не бьёт: копью (keep_distance) вплотную не размахнуться.
static func nearest_reach(c: Dictionary, a: String) -> int:
	return 1 if a == Combat.NOAH or str(c["units"][a]["style"]) != "keep_distance" else mini(2, reach(c, a))


## a держит b под ударом: противники, b в досягаемости a, и a его видит. dir — куда a смотрит (-1 — как сейчас).
static func threatens(c: Dictionary, a: String, b: String, b_cell: Vector2i = Vector2i(-99, -99), dir: int = -1) -> bool:
	if a == b or not Combat.opponents(c, a, b):
		return false
	var at: Vector2i = Combat.pos(c, b) if b_cell == Vector2i(-99, -99) else b_cell
	var d: int = Rules.dist(Combat.pos(c, a), at)
	if d < nearest_reach(c, a) or d > reach(c, a) or (d > 1 and not CombatGrid.clear(c, Combat.pos(c, a), at)):
		return false
	if Combat.bush_conceals(c, a, b, Combat.pos(c, a), at) \
			or b == Combat.NOAH and at == CombatGrid.noah(c) and CombatSmoke.lost(c, a, at):
		return false
	if b == Combat.NOAH and WorldState.hidden and d > CombatGrid.cells(Senses.hidden_view(), c):
		return false
	return Combat.see(c, Combat.pos(c, a), Combat.unit_dir(c, a) if dir < 0 else dir, at)


## a занят: кроме b у него в досягаемости есть ещё противник, который дерётся.
static func busy(c: Dictionary, a: String, b: String) -> bool:
	for o: String in Combat.all(c):
		if o == a or o == b or not Combat.opponents(c, a, o) or Combat.civilian(c, o):
			continue
		if Rules.dist(Combat.pos(c, a), Combat.pos(c, o)) <= reach(c, a):
			return true
	return false


## Зона удара: копьё (досягаемость 2+) или тяжёлое оружие, если боец не пьян.
static func _has_zone(c: Dictionary, a: String) -> bool:
	if a == Combat.NOAH:
		return false
	var u: Dictionary = c["units"][a]
	if str(u["weapon"]) != "heavy" and int(u["reach"]) < 2:
		return false
	if CombatFatigue.tier_in(c, a) >= Combat.SPENT:
		return false  # выдохся — зону не держит
	var code: String = str(u["npc"])
	if code != "" and WorldState.npcs.has(code) and int((WorldState.npcs[code]["states"] as Dictionary).get("drunk", 0)) > 0:
		return false
	return true


## Кто может ответить вне очереди, в постоянном порядке: бойцы по коду, потом Ной.
static func reactors(c: Dictionary) -> Array[String]:
	var out: Array[String] = Combat.unit_ids(c)
	out.append(Combat.NOAH)
	return out


## in_back — удар в открытую спину, от него не увернуться. Удар вслед и за поворот — parting: ушёл — не открыл (#676).
static func react(c: Dictionary, a: String, t: String, why: String, in_back: bool = false) -> void:
	if a == Combat.NOAH:
		c["noah_reacted"] = true
	else:
		c["units"][a]["reacted"] = true
		# «Увидел — знаю»: Ной видел реакцию этого вида оружия — дальше видит, какие клетки держат.
		if CombatMemory.records(c) and Combat.active(c, Combat.NOAH) and Combat.sees(c, Combat.NOAH, a, true):
			var kind: String = CombatMemory.weapon_kind(c, a)
			Head.reactions_seen[kind] = int(Head.reactions_seen.get(kind, 0)) + 1
			Head.dirty = true
			CombatMemory.remember(c, a, Combat.REACT_KEY)  # реакция этого бойца — в его память (новое — один раз)
	Combat.tell("%s %s: %s" % [Combat.unit_name(c, a), why, Combat.unit_name(c, t)])
	if a == Combat.NOAH:
		_noah_hit(c, t)
	else:
		strike(c, a, t, in_back)


## mover уходит из-под удара (шаг с места, где его держат): бьют все, кто держит и не занят.
static func provoke(c: Dictionary, mover: String) -> void:
	for a: String in reactors(c):
		if not Combat.active(c, mover) or CombatDodge.is_asking():
			return
		if can_react(c, a) and threatens(c, a, mover) and not busy(c, a, mover):
			react(c, a, mover, "бьёт вне очереди")
			CombatDodge.part(c)


## mover вошёл в клетку: кто держит зону и раньше его не доставал, а теперь достаёт и видит, — бьёт.
static func zone_check(c: Dictionary, mover: String, before: Vector2i) -> void:
	for a: String in reactors(c):
		if not Combat.active(c, mover) or CombatDodge.is_asking():
			return
		if not _has_zone(c, a) or not can_react(c, a) or not threatens(c, a, mover):
			continue
		if Rules.dist(Combat.pos(c, a), before) <= reach(c, a):
			continue
		react(c, a, mover, "встречает ударом зоны")


## Сколько ран ждёт бойца, если он уйдёт с клетки from (для ИИ: стоит ли подставляться).
static func leave_cost(c: Dictionary, uid: String, from: Vector2i) -> int:
	var cost: int = 0
	for a: String in reactors(c):
		if a == uid or not can_react(c, a) or not Combat.opponents(c, a, uid):
			continue
		var d: int = Rules.dist(Combat.pos(c, a), from)
		if d < 1 or d > reach(c, a) or not Combat.see(c, Combat.pos(c, a), Combat.unit_dir(c, a), from):
			continue
		if busy(c, a, uid):
			continue
		cost += would_wound(c, a, uid)
	return cost


## Сколько ран зона противника нанесёт бойцу, вставшему в cell (для ИИ).
static func zone_cost(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i) -> int:
	var cost: int = 0
	for a: String in reactors(c):
		if a == uid or not _has_zone(c, a) or not can_react(c, a) or not Combat.opponents(c, a, uid):
			continue
		var r: int = reach(c, a)
		if Rules.dist(Combat.pos(c, a), cell) > r or Rules.dist(Combat.pos(c, a), from) <= r:
			continue
		if Combat.see(c, Combat.pos(c, a), Combat.unit_dir(c, a), cell):
			cost += would_wound(c, a, uid)
	return cost


## Сколько ран нанесёт удар a по t прямо сейчас или с клетки from.
static func would_wound(c: Dictionary, a: String, t: String, from: Vector2i = CombatOpen.NONE) -> int:
	if a == Combat.NOAH:
		return noah_blow(c, t, from)
	return CombatOpen.wounds(str(c["units"][a]["weapon"]), _armor_vs(c, t, a, from), CombatOpen.why(c, t, a, from) != "") * _might(c, a)


## Очень сильный наносит вдвое больше ран (damage в данных: Сивый; решение автора 30.12.2026, #732). В драке
## до первой раны не калечит: бьёт, как все.
static func _might(c: Dictionary, a: String) -> int:
	return 1 if bool(c["until_wound"]) else int((c["units"][a] as Dictionary).get("damage", 1))


static func check_damage(d: Dictionary, who: String, errors: Array[String]) -> void:
	var v: Variant = d.get("damage", 1)
	if not (v is int or v is float) or int(v) != v or int(v) < 1 or int(v) > 3:
		errors.append("%s — damage: во сколько раз больше ран, целое от 1 до 3" % who)


# --- ход остальных ----------------------------------------------------------


static func face_and_strike(c: Dictionary, uid: String, target: String) -> void:
	if not Combat.active(c, uid) or not Combat.active(c, target):
		return
	Combat.turn(c, uid, Rules.dir_towards(Combat.pos(c, uid), Combat.pos(c, target)))
	if int(c["units"][uid]["lost"]) <= 0 and Combat.active(c, uid) and Combat.in_reach(c, uid, Combat.pos(c, uid), target):
		strike(c, uid, target)


## Прикроет ли кто Ноя от смертельного удара этого врага.
static func guarded(c: Dictionary, attacker: String) -> bool:
	var guard: String = str(c.get("noah_guard", ""))
	return guard != "" and guard != Combat.NOAH and guard != attacker and Combat.active(c, guard) \
			and Combat.unit_side(c, guard) == Combat.OURS and not Combat.down(c, guard)


## Перехват до раны: ни яд, ни падение от отменённого удара не применяются.
## Ответ происходит сразу, без отдельного хода и повторного расчёта удара.
static func _intercept(c: Dictionary, attacker: String) -> bool:
	if not guarded(c, attacker):
		return false
	var guard: String = str(c["noah_guard"])
	CombatLessons.note_spared(c)
	WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX - 1
	Combat.show({"k": "hit", "who": guard, "target": attacker})
	_wound_unit(c, attacker, Combat.wounds_left(c, attacker), guard, false, true)
	return true


## В кого попадёт стрела из from по цели, если та будет на клетке to: первый стоящий на пути, свой или чужой
## (решение автора 27.12.2026, #707). Через лежачего летит. Пусто — путь чист.
static func in_the_way(c: Dictionary, uid: String, target: String, from: Vector2i, to: Vector2i) -> String:
	var line: Array[Vector2i] = CombatGrid.between(c, from, to)
	if line.is_empty():
		return ""
	var at: Dictionary = {}
	for id: String in Combat.all(c):
		if id != uid and id != target and Combat.active(c, id) and not Combat.down(c, id):
			at[Combat.pos(c, id)] = id
	for cell: Vector2i in line:
		if at.has(cell):
			return at[cell]
	return ""


static func shoots(c: Dictionary, uid: String) -> bool:
	return str(c["units"][uid]["ai"]) == "ranged"


static func _first_hit(c: Dictionary, uid: String, target: String) -> String:
	if not shoots(c, uid):
		return target
	var first: String = in_the_way(c, uid, target, Combat.pos(c, uid), Combat.pos(c, target))
	if first == "":
		return target
	Combat.tell("Стрела на пути к цели попадает: %s" % Combat.unit_name(c, first))
	return first


## Удар бойца. По Ною, который видит удар и может уйти, — сперва вопрос (CombatDodge): удар встаёт до ответа.
## Заденет Ноя краем замаха по соседу — тоже (#679), но только в свой ход: чужой ход на вопросе не встаёт.
static func strike(c: Dictionary, uid: String, target: String, in_back: bool = false) -> void:
	if Combat.down(c, uid):
		return
	(c["units"][uid] as Dictionary).erase("away")
	target = _first_hit(c, uid, target)
	# Щит из мяса: удар по тому, кто держит Ноя, приходится в Ноя — и смерть от него своя («прикрылись мной»).
	var cause: String = ""
	if target != Combat.NOAH and target == CombatHolds.holder_in(c) and Combat.active(c, Combat.NOAH):
		Combat.tell("%s бьёт %s, а попадает в Ноя" % [c["units"][uid]["name"], Combat.unit_name(c, target)], Combat.NOAH, "прикрылись")
		target = Combat.NOAH
		cause = Combat.SHIELD_CAUSE
	if target == Combat.NOAH:
		Combat.hit_noah[uid] = true
		CombatMemory.note_turn(c)
		if cause == "" and not in_back and not _breaks_now(c, uid) and CombatDodge.asks(c, uid):
			CombatDodge.ask(c, uid)
			return
	elif Combat.actor == uid and not _breaks_now(c, uid) and CombatBlows.grazes_noah(c, uid, target) and CombatDodge.asks(c, uid, target):
		CombatDodge.ask(c, uid, target)
		return
	if target != Combat.NOAH and not Combat.opponents(c, uid, target):
		CombatBlows.graze(c, uid, target, false)  # стрела — в своего: за это не мстят
		return
	land(c, uid, target, cause)
	CombatBlows.sweep(c, uid, target)


static func _breaks_now(c: Dictionary, uid: String) -> bool:
	return str(c["units"][uid]["gear"]) == "breaks_on_first_hit" and not bool(c["units"][uid]["broken"])


## Удар приходит. Раны — по одной таблице для всех (CombatOpen): оружие, броня, готов или открыт.
## sweep — это продолжение того же замаха, а не новый удар: на экране второй раз не бьёт.
## Почему этот удар смертелен — звеном в строку причины (DeathChain, #646): только показ.
## short — сил не хватило увернуться.
static func _note_death(c: Dictionary, uid: String, short: bool) -> void:
	match CombatOpen.why(c, Combat.NOAH, uid):
		"":
			if short:
				DeathChain.note("tired", Combat.NOAH)
		"spent":
			DeathChain.note("spent", Combat.NOAH)
			DeathChain.note("exposed", Combat.NOAH)
		"back":
			DeathChain.note("back", Combat.NOAH)
		"down":
			DeathChain.note("down", Combat.NOAH)
		"held":
			DeathChain.note("held", Combat.NOAH)
		_:
			DeathChain.note("exposed", Combat.NOAH)


static func land(c: Dictionary, uid: String, target: String, cause: String = "", sweep: bool = false) -> void:
	# Цена уворота — до того, как удар запомнится.
	var short: bool = target == Combat.NOAH and str(c["units"][uid]["ai"]) != "ranged" and Combat.noah_sees(uid) \
			and CombatForce.left(c) < CombatDodge.cost(c, uid)
	if target == Combat.NOAH or Combat.active(c, Combat.NOAH) and Combat.noah_sees(uid):
		CombatDodge.learn(c, uid)
	var ev: Dictionary = {"k": "hit", "who": uid, "target": target}
	if sweep:
		ev["at_hit"] = true  # вместе с предыдущим ударом, а не после него
	Combat.show(ev)  # ev["fx"] ниже — исход удара для эффектов тушью (#179), только показ
	CombatFatigue.work(c, uid)
	# Подпиленное древко ломается на первом ударе (раздел 13): удар впустую, дальше — вблизи и лёгким.
	var att: Dictionary = c["units"][uid]
	if _breaks_now(c, uid):
		att["broken"] = true
		att["reach"] = 1
		att["weapon"] = "light"
		Combat.tell("%s: оружие ломается. Цель — %s" % [att["name"], Combat.unit_name(c, target)], uid, "сломалось")
		return
	var n: int = would_wound(c, uid, target)
	var heavy: bool = str(c["units"][uid]["weapon"]) == "heavy" and str(c["units"][uid]["ai"]) != "ranged"  # болт не гремит
	c["units"][uid]["hidden"] = false
	if heavy:
		_loud(c, Combat.pos(c, target), uid)
	ev["fx"] = "blunt" if heavy else ("blood" if n > 0 else "armor")
	if n == 0:
		Combat.tell("%s: броня держит. Бьёт %s" % [Combat.unit_name(c, target), c["units"][uid]["name"]], target, "броня")
		if target != Combat.NOAH:
			c["units"][target]["hurt_by"] = uid
		CombatFatigue.knock(c, target)
		return
	if target == Combat.NOAH and n >= Combat.wounds_left(c, Combat.NOAH) and _intercept(c, uid):
		return
	if target == Combat.NOAH:
		CombatDodge.learn(c, uid, true)
	if target == Combat.NOAH and n >= Combat.wounds_left(c, Combat.NOAH):
		_note_death(c, uid, short)
	_wound(c, target, n, uid, false, cause)
	if target != Combat.NOAH and str(c["units"][target]["out"]) == "dead":
		ev["killed"] = true  # лужа крови на месте (эффекты тушью, #179)
	CombatFatigue.knock(c, target)
