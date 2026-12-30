class_name CombatNoah
## Бой: ход Ноя — команды, шаг, взгляд, затаиться, засада.
## Часть автозагрузки Combat (core/combat.gd): состояние боя — в WorldState.combat, общее — в Combat.
## Снаружи зовите через Combat; здесь только статические функции.

## Крадущийся Ной в бою идёт вдвое медленнее, как в лагере: клетка стоит два шага хода
## (3 клетки за ход вместо 6); тишина шагов остаётся (решение автора, аудит 11.12, М5).
const SNEAK_STEP_COST: int = 2

static func command(verb: String, arg: String, s: int) -> void:
	if Combat.is_grab():
		if verb == "cgrab":
			CombatHolds.resolve_grab(arg, s)
		return
	if CombatDodge.is_asking():
		if verb == "cdodge":
			CombatDodge.resolve(arg, s)
		return
	if not Combat.is_noah_turn():
		return
	if Combat.slipped(WorldState.combat,Combat.NOAH) and verb != "cend":
		return
	CombatUndo.before(verb, arg)
	_command_noah(verb, arg, s)
	CombatUndo.after(verb)


static func _command_noah(verb: String, arg: String, s: int) -> void:
	match verb:
		"crecover":
			if arg.is_valid_int():
				Combat.recover_knives(arg.to_int())
		"cpick":
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				_pick_up(Vector2i(p[0].to_int(), p[1].to_int()))
		"cdash":
			CombatForce.dash()
		"crest":
			CombatForce.rest()
		"cmove":
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				_noah_move(Vector2i(p[0].to_int(), p[1].to_int()))
		"cthrow":
			# cthrow:боец,часть,результат[,вещь]; часть — body или precise (точный).
			var p: PackedStringArray = arg.split(",")
			if p.size() >= 1:
				CombatStrikes.noah_throw(p[0], p[1] if p.size() > 1 else "body", p[2] if p.size() > 2 else "auto",
						p[3] if p.size() > 3 else "knife")
		"cstab":
			CombatStrikes.noah_stab(arg)
		"cpush":
			CombatPush.noah_push(arg)
		"cface":
			# Повернуться всем телом в свой ход: через _turn, со всеми ударами вне очереди за спину.
			if Combat.is_noah_turn() and arg.is_valid_int() and Combat.active(WorldState.combat, Combat.NOAH):
				Combat.turn(WorldState.combat, Combat.NOAH, posmod(arg.to_int(), 8))
		"chide":
			_noah_hide()
		"cfree":
			CombatHolds.noah_free()
		"cuse":
			# cuse:предмет,действие — сделать что-то с предметом на поле (objects.json → combat_actions).
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				Combat.noah_use(p[0], p[1])
		"cend":
			_end_noah_turn(s)


## Поворот головы в бою (команда look в свой ход): без траты действия, конус идёт за взглядом,
## но голова не поворачивается дальше HEAD_TURN шагов (по 45°) от тела — назад не посмотреть
## (решено автором 10 декабря 2026). Тело — WorldState.noah_heading (шаг, удар, бросок или cface).
## За поворот головы удара вне очереди нет; в конце хода Ноя взгляд возвращается к телу (ревью
## избыточности B9).
static func look(dir: int) -> void:
	if not Combat.is_noah_turn() or not Combat.active(WorldState.combat, Combat.NOAH):
		return
	CombatUndo.look()  # что видел до поворота — не новое
	WorldState.noah_dir = head_dir(dir)
	CombatUndo.look()


## Повернуться всем телом перед своим делом (удар, бросок, толчок, предмет). false — за поворот его
## ударили: сперва ответ (CombatDodge), а дело — заново, действие не потрачено (#679).
static func face(c: Dictionary, dir: int) -> bool:
	Combat.turn(c, Combat.NOAH, dir)
	return Combat.active(c, Combat.NOAH) and not CombatDodge.is_asking()


## Куда Ной может посмотреть, если хочет туда: ближайшее направление в пределах поворота головы.
static func head_dir(want: int) -> int:
	var body: int = WorldState.noah_heading
	var diff: int = posmod(want - body + 4, 8) - 4
	return posmod(body + clampi(diff, -Combat.HEAD_TURN, Combat.HEAD_TURN), 8)


