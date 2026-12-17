extends Node
## Один шаг мира — единственная точка входа логики.
## step(): применить команды этого шага, продвинуть Ноя, вызвать модули по фиксированному
## списку, в конце шага — откат, если стоит отметка смерти.
## Сигнал ticked — только для интерфейса, логика на него не подписывается.

signal ticked
## В данных нашлась ошибка уже в игре (runtime_data_error) — только для интерфейса.
signal data_errors_changed

## Автосохранение раз в 5 игровых минут.
const AUTOSAVE_EVERY_STEPS: int = 40

## Команды, пришедшие между шагами. Применяются в начале следующего шага.
var queue: Array[String] = []
## Ошибки в данных арки, найденные при загрузке. Пусто — данные в порядке.
var data_errors: Array[String] = []
## Старые привязки к сюжету в данных арки игры (сторож каркаса, Guard; #139): у заглушек — ошибки
## загрузки, у арки игры — список для перевода на каркас (#129).
var legacy: Array[String] = []
## Шаги без показа (только интерфейс, не мир): «Подождать» — камп прогоняет мир, сколько успеет за
## кадр, без ticked и без сохранения на каждом шаге; сохранение — когда ожидание кончилось.
var skipping: bool = false


## Сейчас шаги не показываются: «Подождать» или перемотка повтора к бою.
## Ход времени по кадрам (перенесён из Clock: часы — нижний слой и мир не зовут).
## Слова языка условий, которые выполняют системы, — при создании (раньше данных и инструментов без
## графики; раздел 3 «Слои», шаг 3).
func _init() -> void:
	RuleWords.register()


func _process(delta: float) -> void:
	if not Clock.running or Clock.stopped():
		return
	Clock.fraction += delta * Clock.STEPS_PER_SECOND * float(Clock.speed)
	var n: int = floori(Clock.fraction)
	if n <= 0:
		return
	Clock.fraction -= float(n)
	if n > Clock.MAX_STEPS_PER_FRAME:
		n = Clock.MAX_STEPS_PER_FRAME
		Clock.fraction = 0.0
	advance(n)


## Сделать до n шагов мира. После смерти в этом кадре шагов больше нет.
## Возвращает число сделанных шагов.
func advance(n: int) -> int:
	var done: int = 0
	var life_before: int = Head.life
	while done < n and WorldState.arc_outcome == "":
		step()
		done += 1
		if Head.life != life_before:
			Clock.fraction = 0.0
			break
	return done


func silent() -> bool:
	return skipping or Replay.rewinding()


func _ready() -> void:
	load_arc()


func reset() -> void:
	queue.clear()
	load_arc()


## Прочитать и проверить данные арки: сетка, события, распорядки, начало арки, скрипт пассивного Ноя.
func load_arc() -> void:
	data_errors = read_arc()
	for e: String in data_errors:
		push_error("Данные арки: " + e)


## То же без вывода в консоль: ошибки данных — списком (тесты проверок данных).
func read_arc() -> Array[String]:
	ArcData.clear_cache()
	Rules.clear_cache()
	_string_cache = {}
	Grid.build()
	var errors: Array[String] = []
	legacy = Guard.check()
	if ArcData.dir() == str(ArcData.TEST_ARC["dir"]):
		errors.append_array(legacy)
	Knowledge.load_arc(errors)
	Timeline.load_arc(errors)
	Schedules.load_arc(errors)
	Perception.load_arc(errors)
	Errands.load_arc(errors)
	Actions.load_arc(errors)
	Senses.load_arc(errors)  # после Actions: свет может висеть на предмете окружения
	Combat.load_arc(errors)
	Development.load_arc(errors)
	Dialogues.load_arc(errors)
	Outcomes.load_arc(errors)
	Variants.check_data(errors)
	_check_start(errors)
	_check_npcs(errors)
	Prologue.load_arc(errors)
	Responses.load_arc(errors)
	Faces.load_arc(errors)
	Relations.load_arc(errors)
	Roles.load_arc(errors)
	Designs.load_arc(errors)
	Drama.load_arc(errors)  # после Timeline: куски истории — события
	WorldTraces.load_data(errors)
	return errors


