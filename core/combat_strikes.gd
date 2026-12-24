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


## Броня против конкретного удара: щит спереди (armor_front) закрывает только перёд, и только когда
## цель видит бьющего.
static func _armor_vs(c: Dictionary, target: String, attacker: String, from: Vector2i = Vector2i(-99, -99)) -> String:
	if target != Combat.NOAH and bool(c["units"][target]["armor_front"]):
		var k: Dictionary = _blow_kind(c, target, attacker, from)
		if str(k["side"]) != "front" or bool(k["unaware"]):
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


## Удар бьющего (с его клетки или с клетки from) по цели: ждёт ли цель удара и сколько ран.
## Спереди и видит — ждёт, рана одна; спереди и не видит (темнота, дым, затаился) или сбоку — не ждёт,
## рана одна; сзади — не ждёт, две раны; лежащий — не ждёт, две раны. «Сбоку — не закрылся, со спины — насмерть».
static func _blow_kind(c: Dictionary, target: String, attacker: String, from: Vector2i = Vector2i(-99, -99)) -> Dictionary:
	if Combat.down(c, target):
		return {"unaware": true, "n": 2, "side": "down"}
	var at: Vector2i = Combat.pos(c, attacker) if from == Vector2i(-99, -99) else from
	var tc: Vector2i = Combat.pos(c, target)
	var side: String = side_of(tc, Combat.unit_dir(c, target), at)
	match side:
		"back":
			return {"unaware": true, "n": 2, "side": side}
		"side":
			return {"unaware": true, "n": 1, "side": side}
	var sees: bool = Combat.sees(c, target, attacker) if from == Vector2i(-99, -99) else Combat.see(c, tc, Combat.unit_dir(c, target), at)
	# Запыхался — закрыться не успевает: для брони не ждёт удара и спереди (латы держат — правило брони).
	return {"unaware": not sees or CombatFatigue.tier_in(c, target) >= Combat.WINDED, "n": 1, "side": side}


## Ширина зоны мини-игры для броска в бойца: -1 — брони нет, мини-игры нет;
## 0 — по этой броне сейчас не пробить. mode precise — точный бросок: объявляется до броска,
## вся зона сужается (мини-игра есть и по бездоспешному, можно промахнуться совсем).
static func throw_zone(uid: String, mode: String = "body") -> float:
	var zone: float = _zone_base(uid)
	if mode != "precise":
		return maxf(zone, ZONE_FLOOR) if zone > 0.0 else zone  # U16: окно не уже ZONE_FLOOR
	if zone == 0.0:
		return 0.0
	return maxf(0.04, (ZONE_WIDE if zone < 0.0 else zone) * Combat.PRECISE_SHARE)


## Порог «далеко» для броска Ноя: FAR_CELLS плюс клетка (число из данных) за ступень «Метания».
static func far_cells() -> int:
	return FAR_CELLS + roundi(Growth.per_rank("throwing", "far_cells"))


static func _zone_base(uid: String) -> float:
	var u: Dictionary = WorldState.combat["units"][uid]
	# Сбоку и сзади цель удара не ждёт (сторона — по телу цели, решено автором 13 декабря 2026).
	var unaware: bool = not Combat.unit_sees_noah(u) \
			or side_of(Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), CombatGrid.noah()) != "front"
	# Запыхался — лёгкая броня и щит его не спасают, как не ждущего удара; латы держат, как прежде.
	var open: bool = unaware or CombatFatigue.tier_in(WorldState.combat, uid) >= Combat.WINDED
	var armor: String = "none" if bool(u["armor_front"]) and open else str(u["armor"])
	if armor == "none":
		return -1.0
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	var down: bool = int(u["down"]) > 0
	var base: float = 0.0
	if armor == "light":
		base = ZONE_WIDE if (open or in_cover or down) else ZONE_NARROW
	elif armor == "plate":
		if unaware or down or Head.skill_rank("throwing") >= 2:
			base = ZONE_NARROW
	if base <= 0.0:
		return 0.0
	base += ZONE_SKILL_STEP * Head.skill_rank("throwing")
	# Темнота сужает зону: цель в тёмной клетке (свет по клеткам, Senses).
	if Senses.light_at(CombatGrid.world(Vector2i(int(u["x"]), int(u["y"])))) == Senses.DARK:
		base -= ZONE_NIGHT
	if Rules.dist(CombatGrid.noah(), Vector2i(int(u["x"]), int(u["y"]))) > CombatGrid.cells(far_cells()):
		base -= Combat.ZONE_FAR
	# «Холодные руки» (шрам «на грани»): стресс больше не сужает полосу броска.
	if Growth.stage_index() >= 1 and not Growth.has_scar("cold_hands"):
		base -= Combat.ZONE_TREMOR
	return clampf(base, 0.05, 0.9)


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


