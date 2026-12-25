extends RefCounted
## Работа fuzz_loop.gd: прогон A — подряд, A2 — ещё раз, B — с сохранением и загрузкой в CUTS местах.

## Шагов игры на прогон (все жизни вместе) и прогонов на арку.
const STEPS: int = 9000
const SEEDS: int = 8
## Сохранений в прогоне B.
const CUTS: int = 9
## Отпечаток раз в столько шагов и после каждой смерти, срыва и повтора.
const EVERY: int = 40
const SAVE: String = "user://tool_loop_save.json"
const GIFT: String = "user://tool_loop_gift.json"

static var _seen: Dictionary = {}
static var _stats: Dictionary = {}
static var _tag: String = ""
## Нечётные прогоны: бои арки начинаются сами. Это не команда, в запись жизни не попадает, поэтому
## «Повторить путь» проверяют только чётные.
static var _fights: bool = false
## Прогоны через один: в спокойные моменты отмечается пробуждение, как после ночного сна (сам Ной до
## второй ночи случайной игрой не доживает). Мир от этого не меняется — «Повторить путь» работает.
static var _wakes: bool = false


static func run() -> bool:
	_seen.clear()
	_stats.clear()
	var bad: int = 0
	Catches.interactive = true
	Development.auto_depth = ""
	Settings.load_once()  # иначе первое чтение настроек с диска сбросит «Прощающий режим»
	for k: int in SEEDS:
		var sd: int = 5000 + k * 7919
		var prologue: bool = k % 3 == 2 and Prologue.enabled
		_tag = "зерно %d" % sd
		if prologue:
			_count("прогон с пролога")
		_fights = k % 2 == 1
		_wakes = k % 4 >= 2
		var a: Array[String] = _play(sd, prologue, [])
		var a2: Array[String] = _play(sd, prologue, [])
		var cuts: Array[int] = []
		for n: int in CUTS:
			cuts.append((n + 1) * STEPS / (CUTS + 1) + (k * 131 + n * 17) % 97)
		var b: Array[String] = _play(sd, prologue, cuts)
		if a != a2:
			bad += 1
			print("НЕДЕТЕРМИНИЗМ зерно %d: %s" % [sd, _first_diff(a, a2)])
		if a != b:
			bad += 1
			print("СНИМОК ТЕРЯЕТ зерно %d: %s" % [sd, _first_diff(a, b)])
	var keys: Array = _stats.keys()
	keys.sort()
	for key: Variant in keys:
		print("  %s: %d" % [key, _stats[key]])
	print("прогонов %d, расхождений: %d" % [SEEDS, bad])
	return true


static func _count(what: String) -> void:
	_stats[what] = int(_stats.get(what, 0)) + 1


static func _new_game(sd: int, prologue: bool) -> void:
	SaveFile.remove_all(SAVE)
	SaveFile.remove_all(GIFT)
	LoopManager.reset(SAVE)
	Outcomes.reset(GIFT)
	LoopManager.new_game(sd, not prologue)