func _check_start(errors: Array[String]) -> void:
	var start: Dictionary = ArcData.start()
	if Clock.try_parse_time(str(start.get("time", ""))) < 0:
		errors.append("start.json: не разобрать time")
	for key: String in ["noah_ate", "noah_woke"]:
		if start.has(key) and Clock.try_parse_time(str(start[key])) < 0:
			errors.append("start.json: не разобрать %s" % key)
	var noah: Array = start.get("noah", [0, 0])
	if not Grid.is_walkable(Vector2i(int(noah[0]), int(noah[1]))):
		errors.append("start.json: Ной стоит на занятой клетке")
	var npcs: Dictionary = start.get("npcs", {})
	for code: String in ArcData.npc_codes():
		if not npcs.has(code):
			errors.append("start.json: нет начальной клетки для «%s»" % code)
			continue
		var cell: Array = (npcs[code] as Dictionary).get("cell", [0, 0])
		if not Grid.is_walkable(Vector2i(int(cell[0]), int(cell[1]))):
			errors.append("start.json: %s стоит на занятой клетке" % code)
	for c: Variant in ArcData.passive_commands():
		var cmd: Dictionary = c
		if Clock.try_parse_time(str(cmd.get("at", ""))) < 0:
			errors.append("passive.json: не разобрать время «%s»" % cmd.get("at", ""))
		var text: String = str(cmd.get("cmd", ""))
		if not (text.begins_with("move:") or text.begins_with("sneak:") or text.begins_with("look:") or text.begins_with("action:")):
			errors.append("passive.json: пассивный Ной умеет только move, sneak, look и action, а не «%s»" % text)
	for code: Variant in start.get("npcs", {}):
		if not ArcData.npcs().has(str(code)):
			errors.append("start.json: нет человека «%s» в npcs.json" % code)
	var items: Dictionary = start.get("items", {})
	for it: Variant in items.get("pockets", []):
		if not ArcData.items().has(str(it)):
			errors.append("start.json: нет вещи «%s»" % it)


## Ошибка данных, которая видна только в игре (второй start_combat при идущем бое): в список ошибок
## данных (красным в углу) один раз и в консоль. Мир от неё не меняется.
func runtime_data_error(text: String) -> void:
	if data_errors.has(text):
		return
	data_errors.append(text)
	push_warning("Данные арки: " + text)
	data_errors_changed.emit()


## Поля людей (npcs.json) — только известные (ArcData.NPC_KEYS), как поля событий (Timeline.EVENT_KEYS).
func _check_npcs(errors: Array[String]) -> void:
	var npcs: Dictionary = ArcData.npcs()
	for code: String in ArcData.npc_codes():
		if not npcs[code] is Dictionary:
			errors.append("npcs.json: %s — человек должен быть объектом" % code)
			continue
		for key: Variant in (npcs[code] as Dictionary):
			var k: String = str(key)
			if k.begins_with("_") or ArcData.NPC_KEYS.has(k):
				continue
			if ArcData.NPC_RENAMED.has(k):
				errors.append("npcs.json: %s — поле «%s» теперь «%s»" % [code, k, ArcData.NPC_RENAMED[k]])
			else:
				errors.append("npcs.json: %s — неизвестное поле «%s» (опечатка?)" % [code, k])


## Условия и последствия из кода (диалоги, действия): разобрать один раз и проверять/применять.
func compile_conditions(list: Array, where: String) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_conditions(list, where, errors)
	for e: String in errors:
		push_error(e)
	return out


func compile_effects(list: Array, where: String) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(list, where, errors)
	for e: String in errors:
		push_error(e)
	return out


## Проверить условия: разобранный список или строка языка («fact:x»). Строки кэшируются.
func check(conds: Variant) -> bool:
	return Rules.check(_compiled(conds, true))


## Применить последствия: разобранный список или строка языка («learn:x»).
func apply(effects: Variant) -> void:
	Rules.apply(_compiled(effects, false))


var _string_cache: Dictionary = {}


func _compiled(v: Variant, is_condition: bool) -> Array[Dictionary]:
	if v is String:
		var key: String = ("c:" if is_condition else "e:") + str(v)
		if not _string_cache.has(key):
			_string_cache[key] = compile_conditions([v], "строка") if is_condition else compile_effects([v], "строка")
		return _string_cache[key]
	var out: Array[Dictionary] = []
	out.assign(v)
	return out


## Принять команду игрока. Она будет записана и применена в начале следующего шага.
func submit(cmd: String) -> void:
	queue.append(cmd)


## Ход Ноя по логике мира (автопоручение), а не по команде игрока: в запись не пишется.
func route_noah(target: Vector2i, s: int) -> void:
	Body.route(target, s)