static func can_throw(uid: String, item: String = "knife") -> bool:
	return can_target_throw(uid, item) and (item != Combat.KNIFE_ITEM or throw_zone(uid) != 0.0)


## У цели в пределах броска броня может не пропускать нож. Интерфейс объяснит это при клике.
static func can_target_throw(uid: String, item: String = "knife") -> bool:
	var c: Dictionary = WorldState.combat
	# «Метание» 3: два ножа за действие — после первого ножа можно метнуть второй.
	var second: bool = item == "knife" and bool(c["second_knife"])
	if not Combat.is_noah_turn() or not enemy_of_noah(uid) or (not Combat.action_ready(c) and not second) \
			or not CombatHolds.holder_in(c).is_empty():
		return false
	if item == "knife":
		if int(WorldState.items["knives"]) <= 0:
			return false
	elif item_effect(item) == "" or not WorldState.has_item(item):
		return false
	if not Combat.sees(c, Combat.NOAH, uid, true):
		return false  # бросок — только в того, кого Ной видит (за спиной, в дыму, затаившийся — нет)
	return can_hit_from(c, CombatGrid.noah(c), Combat.pos(c, uid))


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
	if int(WorldState.items["knives"]) <= 0:
		return false  # удар ножом — только если есть хотя бы один нож
	return Rules.dist(CombatGrid.noah(c), Combat.pos(c, uid)) == 1