static func path_for_noah(target: Vector2i) -> Array[Vector2i]:
	return Combat.unit_path(WorldState.combat, Combat.NOAH, target)


## Куда Ной дойдёт в этот ход (U15, только показ): клетка -> длина пути. Пусто — не его ход.
static func noah_reach() -> Dictionary:
	var out: Dictionary = {}
	var r: int = noah_cells_left()
	if not Combat.is_noah_turn() or r <= 0 or not CombatHolds.holder_in(WorldState.combat).is_empty():
		return out
	var me: Vector2i = CombatGrid.noah()
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell == me:
				continue
			var p: Array[Vector2i] = path_for_noah(cell)
			if not p.is_empty() and path_cost(WorldState.combat,p) <= int(WorldState.combat.moves):
				out[cell] = p.size()
	return out


## Сколько клеток Ной ещё пройдёт в этот ход (крадучись — вдвое меньше).
static func noah_cells_left() -> int:
	if WorldState.combat.is_empty():
		return 0
	return int(WorldState.combat["moves"]) / noah_step_cost()


static func noah_step_cost() -> int:
	return SNEAK_STEP_COST if WorldState.sneak else 1


static func path_cost(c: Dictionary, path: Array[Vector2i]) -> int:
	# При беге путь прерывается на первой скользкой опоре.
	# У крадущегося двойная цена уже учтена.
	if path.size() == 1 and not WorldState.sneak:
		return maxi(1,Combat.footing(c,CombatGrid.noah(c),path[0],WorldState.noah_heading,false))
	return path.size()*noah_step_cost()


static func _noah_move(target: Vector2i) -> void:
	var c: Dictionary = WorldState.combat
	if not CombatHolds.holder_in(c).is_empty():
		Trace.write("blocked", ["cmove", "held"])
		return
	var p: Array[Vector2i] = path_for_noah(target)
	var cost: int = noah_step_cost()
	if p.is_empty():
		Trace.write("blocked", ["cmove", "no_path"])
		return
	if path_cost(c,p) > int(c["moves"]):
		Trace.write("blocked", ["cmove", "too_far"])
		return
	CombatUndo.leave()
	var walked: int = 0
	for cell: Vector2i in p:
		var price := Combat.footing(c,CombatGrid.noah(c),cell,WorldState.noah_heading,p.size() > 1 and not WorldState.sneak)
		cost = maxi(price,noah_step_cost())
		if int(c["moves"]) - walked < cost or not Combat.can_step(c, Combat.NOAH, cell):
			break
		# Уходит из-под удара — бьют по возможности; входит в зону — бьёт зона.
		CombatStrikes.provoke(c, Combat.NOAH)
		if not Combat.active(c, Combat.NOAH) or CombatDodge.is_asking():
			break  # ударили вслед: дальше — его ответ, а путь заново
		var before: Vector2i = CombatGrid.noah(c)
		var turns: Dictionary[String, int] = CombatWatch.before_step(c, cell)
		if Grid.in_bush(CombatGrid.world(cell, c)) or Grid.in_bush(CombatGrid.world(before, c)):
			for uid: String in Combat.unit_ids(c):
				if Grid.in_bush(CombatGrid.world(cell, c)) and Combat.active(c, uid) and Combat.opponents(c, uid, Combat.NOAH) \
						and Combat.sees(c, uid, Combat.NOAH) and Combat.see(c, Combat.pos(c, uid), Combat.unit_dir(c, uid), cell):
					c.units[uid].seen[Combat.NOAH] = [cell.x, cell.y]
					c.units[uid].watching_bush = true
				else:
					c.units[uid].erase("watching_bush")
		if Grid.in_bush(CombatGrid.world(cell, c)) and not WorldState.sneak:
			Combat.noise(c, cell, Senses.step_noise(WorldState.gait, CombatGrid.world(cell, c)))
		WorldState.noah_dir = Rules.dir_towards(before, cell)
		WorldState.noah_heading = WorldState.noah_dir
		CombatGrid.move_noah(c, cell)
		CombatWatch.turn(c, turns)
		CombatSmoke.watch(c)
		CombatMemory.observe_bushes(c)
		CombatChase.stepped(c)
		CombatUndo.stepped(before)
		walked += cost
		CombatStrikes.zone_check(c, Combat.NOAH, before)
		if not Combat.active(c, Combat.NOAH):
			break
		if CombatDodge.is_asking():
			# Удар зоны прервал шаг после переноса ноги. При увороте Ной уйдёт с клетки.
			if price < 0 or Combat.embers_at(c, cell) or (price == 1 and Combat.oil_at(c, cell)):
				c.blow["ground_price"] = price
			break
		if not finish_step(c, price):
			break
	c["moves"] = maxi(0, int(c["moves"]) - walked)
	if not Combat.active(c, Combat.NOAH):
		return
	WorldState.hidden = false  # вышел из укрытия — его снова видно
	c["ambush"] = false
	if not WorldState.sneak and not Grid.in_bush(WorldState.noah_cell()):
		Combat.noise(c, CombatGrid.noah(c), Senses.step_noise("walk", WorldState.noah_cell()))
	CombatChase.moved(c)