## Применить команды без шага мира (журнал на паузе: Ctrl, «связать факты»). Время стоит.
func apply_queued() -> void:
	var s: int = WorldState.step
	var pending: Array[String] = queue.duplicate()
	queue.clear()
	for cmd: String in pending:
		if not accepts(cmd):
			continue
		Recorder.record(s, cmd)
		_apply(cmd, s)
	_after_step()


## Принимается ли команда игрока сейчас. Ной застыл после возврата (WorldState.noah_frozen_until) —
## не двигается и не действует: команды не применяются и в запись жизни не пишутся. Окна, где время
## стоит (ход в бою, разговор, поимка с откупом), и отладка — как всегда.
func accepts(cmd: String) -> bool:
	if not WorldState.noah_frozen() or cmd.begins_with("debug_"):
		return true
	return Combat.waits_for_noah() or Dialogues.is_open() or Catches.offer_open()


func clear_queue() -> void:
	queue.clear()


func step() -> void:
	if WorldState.arc_outcome != "":
		return  # арка закончена, мир стоит
	var s: int = WorldState.step
	Replay.feed(s)  # «Повторить путь»: записанные команды этого шага — как ввод игрока
	var replaying: bool = Replay.active
	var pending: Array[String] = queue.duplicate()
	queue.clear()
	for cmd: String in pending:
		if not accepts(cmd):
			continue  # Ной застыл после возврата: команда не принимается и не пишется
		Recorder.record(s, cmd)
		_apply(cmd, s)
		# Запись может содержать несколько команд на один шаг. После остановки
		# оставшиеся команды этой жизни нельзя ни выполнять, ни записывать.
		if replaying and (not Replay.active or DeathMark.pending()):
			break
	if replaying and not DeathMark.pending():
		Replay.finish_input(s)
	var changes: WorldChanges = WorldChanges.new() if Responses.enabled() else null
	# Пассивный Ной (снимки, срыв) в бою ничего не делает: ход пропускает, на хватку — «мимо».
	if (RunState.building or RunState.simulating) and Combat.waits_for_noah():
		var grab: bool = str(WorldState.combat.get("phase", "")) == "grab"
		Combat.command("cgrab" if grab else "cend", "miss" if grab else "", s)
	# Ход Ноя в бою (и ответ на хватку) и разговор: время стоит, команды применяются без шага мира.
	if Combat.waits_for_noah() or Dialogues.is_open() or Catches.offer_open():
		if changes != null:
			changes.finish()
		_after_step()
		return
	# Модули по фиксированному списку.
	Timeline.on_step(s)
	Errands.on_step(s)
	Schedules.on_step(s)
	_follow(s)
	_move_noah(s)
	Body.on_step(s)
	Actions.on_step(s)
	_poison(s)
	Perception.on_step(s)
	Catches.on_step(s)
	Combat.on_step(s)
	Dialogues.on_step(s)
	Faces.on_step()
	if s % Clock.STEPS_PER_MINUTE == 0:
		Relations.on_minute()  # Молва (#125)
		Responses.on_minute()  # отложенные ответы Отклика (#123)
		Relations.influence_minute(s)  # донесёт, избегает, предупредит
		Roles.on_minute(s)  # смута: выбыл носитель роли (#126)
		Designs.on_minute()  # замыслы именных: шаг к желанию (#127)
		if not (Prologue.enabled and s < Prologue.first_step):
			Drama.on_minute(s)  # Драматург: план цикла и куски истории (#128); в прологе выключен
		# Конец арки условием на мир (#135): исход считается по миру.
		var end: String = Outcomes.end_reached()
		if end != "" and not RunState.building:
			LoopManager.arc_end(end)
	if changes != null:
		changes.finish()
	WorldState.step = s + 1
	if WorldState.wait_until >= 0 and WorldState.step >= WorldState.wait_until:
		Errands.stop_auto("waited")
	if WorldState.step % Clock.STEPS_PER_MINUTE == 0:
		if Head.current_point != "":
			var fp: String = WorldState.fingerprint()
			Recorder.record_fingerprint(WorldState.step, fp)
			Replay.check(WorldState.step, fp)
		# Зацепки с условием по миру открываются, когда условие стало верным, а не когда
		# игрок открыл журнал (пассивный прогон голову не трогает). В шаге смерти — нет: мир этого
		# шага откатится, голова после отметки die() не меняется (аудит 11.12, К5).
		if not RunState.building and not RunState.simulating and not DeathMark.pending():
			Knowledge.update_leads()
	# Доучился живым — продолжаем с тем же миром, но записываем путь только отсюда.
	if Head.current_point == "" and Prologue.enabled and WorldState.step == Prologue.first_step \
			and not DeathMark.pending():
		# Точка ноль — пробуждение этой жизни (каркас, разделы 3 и 6; #226): мир игрока, а не снимок,
		# собранный без него. Каноническая первая точка остаётся путям, тестам и смерти в прологе.
		var zero: String = Snapshots.WAKE_PREFIX + str(WorldState.step)
		Head.zero_head = Head.snapshot_for_wake()  # память точки ноль — для срыва до неё (#118)
		Head.wakes.append({"id": zero, "step": WorldState.step, "world": Head.as_saved(WorldState.snapshot()),
				"head": Head.zero_head.duplicate(true)})
		Head.current_point = zero
		Head.zero_point = zero
		Head.dirty = true
		Recorder.start_life(true)  # продолжение пролога: жизнь шла без возврата
	_after_step()