## result — ввод игрока из мини-игры (hit / miss; auto — без мини-игры), пишется вместе с командой.
static func noah_throw(uid: String, part: String, result: String, item: String) -> void:
	if not can_throw(uid, item):
		if can_target_throw(uid, item):
			Trace.write("blocked", ["cthrow", "no_zone"])  # нож не возьмёт (U14а): ни полосы, ни траты ножа
		return
	if item != "knife":
		part = "body"
	var c: Dictionary = WorldState.combat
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
	var sure: bool = sure_hit()
	var zone: float = throw_zone(uid, "precise" if part == "precise" else "body")
	var blow: int = int(_blow_kind(c, uid, Combat.NOAH)["n"])  # сбоку — одна рана, в спину — две
	var light: bool = _armor_vs(c, uid, Combat.NOAH) == "light"
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	CombatMemory.note_turn(c)  # Ной нападает — ход не пустой
	Combat.turn(c, Combat.NOAH, Rules.dir_towards(CombatGrid.noah(c), cell))
	if not Combat.active(c, Combat.NOAH):
		return
	# Бросок из укрытия с навыком не выдаёт Ноя.
	var reveal: bool = not (in_cover and Head.skill_rank("throwing") >= 1)
	if reveal:
		WorldState.hidden = false
		(u["seen"] as Dictionary)[Combat.NOAH] = [CombatGrid.noah(c).x, CombatGrid.noah(c).y]
	if item != "knife":
		WorldState.take_item(item)
		_throw_item(c, uid, item)
		return
	WorldState.items["knives"] = int(WorldState.items["knives"]) - 1
	var hit: bool = zone < 0.0 or (zone > 0.0 and (sure or result == "hit" or result == "precise"))
	var blocked_pin: bool = hit and part in ["arm", "leg"] and str(u["armor"]) == "plate"
	hit = hit and not blocked_pin
	Combat.knife_event = {"target": uid, "cell": cell, "part": part, "hit": hit}
	if not CombatGrid.same(c):
		Combat.knife_event["offset"] = CombatGrid.center(cell, c) - CombatGrid.center(CombatGrid.noah(c), c)
	if Combat.showing:
		Combat.knife_event["serial"] = Combat.show_serial
		Combat.show({"k": "knife", "who": Combat.NOAH})
	if not hit:
		(c["knives"] as Array).append([cell.x, cell.y])
		if blocked_pin:
			Combat.tell("Латы: пригвоздить нельзя")
			return
		Combat.tell(("Нож мимо: %s" if part == "precise" else "Нож отскочил: %s") % u["name"], uid, "мимо" if part == "precise" else "отскочил")
		if zone == 0.0:
			CombatFatigue.knock(c, uid)  # броня удержала — удар всё равно пришёлся
		return
	# Нож у раненого, а не среди доступных для подбора. Сторона относительно
	# бойца сохраняется при поворотах, в том числе после загрузки.
	var side: int = posmod(Rules.dir_towards(cell, CombatGrid.noah(c)) - int(u["dir"]), 8)
	if not u.has("embedded_knives"):
		u["embedded_knives"] = []
	var mark: Dictionary = {"part": part, "side": side}
	(u["embedded_knives"] as Array).append(mark)
	Combat.knife_event["mark"] = mark
	if part == "arm" or part == "leg":
		u["lost"] = 1
		Combat.tell("%s пригвождён и теряет действие" % u["name"], uid, "пригвождён")
		return
	# В спину — две раны, сбоку и спереди — одна (решено автором 13 декабря 2026).
	_wound(c, uid, blow, Combat.NOAH if reveal else "", true)
	Combat.knife_event["killed"] = str(u["out"]) == "dead"
	CombatFatigue.knock(c, uid)
	if not reveal and str(u["out"]) == "dead" and str(u["npc"]) != "":
		Growth.on_kill(str(u["npc"]))  # бросок из укрытия: жертва не знает, Ной — знает
	if not reveal and str(u["out"]) == "dead" and _ours_person(u) != "":
		Witnesses.crime(_ours_person(u), CombatGrid.world(cell, c), true, _npc_witnesses(c, uid), false)
	# Точный бросок по лёгкой броне: рана, и цель вдобавок теряет действие.
	if part == "precise" and light and str(u["out"]) == "":
		u["lost"] = 1
		Combat.tell("%s теряет действие" % u["name"])


## Брошенная вещь: камень оглушает, горшок даёт дым 3×3, масло — лужу 3×3 (кто в ней — падает).
static func _throw_item(c: Dictionary, uid: String, item: String) -> void:
	var u: Dictionary = c["units"][uid]
	var at: Vector2i = Combat.pos(c, uid)
	match item_effect(item):
		"stun":
			u["lost"] = maxi(1, int(u["lost"]))
			Combat.tell("%s оглушён камнем и теряет действие" % u["name"], uid, "оглушён")
		"smoke", "oil":
			Combat.area(c, item_effect(item), at, str(u["name"]))


static func noah_stab(uid: String) -> void:
	if not can_stab(uid):
		return
	var c: Dictionary = WorldState.combat
	Combat.spend_action(c)
	CombatLessons.note(c, uid, "stab")  # урок начального боя (#215): только отметка в голове
	Combat.turn(c, Combat.NOAH, Rules.dir_towards(CombatGrid.noah(c), Combat.pos(c, uid)))
	if Combat.active(c, Combat.NOAH) and Combat.active(c, uid):
		_noah_hit(c, uid)


