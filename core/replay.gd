class_name Replay
## «Повторить путь» (раздел 5, «Пропуск знакомого»). Head хранит записи всех жизней с каждой точки
## возврата (Head.recordings). Сразу после возврата — пока Ной ничего не сделал, только смотрел, и
## не истекло окно повтора — любую жизнь с этой точки можно проиграть на ускорении: мир возвращается
## к снимку точки, и записанные
## команды подаются в шаг мира как ввод игрока (и пишутся в запись новой жизни). Повтор кончается:
## перед последним решением той жизни (последней командой, кроме взгляда), когда контрольный отпечаток
## разошёлся с записанным, когда действие сейчас недоступно или когда игрок что-то нажал.
## Мир о повторе не знает: это тот же ввод, только поданный за игрока.

static var active: bool:
	get:
		return RunState.replaying
	set(value):
		RunState.replaying = value
## Почему повтор кончился: night, morning, fight, end, diverged, unavailable, player.
static var stopped_reason: String = ""
## Обычный R останавливается у выбранной границы. Shift+R после перемотки продолжает бой.
enum Target { NIGHT, MORNING, FIGHT, LAST }
static var _skip_path: bool = false
static var _stepping: bool = false
static var _target: Target = Target.LAST
static var _boundary: int = -1
static var _cmds: Array = []
static var _fps: Dictionary = {}
static var _i: int = 0
static var _stop_at: int = 0
## «Повтор боя по ходам» (раздел 15): шаг, на котором в записи начался бой, — до него мир
## перематывается без отрисовки (main.gd), дальше бой идёт на x5 ход за ходом; -1 — обычный повтор.
static var fight_at: int = -1
## Хранить записи всех жизней с точки (выбор старой жизни, NoahPage.LIFE_PICKER). В демо выбор скрыт
## (ревью избыточности B10), поэтому у точки хранится одна запись — последняя, которую есть что
## повторить (аудит Fable 11 декабря 2026, П2: иначе сохранение растёт без предела).
static var keep_all_lives: bool = false


## Можно начать: Ной в этой жизни ещё ничего не сделал (только смотрел), не в бою и не в разговоре,
## и ещё в пределах окна из return_points.json. Простой тоже считается.
static func can_start() -> bool:
	return start_blocker() == ""


## Условия текущей жизни. Подходящую прошлую запись ищем отдельно, как и для меню.
static func start_blocker() -> String:
	if active or Head.current_point == "" or WorldState.arc_outcome != "" or not WorldState.combat.is_empty() \
			or Dialogues.is_open() or Catches.offer_open() or DeathMark.pending():
		return "unavailable"
	if WorldState.step > Snapshots.point_step(Head.current_point) + ArcData.replay_window_minutes() * Clock.STEPS_PER_MINUTE:
		return "expired"
	if Recorder.has_non_look:
		return "acted"
	return ""


## Жизни с текущей точки, которые есть что повторить: номера записей в Head.recordings[точка],
## последние сначала.
static func lives_here() -> Array[int]:
	var out: Array[int] = []
	var recs: Array = Head.records_for(Head.current_point)
	for i: int in range(recs.size() - 1, -1, -1):
		if _last_decision(recs[i]) > 0:
			out.append(i)
	return out


## Шаг, на котором в записи начался последний бой с Ноем (первая команда хода Ноя после мирных),
## или -1, если боя в той жизни не было.
static func fight_step(r: Dictionary) -> int:
	var cmds: Array = r.get("commands", [])
	var at: int = -1
	var in_fight: bool = false
	for e: Variant in cmds:
		var cmd: String = str((e as Array)[2])
		var fight: bool = Combat.handles(cmd.get_slice(":", 0))
		if fight and not in_fight:
			at = int((e as Array)[0])
		if not cmd.begins_with("look:"):
			in_fight = fight
	return at


## Жизнь с этой точки, где был бой: можно сразу к нему.
static func has_fight(rec: int) -> bool:
	var recs: Array = Head.records_for(Head.current_point)
	return rec >= 0 and rec < recs.size() and fight_step(recs[rec]) >= 0


## Начать повтор записи номер rec с текущей точки. Мир — снова снимок точки. to_fight — сразу к бою:
## до его начала мир перематывается без отрисовки, бой — на x5, любой клик или клавиша — дальше сам.
static func start(rec: int, to_fight: bool = false, target: Target = Target.LAST) -> bool:
	var recs: Array = Head.records_for(Head.current_point)
	if not can_start() or rec < 0 or rec >= recs.size():
		return false
	var r: Dictionary = recs[rec]
	_stop_at = _last_decision(r)
	if _stop_at <= 0:
		return false
	var fight: int = fight_step(r) if to_fight or target == Target.FIGHT else -1
	if (to_fight or target == Target.FIGHT) and fight < 0:
		return false
	fight_at = fight if to_fight else -1
	_skip_path = not to_fight
	_target = target
	_boundary = fight
	if _skip_path and target in [Target.NIGHT, Target.MORNING]:
		var part: String = "night" if target == Target.NIGHT else "morning"
		_boundary = Clock.next_day_part_step(Snapshots.point_step(Head.current_point))
		while Clock.day_part(_boundary) != part:
			_boundary = Clock.next_day_part_step(_boundary)
	_cmds = r["commands"]
	_fps = {}
	for f: Variant in r["fingerprints"]:
		_fps[int((f as Array)[0])] = str((f as Array)[1])
	_i = 0
	stopped_reason = ""
	# Жизнь после смерти началась с застывания — повтор начинается так же, иначе мир разойдётся.
	LoopManager.restart_life("replay", int(r.get("frozen_until", 0)))
	active = true
	return true