## Завершить контакт с клеткой один раз, даже если между шагом и ответом бой сохранили.
static func finish_step(c: Dictionary, price: int) -> bool:
	var cell := CombatGrid.noah(c)
	if Combat.embers_at(c, cell):
		CombatStrikes.burn(c, Combat.NOAH)
		if not Combat.active(c, Combat.NOAH):
			return false
	if price < 0:
		Combat.lose_footing(c, Combat.NOAH, WorldState.noah_heading)
		return false
	if price == 1 and Combat.oil_at(c, cell):
		Combat.slip(c, Combat.NOAH)
		return false
	return true


## Затаиться (концепт, «Ход Ноя»): одна кнопка вместо «спрятаться» и «засады». Ной в укрытии;
## враг, вышедший на его линию, получает бросок сам (засада — до начала следующего хода).
static func can_hide() -> bool:
	var c: Dictionary = WorldState.combat
	if Combat.is_noah_turn() and Grid.in_bush(WorldState.noah_cell()):
		for uid: String in Combat.unit_ids(c):
			if c.units[uid].get("watching_bush", false) and Combat.active(c, uid) and Combat.sees(c, uid, Combat.NOAH):
				return false
	return Combat.is_noah_turn() and Combat.action_ready(c) and CombatHolds.holder_in(c).is_empty() and hide_spot(CombatGrid.noah(c))


## Где Ной может затаиться: укрытие, а со «Скрытностью» 3 («Затаиться где угодно») — и тень
## (клетка не на свету).
static func hide_spot(at: Vector2i) -> bool:
	var cell := CombatGrid.world(at)
	return Grid.in_bush(cell) or Perception.zone_flag(cell, "cover") != "" \
			or (Head.skill_rank("stealth") >= 3 and Senses.light_at(cell) < Senses.BRIGHT)


static func _noah_hide() -> void:
	if not can_hide():
		return
	var c: Dictionary = WorldState.combat
	Combat.spend_action(c)
	c["ambush"] = true
	WorldState.hidden = true
	Combat.tell("Ной затаился")


## Засада: враг шагнул на линию Ноя — бросок ножа сам, наверняка; первый бросок выдаёт Ноя
## (с навыком метания из укрытия — нет).
static func ambush_check(c: Dictionary, mover: String) -> void:
	if not bool(c["ambush"]) or not Combat.active(c, Combat.NOAH) or not Combat.active(c, mover) or not CombatStrikes.enemy_of_noah(mover):
		return
	if int(WorldState.items["knives"]) <= 0:
		return
	var me: Vector2i = CombatGrid.noah()
	var at: Vector2i = Combat.pos(c, mover)
	if not Combat.see(c, me, WorldState.noah_dir, at) or not CombatStrikes.can_hit_from(c, me, at) or CombatStrikes.throw_zone(mover) == 0.0:
		return
	c["ambush"] = false
	Combat.tell("Ной бросает из засады: %s" % Combat.unit_name(c, mover))
	CombatStrikes.throw(c, mover, "body", "hit", "knife")