static func _play(sd: int, prologue: bool, cuts: Array[int]) -> Array[String]:
	_new_game(sd, prologue)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sd
	var fps: Array[String] = ["старт " + _fp()]
	var life: int = Head.total_lives
	var fight: bool = false
	var wakes: int = 0
	for i: int in STEPS:
		if cuts.has(i):
			_reload(sd, i)
		if WorldState.arc_outcome != "":
			_count("конец арки")
			Settings.forgiving = true
			if not LoopManager.forgive():
				fps.append("%d конец %s" % [i, _fp()])
				break
			life = Head.total_lives
			fps.append("%d прощение %s" % [i, _fp()])
		_between_lives(rng, i, fps)
		for cmd: String in _cmds(rng):
			World.submit(cmd)
		if _fights and rng.randf() < 0.004 and WorldState.combat.is_empty() and WorldState.dialogue.is_empty() \
				and not Catches.offer_open() and not Body.asleep():
			_start_fight(rng)
		if _wakes and rng.randf() < 0.002 and WorldState.combat.is_empty() and not Dialogues.is_open() \
				and not Catches.offer_open():
			Body.note_wake()
		World.step()
		if Head.wakes.size() > wakes:
			_count("пробуждение")
			fps.append("%d пробуждение %s %s" % [i, Head.current_point, _fp()])
		wakes = Head.wakes.size()
		if WorldState.combat.is_empty() == fight:
			fight = not fight
			_count("бой начался" if fight else "бой кончился")
			fps.append("%d бой %s" % [i, _fp()])
		if Head.total_lives != life:
			life = Head.total_lives
			_count("смерть")
			if Snapshots.is_wake(Head.current_point):
				_count("возврат в пробуждение")
			fps.append("%d смерть %s" % [i, _fp()])
			_maybe_replay(rng, i, fps)
		elif i % EVERY == 0:
			fps.append("%d %s" % [i, _fp()])
		_check(i)
	return fps


## Выборы между жизнями: карты, глубина срыва, добровольный срыв.
static func _between_lives(rng: RandomNumberGenerator, i: int, fps: Array[String]) -> void:
	for guard: int in 40:
		if not Head.breakdown_choice.is_empty():
			_count("срыв")
			if bool(Head.breakdown_choice["voluntary"]) and rng.randf() < 0.3:
				_count("передумал срываться")
				Development.cancel_breakdown()
				continue
			Development.choose_breakdown("near" if rng.randf() < 0.5 else "far")
			fps.append("%d срыв %s" % [i, _fp()])
		elif not Head.skill_deal.is_empty():
			_count("карты")
			if rng.randf() < 0.2:
				Development.skip_cards()
			elif Development.choose_card(rng.randi_range(0, Head.skill_deal.size() - 1)) == "":
				Development.skip_cards()
		else:
			break
	if rng.randf() < 0.002 and Development.can_break_voluntarily():
		_count("добровольный срыв")
		Development.break_voluntarily()


static func _maybe_replay(rng: RandomNumberGenerator, i: int, fps: Array[String]) -> void:
	if _fights or rng.randf() < 0.4 or not Head.breakdown_choice.is_empty():
		return
	var lives: Array[int] = Replay.lives_here()
	if lives.is_empty() or not Replay.can_start():
		return
	if not Replay.start(lives[0], false, Replay.Target.LAST):
		return
	for n: int in 60000:
		if not Replay.active:
			break
		Replay.skip_step()
	if Snapshots.is_wake(Head.current_point):
		_count("повтор от пробуждения")
	_count("повтор: " + (Replay.stopped_reason if not Replay.active else "не кончился"))
	fps.append("%d повтор %s %s" % [i, Replay.stopped_reason, _fp()])


## Бой арки там, где сейчас Ной: он переносится к месту боя.
static func _start_fight(rng: RandomNumberGenerator) -> void:
	var ids: Array = _sorted(Combat.combats)
	var id: String = str(ids[rng.randi_range(0, ids.size() - 1)])
	var units: Array = (Combat.combats[id] as Dictionary).get("units", [])
	if units.is_empty():
		return
	var cell: Array = (units[0] as Dictionary)["cell"]
	var near: Vector2i = Vector2i(int(cell[0]), int(cell[1])) + Vector2i(rng.randi_range(-6, 6), rng.randi_range(-6, 6))
	if not Grid.is_walkable(near) or Occupancy.holder(near, Occupancy.NOAH) != "":
		return
	WorldState.path = []
	WorldState.noah_x = near.x
	WorldState.noah_y = near.y
	WorldState.items["knives"] = 3
	Combat.start(id)