## Удар Ноя ножом вблизи (свой ход или вне очереди). Броня — правило Ноя.
static func _noah_hit(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var n: int = noah_blow(c, uid)
	(u["seen"] as Dictionary)[Combat.NOAH] = [CombatGrid.noah(c).x, CombatGrid.noah(c).y]
	WorldState.hidden = false
	CombatMemory.note_turn(c)  # Ной нападает — ход не пустой
	if n == 0:
		Combat.tell("Нож не берёт: %s" % u["name"], uid, "не берёт")
		u["hurt_by"] = Combat.NOAH
		Rescues.note_acted(str(u["npc"]))
		CombatFatigue.knock(c, uid)
		return
	_wound(c, uid, n, Combat.NOAH)
	CombatFatigue.knock(c, uid)


## Сколько ран нанесёт удар Ноя ножом вблизи по uid прямо сейчас (0 — нож не берёт). Сторона —
## по телу цели: в спину — две раны, сбоку и спереди — одна; сбоку, сзади или не видя Ноя цель
## удара не ждёт. «Нож вблизи»: 1 «добить лежащего» — упавшему ещё одна; 2 «В щель» — тот, кто не
## видит Ноя или держит его (даже свой), считается не ждущим удара: нож проходит любую броню, латы
## тоже; 3 «Наверняка» — сзади по тому, кто не видит, три раны вместо двух (сбоку — по-прежнему одна).
static func noah_blow(c: Dictionary, uid: String, from: Vector2i = Vector2i(-99, -99)) -> int:
	var rank: int = Head.skill_rank("knife_close")
	var here: bool = from == Vector2i(-99, -99)
	var sees: bool = Combat.sees(c, uid, Combat.NOAH) if here \
			else Combat.see(c, Combat.pos(c, uid), Combat.unit_dir(c, uid), from)
	var down: bool = Combat.down(c, uid)
	var kind: Dictionary = _blow_kind(c, uid, Combat.NOAH, from)
	var unaware: bool = bool(kind["unaware"]) or (uid == CombatHolds.holder_in(c) and rank >= 2)
	var armor: String = _armor_vs(c, uid, Combat.NOAH, from)
	var ok: bool = armor == "none" or down or (armor == "light" and unaware) \
			or (armor == "plate" and (not sees or uid == CombatHolds.holder_in(c)) and rank >= 2)
	if not ok:
		return 0
	var n: int = int(kind["n"])
	if down and rank >= 1:
		n += 1
	if str(kind["side"]) == "back" and not sees and rank >= 3:
		n = maxi(n, 3)  # «Наверняка»: сзади по не видящему — три раны вместо двух
	return n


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
		Combat.tell("%s ранит Ноя%s" % [c["units"][by]["name"] if (c["units"] as Dictionary).has(by) else "Кто-то",
				" в спину" if n >= 2 else ""], Combat.NOAH, "в спину" if n >= 2 else "ранен")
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
		DeathMark.mark(Combat.fallback_cause(), DeathMark.NO_CELL, "")


static func _wound_unit(c: Dictionary, target: String, n: int, by: String, noah_hand: bool, intercepted: bool = false) -> void:
	var u: Dictionary = c["units"][target]
	if u["out"] == "dead":
		return
	u["wounds"] = int(u["wounds"]) + n
	if by == Combat.NOAH or noah_hand:
		_mark_avengers(c, target)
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
			Combat.tell("%s убит%s" % [u["name"], " ударом в спину" if n >= 2 else ""], target, "убит")
		CombatHolds.release(c, target)
		if by == Combat.NOAH and _ours_person(u) != "":
			Growth.on_kill(str(u["npc"]))  # безымянный свой — жестокость без обиды
			Witnesses.crime(_ours_person(u), CombatGrid.world(Combat.pos(c, target), c), true, _npc_witnesses(c, target))
		_loud(c, Combat.pos(c, target), Combat.NOAH if noah_hand else by, true)
		Combat.death_noise(c, Combat.pos(c, target))
	else:
		Combat.tell("%s ранен%s" % [u["name"], " в спину" if n >= 2 else ""], target, "в спину" if n >= 2 else "ранен")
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


## Может ли боец ответить вне очереди: в бою, дерётся, не лежит, реакция за ход не потрачена,
## действие не потеряно (камень, пригвоздили, «вздрогнул»). Ной — ещё и не затаившись и с ножом.
static func can_react(c: Dictionary, a: String) -> bool:
	if a == Combat.NOAH:
		return Combat.active(c, Combat.NOAH) and not bool(c["noah_reacted"]) and not WorldState.hidden \
				and not bool(c["startled"]) and int(WorldState.items["knives"]) > 0 \
				and not Combat.down(c, Combat.NOAH) and CombatFatigue.tier_in(c, Combat.NOAH) < Combat.SPENT
	if not Combat.active(c, a) or Combat.civilian(c, a) or Combat.down(c, a) or str(c["units"][a]["carry"]) != "":
		return false  # руки заняты — тащит женщину
	# Выдохся — вне очереди не бьёт (раздел 15, «Усталость»).
	return not bool(c["units"][a]["reacted"]) and int(c["units"][a]["lost"]) <= 0 and CombatFatigue.tier_in(c, a) < Combat.SPENT


static func reach(c: Dictionary, a: String) -> int:
	return 1 if a == Combat.NOAH else maxi(1, int(c["units"][a]["reach"]))


## a держит b под ударом: противники, b в досягаемости a, и a его видит.
static func threatens(c: Dictionary, a: String, b: String, b_cell: Vector2i = Vector2i(-99, -99)) -> bool:
	if a == b or not Combat.opponents(c, a, b):
		return false
	var at: Vector2i = Combat.pos(c, b) if b_cell == Vector2i(-99, -99) else b_cell
	var d: int = Rules.dist(Combat.pos(c, a), at)
	if d < 1 or d > reach(c, a) or (d > 1 and not CombatGrid.clear(c, Combat.pos(c, a), at)):
		return false
	if Combat.bush_conceals(c, a, b, Combat.pos(c, a), at):
		return false
	if b == Combat.NOAH and WorldState.hidden and d > CombatGrid.cells(Senses.hidden_view(), c):
		return false
	return Combat.see(c, Combat.pos(c, a), Combat.unit_dir(c, a), at)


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


static func react(c: Dictionary, a: String, t: String, why: String) -> void:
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
		strike(c, a, t)


## mover уходит из-под удара (шаг с места, где его держат): бьют все, кто держит и не занят.
static func provoke(c: Dictionary, mover: String) -> void:
	for a: String in reactors(c):
		if not Combat.active(c, mover):
			return
		if can_react(c, a) and threatens(c, a, mover) and not busy(c, a, mover):
			react(c, a, mover, "бьёт вне очереди")


## mover вошёл в клетку: кто держит зону и раньше его не доставал, а теперь достаёт и видит, — бьёт.
static func zone_check(c: Dictionary, mover: String, before: Vector2i) -> void:
	for a: String in reactors(c):
		if not Combat.active(c, mover):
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


## Сколько ран нанесёт удар a по t прямо сейчас (для ИИ): броня, видит ли t бьющего, лежит ли.
static func would_wound(c: Dictionary, a: String, t: String, from: Vector2i = Vector2i(-99, -99)) -> int:
	if a == Combat.NOAH and from == Vector2i(-99, -99):
		return noah_blow(c, t)
	var kind: Dictionary = _blow_kind(c, t, a, from)
	var unaware: bool = bool(kind["unaware"])
	var armor: String = _armor_vs(c, t, a, from)
	var down: bool = Combat.down(c, t)
	var heavy: bool = a != Combat.NOAH and str(c["units"][a]["weapon"]) == "heavy"
	var ok: bool = heavy or armor == "none" or (armor == "light" and unaware) or (armor == "plate" and down)
	if not ok:
		return 0
	return int(kind["n"])


# --- ход остальных ----------------------------------------------------------


static func face_and_strike(c: Dictionary, uid: String, target: String) -> void:
	if not Combat.active(c, uid) or not Combat.active(c, target):
		return
	Combat.turn(c, uid, Rules.dir_towards(Combat.pos(c, uid), Combat.pos(c, target)))
	if Combat.active(c, uid) and Combat.in_reach(c, uid, Combat.pos(c, uid), target):
		strike(c, uid, target)


## Перехват до раны: ни яд, ни падение от отменённого удара не применяются.
## Ответ происходит сразу, без отдельного хода и повторного расчёта удара.
static func _intercept(c: Dictionary, attacker: String) -> bool:
	var guard: String = str(c.get("noah_guard", ""))
	if guard == "" or guard == Combat.NOAH or guard == attacker or not Combat.active(c, guard) \
			or Combat.unit_side(c, guard) != Combat.OURS or Combat.down(c, guard):
		return false
	WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX - 1
	Combat.show({"k": "hit", "who": guard, "target": attacker})
	_wound_unit(c, attacker, Combat.wounds_left(c, attacker), guard, false, true)
	return true


## Удар бойца. Броня — одно правило для всех (раздел 15): лёгкое оружие ранит лёгкую броню,
## только если цель не ждёт удара, латника — только лежащего; тяжёлое ранит всех.
## Тот, кто не ждёт удара, получает две раны.
static func strike(c: Dictionary, uid: String, target: String) -> void:
	if Combat.down(c, uid):
		return
	# Щит из мяса: удар по тому, кто держит Ноя, приходится в Ноя — и смерть от него своя («прикрылись мной»).
	var cause: String = ""
	if target != Combat.NOAH and target == CombatHolds.holder_in(c) and Combat.active(c, Combat.NOAH):
		Combat.tell("%s бьёт %s, а попадает в Ноя" % [c["units"][uid]["name"], Combat.unit_name(c, target)], Combat.NOAH, "прикрылись")
		target = Combat.NOAH
		cause = Combat.SHIELD_CAUSE
	if target == Combat.NOAH:
		Combat.hit_noah[uid] = true
		CombatMemory.note_turn(c)
	var ev: Dictionary = {"k": "hit", "who": uid, "target": target}
	Combat.show(ev)  # ev["fx"] ниже — исход удара для эффектов тушью (#179), только показ
	CombatFatigue.work(c, uid)
	# Подпиленное древко ломается на первом ударе (раздел 13): удар впустую, дальше — вблизи и лёгким.
	var att: Dictionary = c["units"][uid]
	if str(att["gear"]) == "breaks_on_first_hit" and not bool(att["broken"]):
		att["broken"] = true
		att["reach"] = 1
		att["weapon"] = "light"
		Combat.tell("%s: оружие ломается. Цель — %s" % [att["name"], Combat.unit_name(c, target)], uid, "сломалось")
		return
	var kind: Dictionary = _blow_kind(c, target, uid)
	var unaware: bool = bool(kind["unaware"])
	var heavy: bool = str(c["units"][uid]["weapon"]) == "heavy"
	c["units"][uid]["hidden"] = false
	if heavy:
		_loud(c, Combat.pos(c, target), uid)
	var armor: String = _armor_vs(c, target, uid)
	var through: bool = heavy or armor == "none" or (armor == "light" and unaware) or (armor == "plate" and Combat.down(c, target))
	ev["fx"] = "blunt" if heavy else ("blood" if through else "armor")
	if not through:
		Combat.tell("%s: броня держит. Бьёт %s" % [Combat.unit_name(c, target), c["units"][uid]["name"]], target, "броня")
		if target != Combat.NOAH:
			c["units"][target]["hurt_by"] = uid
		CombatFatigue.knock(c, target)
		return
	if target == Combat.NOAH and int(kind["n"]) >= Combat.wounds_left(c, Combat.NOAH) and _intercept(c, uid):
		return
	_wound(c, target, int(kind["n"]), uid, false, cause)  # сбоку — одна, в спину — две
	if target != Combat.NOAH and str(c["units"][target]["out"]) == "dead":
		ev["killed"] = true  # лужа крови на месте (эффекты тушью, #179)
	CombatFatigue.knock(c, target)