## Отравленная рана: срок вышел, а её не вылечили — смерть от яда.
func _poison(s: int) -> void:
	if WorldState.noah_poison > 0 and s >= WorldState.noah_poison:
		var cause: String = WorldState.poison_cause
		var by: String = WorldState.poison_by
		WorldState.cure_poison()
		DeathMark.mark(cause, DeathMark.NO_CELL, by)


func _after_step() -> void:
	Rescues.after_step()
	if not silent():
		Meetings.after_step()
	LoopManager.record_wake()
	if DeathMark.pending():
		LoopManager.resolve_death()
	elif LoopManager.booted and not silent():
		var periodic: bool = WorldState.step % AUTOSAVE_EVERY_STEPS == 0 and WorldState.step != LoopManager.last_autosave_step
		if LoopManager.autosave_due(periodic) and LoopManager.save():
			LoopManager.last_autosave_step = WorldState.step
	# Пассивный прогон, расчёт срыва и перемотка повтора к бою интерфейсу не показываются.
	if not RunState.building and not RunState.simulating and not silent():
		ticked.emit()


## Сколько шагов мира Ной сейчас тратит на клетку.
func noah_steps_per_cell() -> int:
	return Grid.noah_steps_per_cell()


# --- команды --------------------------------------------------------------
# move:x,y        идти;  move:x,y,run — бежать
# sneak:on|off    красться
# look:<0–7>      взгляд (направление из WorldState.DIRS; следует за курсором)
# action:<код>    действие на месте (actions.json или встроенное b:…)
# wait            подождать до следующей части дня (прерывается, как автопоручение)
# say:<static_id> выбор в разговоре; бой — команды Combat (c…)
# debug_die:<код> умереть (отладка; код — из deaths.json)

func _apply(cmd: String, s: int) -> void:
	# Запись может подать сразу несколько команд, которые игрок вводил по одной на паузе.
	var changes: WorldChanges = WorldChanges.new() if Responses.enabled() else null
	_apply_command(cmd, s)
	if changes != null:
		changes.finish()


func _apply_command(cmd: String, s: int) -> void:
	var parts: PackedStringArray = cmd.split(":", true, 1)
	var verb: String = parts[0]
	var arg: String = parts[1] if parts.size() > 1 else ""
	# Любая команда игрока, кроме взгляда за курсором, останавливает автопоручение и ожидание.
	if (WorldState.auto_errand or WorldState.wait_until >= 0) and verb != "look" \
			and verb != "wait" and cmd != "action:b:auto":
		Errands.stop_auto("command")
	# Поймали, и тот берёт вино: пока Ной не ответил (bribe:give|promise|refuse), время стоит
	# и другие команды не действуют.
	if Catches.offer_open():
		if verb == "bribe":
			Catches.answer(arg, s)
			LoopManager.save_requested = true  # ответ на откуп — сразу в сохранение (аудит 11.12, Д4)
		return
	if verb == "wait":
		Errands.start_wait(s)
		return
	# Спящий Ной (раздел 12): с подстилки встаёт по первой команде; свалившийся, где стоял, не слышит.
	# Мышь (look) спящего не будит и взгляд не двигает; Ctrl (sneak) просто переключается.
	if Body.asleep() and verb == "look":
		return
	if Body.asleep() and ["move", "action", "talk"].has(verb):
		if WorldState.noah_sleep == "collapse":
			return
		Body.wake()
	if Combat.handles(verb):
		Combat.command(verb, arg, s)
		if verb == "cend":
			LoopManager.save_requested = true  # конец хода Ноя — сразу в сохранение (аудит 11.12, Д4)
		return
	if Dialogues.handles(verb):
		Dialogues.command(verb, arg)
		return
	match verb:
		"move":
			if WorldState.combat.is_empty():
				SessionLog.interrupt(s)
				Actions.interrupt()
				WorldState.hidden = false
				WorldState.follow = ""
				_cmd_move(arg, s, true)
		"sneak":
			var on: bool = arg == "on"
			if on != WorldState.sneak:
				WorldState.sneak = on
				SessionLog.sneak(on)
		"look":
			# В бою взгляд — поворот головы в свой ход, не дальше чем позволяет шея (Combat.look).
			if not arg.is_valid_int():
				pass
			elif WorldState.combat.is_empty():
				WorldState.noah_dir = posmod(arg.to_int(), 8)
			else:
				Combat.look(posmod(arg.to_int(), 8))
		"action":
			if not Actions.start(arg, s):
				SessionLog.blocked(arg.get_slice(Actions.DOSE_SEP, 0), "unavailable")
				if Replay.active:
					Replay.unavailable()  # «Повторить путь»: записанное действие сейчас не сделать
		"debug_die":
			DeathMark.mark(arg)
		_:
			push_warning("World: неизвестная команда «%s»" % cmd)