## Сохранить, поиграть в чужую игру, загрузить.
static func _reload(sd: int, i: int) -> void:
	_count("сохранений")
	var before: Dictionary = LoopManager.save_data()
	var text: String = JSON.stringify(before)
	var queue: Array[String] = World.queue.duplicate()
	_new_game(sd + 777, false)
	var other: RandomNumberGenerator = RandomNumberGenerator.new()
	other.seed = i
	for n: int in 60:
		for cmd: String in _cmds(other):
			World.submit(cmd)
		World.step()
	Combat.start(str(_sorted(Combat.combats)[0]))
	World.step()
	if not LoopManager.load_save_data(JSON.parse_string(text) as Dictionary):
		_bad("load", "сохранение не загрузилось, шаг %d" % i)
		return
	World.queue = queue
	var out: Array[String] = []
	_diff(before, LoopManager.save_data(), "", out)
	for line: String in out:
		_bad("s" + line.get_slice(":", 0), "сохранение меняет %s" % line)


static func _sorted(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort()
	return keys


static func _cmds(rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	if not WorldState.combat.is_empty() and Combat.waits_for_noah():
		out.append(_combat_cmd(rng))
		return out
	if Dialogues.is_open():
		var says: Array[Dictionary] = Dialogues.options()
		if not says.is_empty():
			out.append("say:" + str(says[rng.randi_range(0, says.size() - 1)]["id"]))
		return out
	if Catches.offer_open():
		var bribes: Array[Dictionary] = Catches.options()
		if not bribes.is_empty():
			out.append("bribe:" + str(bribes[rng.randi_range(0, bribes.size() - 1)]["id"]))
		return out
	var r: float = rng.randf()
	if r < 0.0008:
		var causes: Array = _sorted(ArcData.death_causes())
		causes.erase(Head.BREAKDOWN)
		out.append("debug_die:" + str(causes[rng.randi_range(0, causes.size() - 1)]))
	elif r < 0.04:
		var c: Vector2i = WorldState.noah_cell() + Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12))
		if Grid.is_walkable(c):
			out.append("move:%d,%d%s" % [c.x, c.y, ",run" if rng.randf() < 0.3 else ""])
	elif r < 0.045:
		out.append("sneak:" + ("on" if rng.randf() < 0.5 else "off"))
	elif r < 0.07:
		var av: Array[Dictionary] = Actions.available_all()
		if not av.is_empty():
			var id: String = str(av[rng.randi_range(0, av.size() - 1)]["id"])
			if id == Actions.CACHE_BUTTON:  # эта кнопка только открывает список вещей тайника
				var things: Array[Dictionary] = Actions.cache_choices()
				id = "" if things.is_empty() else str(things[rng.randi_range(0, things.size() - 1)]["id"])
			if id != "":
				out.append("action:" + id)
	elif r < 0.075:
		out.append("look:%d" % rng.randi_range(0, 7))
	elif r < 0.08:
		var talks: Array[Dictionary] = Dialogues.available()
		if not talks.is_empty():
			out.append(str(talks[rng.randi_range(0, talks.size() - 1)]["id"]))
	elif r < 0.081:
		out.append("wait")
	return out


static func _combat_cmd(rng: RandomNumberGenerator) -> String:
	var c: Dictionary = WorldState.combat
	if Combat.is_grab():
		return "cgrab:" + ["free", "hold"][rng.randi_range(0, 1)]
	if CombatDodge.is_asking():
		var to: Array[Vector2i] = CombatDodge.cells(c, CombatDodge.striker())
		var pick: int = rng.randi_range(0, to.size())
		return "cdodge:no" if pick == to.size() else "cdodge:%d,%d" % [to[pick].x, to[pick].y]
	var foes: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid):
			foes.append(uid)
	var r: float = rng.randf()
	if r < 0.35:
		var cells: Array = CombatNoah.noah_reach().keys()
		cells.sort()
		if not cells.is_empty():
			var to: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
			return "cmove:%d,%d" % [to.x, to.y]
	elif r < 0.5 and not foes.is_empty():
		return "cstab:" + foes[rng.randi_range(0, foes.size() - 1)]
	elif r < 0.65 and not foes.is_empty():
		return "cthrow:%s,%s,%s" % [foes[rng.randi_range(0, foes.size() - 1)],
				["body", "arm", "leg", "precise"][rng.randi_range(0, 3)], ["hit", "miss", "auto"][rng.randi_range(0, 2)]]
	elif r < 0.7:
		return "look:%d" % rng.randi_range(0, 7)
	return "cend"