## Один шаг обычной перемотки. Граница — состояние ДО ввода следующего шага.
## Нельзя бесконечно ждать команду на остановившихся часах разговора или боя.
static func skip_step() -> void:
	if not skipping_path():
		return
	if WorldState.arc_outcome != "":
		stop("end")
		return
	if _target == Target.FIGHT and WorldState.step >= _boundary:
		if not WorldState.combat.is_empty():
			stop("fight")
			return
		# Мирная команда могла открыть бой на том же шаге, что и первый приказ.
		if _i >= _stop_at or _fight_order(_cmds[_i]):
			stop("diverged")
			return
	var previous_step: int = WorldState.step
	var previous_command: int = _i
	_stepping = true
	World.step()
	_stepping = false
	if not active:
		return
	if _target == Target.FIGHT and WorldState.step >= _boundary and not WorldState.combat.is_empty():
		stop("fight")
	elif _target == Target.FIGHT and previous_step >= _boundary:
		stop("diverged")
	elif _at_last_decision(previous_step):
		stop("end")
	elif _target in [Target.NIGHT, Target.MORNING] and WorldState.step >= _boundary:
		stop("night" if _target == Target.NIGHT else "morning")
	elif previous_step == WorldState.step and previous_command == _i:
		stop("diverged")


static func _fight_order(entry: Array) -> bool:
	return Combat.handles(str(entry[2]).get_slice(":", 0))


static func _at_last_decision(s: int) -> bool:
	return _i >= _stop_at and s >= int((_cmds[_stop_at] as Array)[0])


## Шаг мира: подать записанные команды этого шага. Последнее решение не подаётся: на его шаге
## повтор кончается, и решает игрок.
static func feed(s: int) -> void:
	if not active:
		return
	# До боя часы стоят на вопросе, а ответ из будущего шага уже не наступит.
	# Возвращаем управление игроку через обычное завершение перемотки в лагере.
	if not _skip_path and rewinding() and (Dialogues.is_open() or Catches.offer_open()) \
			and int(_cmds[_i][0]) > s:
		stop("diverged")
		return
	while _i < _stop_at and int((_cmds[_i] as Array)[0]) <= s:
		var e: Array = _cmds[_i]
		if int(e[0]) < s:
			stop("diverged")  # шаг прошёл, а команда не подана: мир шёл иначе
			return
		if _stepping and _target == Target.FIGHT and s == _boundary and _fight_order(e):
			break
		World.submit(str(e[2]))
		_i += 1


## В обоих режимах отказ команды важнее достижения последнего решения.
## При прямом шаге мира проверяем конец записи после применения команд.
## При перемотке skip_step дополнительно ждёт проверки отпечатка и границы.
static func finish_input(s: int) -> void:
	if not _stepping and active and _at_last_decision(s):
		stop("end")


## Записанное действие сейчас недоступно (World._apply) — повтор кончился.
static func unavailable() -> void:
	stop("unavailable")


## Контрольный отпечаток раз в игровую минуту: разошёлся с записанным — повтор кончился.
## Последнее решение повтор не подаёт, а в отпечатке после его шага оно уже есть: с ним не сверяем.
static func check(step: int, fp: String) -> void:
	if active and not _at_last_decision(step - 1) and _fps.has(step) and str(_fps[step]) != fp:
		stop("diverged")


static func stop(reason: String) -> void:
	if not active:
		return
	active = false
	fight_at = -1
	stopped_reason = reason


static func skipping_path() -> bool:
	return active and _skip_path


## Обычный повтор целиком без отрисовки, Shift+R — только до боя.
static func rewinding() -> bool:
	return _stepping or skipping_path() or (active and fight_at >= 0 and WorldState.combat.is_empty())


static func reset() -> void:
	active = false
	_skip_path = false
	_stepping = false
	_boundary = -1
	_target = Target.LAST
	stopped_reason = ""
	_cmds = []
	_fps = {}
	_i = 0
	_stop_at = 0
	fight_at = -1


## Номер последнего решения в записи: последняя команда, кроме взгляда и отладочной смерти
## (до неё повтор и идёт).
## Есть что повторить: в записи было решение, кроме взгляда.
static func replayable(r: Dictionary) -> bool:
	return _last_decision(r) > 0


static func _last_decision(r: Dictionary) -> int:
	var cmds: Array = r.get("commands", [])
	for i: int in range(cmds.size() - 1, -1, -1):
		var cmd: String = str((cmds[i] as Array)[2])
		if not cmd.begins_with("look:") and not cmd.begins_with("debug_die:"):
			return i
	return 0


## Оставить у точки одну запись — последнюю, которую есть что повторить (без keep_all_lives).
## Вернёт номер записи только что умершей жизни (0) или -1 — её не повторить.
static func prune(point: String) -> int:
	var recs: Array = Head.recordings.get(point, [])
	if recs.is_empty():
		return -1
	if keep_all_lives:
		return recs.size() - 1
	var keep: int = -1
	for i: int in range(recs.size() - 1, -1, -1):
		if replayable(recs[i]):
			keep = i
			break
	for d: Dictionary in Head.deaths:
		if str(d.get("from", "")) == point and str(d.get("arc", Head.arc)) == Head.arc and int(d.get("rec", -1)) >= 0:
			d["rec"] = 0 if int(d["rec"]) == keep else -1
	Head.recordings[point] = [recs[keep]] if keep >= 0 else []
	return 0 if keep == recs.size() - 1 else -1