static func _pick_up(cell: Vector2i) -> void:
	if not Combat.can_pick(cell):
		Trace.write("blocked", ["cpick", "cannot"])
		return
	var c: Dictionary = WorldState.combat
	var count: int = Combat.knives_at(cell)
	pick_knife(c, Combat.NOAH, cell)
	Combat.pay_pick(c)
	Combat.tell("Ной забрал нож" if count == 1 else "Ной забрал ножи", Combat.NOAH, "+%d" % count)


## Где встать, чтобы поднять нож с земли: уже рядом — на месте, иначе — на саму его клетку, а занята —
## на ближайшую к ней.
## (-1, -1) — в этот ход не достать. routes — BattleForecast.routes(); только для ввода и показа.
static func pick_stand(cell: Vector2i, routes: Dictionary) -> Vector2i:
	if Combat.can_pick(cell):
		return CombatGrid.noah()
	var best: Vector2i = Vector2i(-1, -1)
	if not Combat.is_noah_turn() or Combat.knives_at(cell) == 0:
		return best
	var spare: int = (int(WorldState.combat["moves"]) - Combat.pick_steps(WorldState.combat)) / noah_step_cost()
	if routes.has(cell) and (routes[cell] as Array).size() <= spare:
		return cell
	for at: Vector2i in routes:
		if (routes[at] as Array).size() <= spare and Rules.dist(at, cell) <= 1 and (best.x < 0 or (routes[at] as Array).size() < (routes[best] as Array).size()):
			best = at
	return best


## Нож на клетке: Ной поднимает за шаги (_pick_up), гоблин-вор утаскивает на бегу.
static func pick_knife(c: Dictionary, who: String, cell: Vector2i) -> void:
	var knives: Array = c["knives"]
	for i: int in range(knives.size() - 1, -1, -1):
		var k: Array = knives[i]
		if int(k[0]) == cell.x and int(k[1]) == cell.y:
			knives.remove_at(i)
			if who == Combat.NOAH:
				WorldState.items["knives"] = int(WorldState.items["knives"]) + 1
			else:
				c["units"][who]["loot"] = int(c["units"][who]["loot"]) + 1
				Combat.tell("%s утащил нож" % c["units"][who]["name"])


# --- стойка в конце хода ------------------------------------------------------------

## Куда Ной повернётся, закончив ход на клетке at лицом по heading (решение автора 26.12.2026, #678): за спиной —
## как можно меньше тех из foes, кто его достанет, а лучше — все спереди. Не станет лучше, за поворот ударят
## или никто не достанет — как стоял: сторону выбрал игрок. Ход и прогноз спрашивают здесь.
static func stance(c: Dictionary, at: Vector2i, heading: int, foes: Array[String]) -> int:
	if CombatHolds.holder_in(c) != "" or bool(c["ambush"]) and at == CombatGrid.noah(c):
		return heading  # держат — не повернуться; в засаде сторону выбрал игрок
	var best: int = heading
	var least: Vector2i = _exposed(c, at, heading, foes)
	for turn: int in [1, -1, 2, -2, 3, -3, 4]:  # из равных — ближе к тому, как стоит
		var dir: int = posmod(heading + turn, 8)
		var n: Vector2i = _exposed(c, at, dir, foes)
		if n < least and Combat.strikers_on_turn(c, Combat.NOAH, at, heading, dir).is_empty():
			least = n
			best = dir
	return best


## Лицом куда Ной встанет, увернувшись на клетку at от удара с клетки from (#679). Бивший своё отбил: важнее next —
## кто ещё ударит до хода Ноя: их — спереди, потом остальных из foes; из равных — ближе к бившему.
## Удара за этот поворот нет. moved — кто к тому времени перейдёт: боец -> клетка (для прогноза).
static func after_dodge(c: Dictionary, at: Vector2i, from: Vector2i, next: Array[String], foes: Array[String], moved: Dictionary = {}) -> int:
	var base: int = Rules.dir_towards(at, from)
	var best: int = base
	var soon: Vector2i = Vector2i.MAX
	var all: Vector2i = Vector2i.MAX
	for turn: int in [0, 1, -1, 2, -2, 3, -3, 4]:
		var dir: int = posmod(base + turn, 8)
		var s: Vector2i = _exposed(c, at, dir, next, moved)
		if s > soon:
			continue
		var a: Vector2i = _exposed(c, at, dir, foes, moved)
		if s < soon or a < all:
			soon = s
			all = a
			best = dir
		if soon == Vector2i.ZERO and all == Vector2i.ZERO:
			break
	return best