static func _bad(key: String, text: String) -> void:
	if not _seen.has(key):
		_seen[key] = true
		print("ИНВАРИАНТ %s, %s" % [_tag, text])


static func _check(i: int) -> void:
	if not Grid.is_walkable(WorldState.noah_cell()):
		_bad("noah", "Ной на непроходимой клетке, шаг %d" % i)
	if DeathMark.pending():
		_bad("mark", "отметка смерти осталась после шага, шаг %d" % i)
	if Head.current_point != "" and Snapshots.point_step(Head.current_point) < 0:
		_bad("point", "нет снимка точки %s, шаг %d" % [Head.current_point, i])
	if Head.current_point != "" and Snapshots.point_step(Head.current_point) > WorldState.step:
		_bad("ahead", "точка возврата позже мира: %s, мир %d" % [Head.current_point, WorldState.step])
	var last: int = -1
	for w: Dictionary in Head.wakes:
		if int(w["step"]) <= last or int(w["step"]) > WorldState.step:
			_bad("wakes", "пробуждения не по порядку или из будущего, шаг %d" % i)
		last = int(w["step"])
	if not WorldState.combat.is_empty():
		return
	var taken: Dictionary = {WorldState.noah_cell(): "Ной"}
	for code: String in ArcData.npc_codes():
		if str(WorldState.npcs[code]["out"]) != "":
			continue
		var cell: Vector2i = WorldState.person_cell(code)
		if not Grid.is_walkable(cell):
			_bad("npc" + code, "%s на непроходимой клетке, шаг %d" % [code, i])
		if taken.has(cell):
			_bad("two", "двое на клетке %s: %s и %s, шаг %d" % [cell, taken[cell], code, i])
		taken[cell] = code


static func _fp() -> String:
	var head: String = JSON.stringify(Head.to_dict(), "", true).sha256_text()
	return "%d %s/%s" % [WorldState.step, WorldState.fingerprint().substr(0, 10), head.substr(0, 10)]


static func _first_diff(a: Array[String], b: Array[String]) -> String:
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return "после «%s»: «%s» и «%s»" % [a[maxi(0, i - 1)], a[i], b[i]]
	return "длина %d и %d" % [a.size(), b.size()]


static func _diff(a: Variant, b: Variant, path: String, out: Array[String]) -> void:
	if typeof(a) != typeof(b):
		out.append("%s: тип %s, стал %s" % [path, type_string(typeof(a)), type_string(typeof(b))])
	elif a is Dictionary:
		var keys: Array = (a as Dictionary).keys()
		for k: Variant in b as Dictionary:
			if not keys.has(k):
				keys.append(k)
		for k: Variant in keys:
			if not (a as Dictionary).has(k):
				out.append("%s.%s: появилось" % [path, k])
			elif not (b as Dictionary).has(k):
				out.append("%s.%s: пропало" % [path, k])
			else:
				_diff(a[k], b[k], "%s.%s" % [path, k], out)
	elif a is Array:
		if (a as Array).size() != (b as Array).size():
			out.append("%s: длина %d, стала %d" % [path, (a as Array).size(), (b as Array).size()])
			return
		for i: int in (a as Array).size():
			_diff(a[i], b[i], path + "[]", out)
	elif a != b:
		out.append("%s: было %s, стало %s" % [path, str(a).left(50), str(b).left(50)])
