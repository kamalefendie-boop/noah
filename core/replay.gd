class_name Replay
## «Повторить путь» (раздел 5, «Пропуск знакомого»). Head хранит записи всех жизней с каждой точки
## возврата (Head.recordings). Сразу после возврата — пока Ной ничего не сделал, только смотрел, и не
## дольше игровой минуты — любую жизнь с этой точки можно проиграть на ускорении: мир возвращается
## к снимку точки, и записанные
## команды подаются в шаг мира как ввод игрока (и пишутся в запись новой жизни). Повтор кончается:
## перед последним решением той жизни (последней командой, кроме взгляда), когда контрольный отпечаток
## разошёлся с записанным, когда действие сейчас недоступно или когда игрок что-то нажал.
## Мир о повторе не знает: это тот же ввод, только поданный за игрока.

static var active: bool = false
## Почему повтор кончился: end, diverged, unavailable, player (для строки на экране).
static var stopped_reason: String = ""
static var _cmds: Array = []
static var _fps: Dictionary = {}
static var _i: int = 0
static var _stop_at: int = 0
## «Повтор боя по ходам» (раздел 15): шаг, на котором в записи начался бой, — до него мир
## перематывается без отрисовки (camp.gd), дальше бой идёт на x5 ход за ходом; -1 — обычный повтор.
static var fight_at: int = -1
## Хранить записи всех жизней с точки (выбор старой жизни, Hud.LIFE_PICKER). В демо выбор скрыт
## (ревью избыточности B10), поэтому у точки хранится одна запись — последняя, которую есть что
## повторить (аудит Fable 11 декабря 2026, П2: иначе сохранение растёт без предела).
static var keep_all_lives: bool = false


## Можно начать: Ной в этой жизни ещё ничего не сделал (только смотрел), не в бою и не в разговоре,
## и со времени возврата прошло не больше игровой минуты, как бы оно ни прошло — простой тоже
## считается (решение автора, аудит 11 декабря 2026, М2: иначе R — бесплатный откат).
static func can_start() -> bool:
	if active or Head.current_point == "" or WorldState.arc_outcome != "" or not WorldState.combat.is_empty() \
			or Dialogues.is_open() or Catches.offer_open() or LoopManager.has_pending_death():
		return false
	if WorldState.step > _point_step() + Clock.STEPS_PER_MINUTE:
		return false
	for c: Variant in Recorder.commands:
		if not str((c as Array)[2]).begins_with("look:"):
			return false
	return true


## Шаг точки возврата, с которой началась эта жизнь (-1 — такой точки нет).
static func _point_step() -> int:
	for p: Dictionary in ArcData.return_points():
		if p["id"] == Head.current_point:
			return int(p["step"])
	return -1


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
static func start(rec: int, to_fight: bool = false) -> bool:
	var recs: Array = Head.records_for(Head.current_point)
	if not can_start() or rec < 0 or rec >= recs.size():
		return false
	var r: Dictionary = recs[rec]
	_stop_at = _last_decision(r)
	if _stop_at <= 0:
		return false
	fight_at = fight_step(r) if to_fight else -1
	if to_fight and fight_at < 0:
		return false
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


## Шаг мира: подать записанные команды этого шага. Последнее решение не подаётся: на его шаге
## повтор кончается, и решает игрок.
static func feed(s: int) -> void:
	if not active:
		return
	while _i < _stop_at and int((_cmds[_i] as Array)[0]) <= s:
		var e: Array = _cmds[_i]
		if int(e[0]) < s:
			stop("diverged")  # шаг прошёл, а команда не подана: мир шёл иначе
			return
		World.submit(str(e[2]))
		_i += 1
	if _i >= _stop_at and s >= int((_cmds[_stop_at] as Array)[0]):
		stop("end")


## Записанное действие сейчас недоступно (World._apply) — повтор кончился.
static func unavailable() -> void:
	stop("unavailable")


## Контрольный отпечаток раз в игровую минуту: разошёлся с записанным — повтор кончился.
static func check(step: int, fp: String) -> void:
	if active and _fps.has(step) and str(_fps[step]) != fp:
		stop("diverged")


static func stop(reason: String) -> void:
	if not active:
		return
	active = false
	fight_at = -1
	stopped_reason = reason


## Идёт перемотка к бою: повтор с fight_at, а бой ещё не начался.
static func rewinding() -> bool:
	return active and fight_at >= 0 and WorldState.combat.is_empty()


static func reset() -> void:
	active = false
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