## Слежка: держаться в FOLLOW_DISTANCE клеток от человека, путь пересчитывается раз в минуту.
## Обрывается (аудит 11.12, О5), если цель выбыла (убита, ушла, похищена) или Ной её потерял из виду —
## на пересчёте пути (раз в минуту) её не видно: дальше, чем видно при этом свете, или за стеной.
## Взгляд за курсором свободен, поэтому конус не в счёт — только дальность и луч.
func _follow(s: int) -> void:
	if WorldState.follow == "" or not WorldState.combat.is_empty():
		return
	if s % Clock.STEPS_PER_MINUTE != 0 and not WorldState.path.is_empty():
		return
	var who: String = WorldState.follow
	var target: Vector2i = WorldState.person_cell(who)
	var why: String = ""
	if str(WorldState.npcs[who]["out"]) != "":
		why = "gone"
	elif s % Clock.STEPS_PER_MINUTE == 0 and not follow_in_sight(who):
		why = "lost"
	if why != "":
		WorldState.follow = ""
		if not RunState.building and not RunState.simulating:
			Head.noah_thought.emit("follow_lost", Thoughts.follow_lost_text(why, ArcData.npc_name(who)))
		return
	if Rules.dist(WorldState.noah_cell(), target) <= Actions.FOLLOW_DISTANCE:
		return
	var run: String = ",run" if WorldState.gait == "run" else ""
	_cmd_move("%d,%d%s" % [target.x, target.y, run], s)
	# Остановиться за FOLLOW_DISTANCE клеток до цели: срезать хвост пути, который ближе.
	while WorldState.path.size() > 1 and Rules.dist(WorldState.path[WorldState.path.size() - 1], target) < Actions.FOLLOW_DISTANCE:
		WorldState.path.remove_at(WorldState.path.size() - 1)
	# Пошёл за ним — вышел из укрытия, как по команде move (аудит 11.12, М1: «невидимая ходьба»).
	if not WorldState.path.is_empty():
		WorldState.hidden = false


## Видна ли Ною цель слежки: не дальше, чем он видит при свете её клетки, и луч не загорожен.
func follow_in_sight(who: String) -> bool:
	var from: Vector2i = WorldState.noah_cell()
	var to: Vector2i = WorldState.person_cell(who)
	if Body.asleep():
		return false
	return Rules.dist(from, to) <= Perception.noah_view_range(to) and Perception.line_clear(from, to)


func _cmd_move(arg: String, s: int, from_command: bool = false) -> void:
	Body.move_command(arg, s, from_command)


func _move_noah(s: int) -> void:
	if WorldState.path.is_empty() or s < WorldState.next_cell_step:
		return
	var next: Vector2i = WorldState.path[0]
	WorldState.path.remove_at(0)
	var from: Vector2i = WorldState.noah_cell()
	if next != from:
		WorldState.noah_heading = Rules.dir_towards(from, next)
	WorldState.noah_x = next.x
	WorldState.noah_y = next.y
	if next != from:
		SessionLog.border(from)
	if not WorldState.path.is_empty():
		WorldState.move_started_step = s
		WorldState.next_cell_step = s + noah_steps_per_cell()