## Кто из ids ударит раньше, чем Ной снова будет ходить: остаток очереди до него; он уже ходил — весь остаток
## этого хода и те, кто перед ним в следующем. Потерявший свой удар не в счёт.
static func before_noah(c: Dictionary, ids: Array[String]) -> Array[String]:
	var queue: Array = c["queue"]
	var now: int = int(c["qi"])
	var me: int = queue.find(Combat.NOAH)
	return ids.filter(func(uid: String) -> bool:
		var i: int = queue.find(uid)
		return int(c["units"][uid]["lost"]) == 0 and (i >= now and i < me if now <= me else i >= now or i < me))


## Из тех, кто достанет: (сколько сзади, сколько сбоку). Сбоку — тоже риск: шаг, и он за спиной. Спереди, но не виден
## (угол между клетками) — как сбоку: от замаха, которого не видишь, не уйти.
static func _exposed(c: Dictionary, at: Vector2i, heading: int, foes: Array[String], moved: Dictionary = {}) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	for uid: String in foes:
		if not Combat.reachable_now(c, uid, Combat.NOAH, at):
			continue
		var from: Vector2i = moved.get(uid, Combat.pos(c, uid))
		var side: String = CombatStrikes.side_of(at, heading, from)
		if side == "back":
			out.x += 1
		elif side == "side" or Rules.dist(at, from) > 1 and not CombatGrid.sees(c, at, heading, from):
			out.y += 1
	return out


## Кого Ной заметит, оглянувшись: враги в бою, не спрятанные кустом, дымом, темнотой или стеной.
static func around(c: Dictionary) -> Array[String]:
	var me: Vector2i = CombatGrid.noah(c)
	return Combat.unit_ids(c).filter(func(uid: String) -> bool:
		if not Combat.active(c, uid) or not Combat.opponents(c, uid, Combat.NOAH) or Combat.civilian(c, uid):
			return false
		var at: Vector2i = Combat.pos(c, uid)
		return not Combat.concealed(c, Combat.NOAH, uid, me, at) and Combat.see(c, me, Rules.dir_towards(me, at), at))


# --- есть ли ещё дело --------------------------------------------------------------

## Есть ли на что потратить второе действие прямо сейчас.
static func second_worth(c: Dictionary) -> bool:
	if not Combat.action_ready(c):
		return false
	var things: Array[String] = CombatStrikes.throwables()
	return can_hide() or Combat.field_actions().any(func(f: Dictionary) -> bool: return bool(f["near"])) \
			or Combat.unit_ids(c).any(func(uid: String) -> bool:
				return Combat.active(c, uid) and CombatStrikes.enemy_of_noah(uid) and Combat.noah_sees(uid) \
						and (Combat.can_stab(uid) or CombatPush.can_push(uid) \
						or things.any(func(it: String) -> bool: return Combat.can_throw(uid, it))))


## Достанет ли Ноя кто-то из тех, кого он видит.
static func in_danger(c: Dictionary) -> bool:
	return Combat.unit_ids(c).any(func(uid: String) -> bool:
		return Combat.active(c, uid) and Combat.opponents(c, uid, Combat.NOAH) and not Combat.civilian(c, uid) \
				and Combat.noah_sees(uid) and Combat.reachable_now(c, uid, Combat.NOAH))


static func _end_noah_turn(s: int) -> void:
	var c: Dictionary = WorldState.combat
	WorldState.noah_dir = WorldState.noah_heading  # взгляд возвращается к телу (B9)
	if Combat.check_end(c):
		return
	Combat.turn(c, Combat.NOAH, stance(c, CombatGrid.noah(c), WorldState.noah_heading, around(c)))
	c["phase"] = "others"
	c["qi"] = int(c["qi"]) + 1  # Ной сходил — очередь дальше
	Combat.run_queue(c, s)
