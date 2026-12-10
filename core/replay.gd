class_name Replay
## «Повторить путь» (раздел 5, «Пропуск знакомого»). Head хранит записи всех жизней с каждой точки
## возврата (Head.recordings). Сразу после возврата — пока Ной ничего не сделал, только смотрел, —
## любую жизнь с этой точки можно проиграть на ускорении: мир возвращается к снимку точки, и записанные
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


## Можно начать: Ной в этой жизни ещё ничего не сделал (только смотрел), не в бою и не в разговоре.
static func can_start() -> bool:
	if active or Head.current_point == "" or WorldState.arc_outcome != "" or not WorldState.combat.is_empty() \
			or Dialogues.is_open() or Catches.offer_open() or LoopManager.has_pending_death():
		return false
	for c: Variant in Recorder.commands:
		if not str((c as Array)[2]).begins_with("look:"):
			return false
	return true


## Жизни с текущей точки, которые есть что повторить: номера записей в Head.recordings[точка],
## последние сначала.
static func lives_here() -> Array[int]:
	var out: Array[int] = []
	var recs: Array = Head.records_for(Head.current_point)
	for i: int in range(recs.size() - 1, -1, -1):
		if _last_decision(recs[i]) > 0:
			out.append(i)
	return out


## Начать повтор записи номер rec с текущей точки. Мир — снова снимок точки.
static func start(rec: int) -> bool:
	var recs: Array = Head.records_for(Head.current_point)
	if not can_start() or rec < 0 or rec >= recs.size():
		return false
	var r: Dictionary = recs[rec]
	_stop_at = _last_decision(r)
	if _stop_at <= 0:
		return false
	_cmds = r["commands"]
	_fps = {}
	for f: Variant in r["fingerprints"]:
		_fps[int((f as Array)[0])] = str((f as Array)[1])
	_i = 0
	stopped_reason = ""
	LoopManager.restart_life("replay")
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
	stopped_reason = reason


static func reset() -> void:
	active = false
	stopped_reason = ""
	_cmds = []
	_fps = {}
	_i = 0
	_stop_at = 0


## Номер последнего решения в записи: последняя команда, кроме взгляда и отладочной смерти
## (до неё повтор и идёт).
static func _last_decision(r: Dictionary) -> int:
	var cmds: Array = r.get("commands", [])
	for i: int in range(cmds.size() - 1, -1, -1):
		var cmd: String = str((cmds[i] as Array)[2])
		if not cmd.begins_with("look:") and not cmd.begins_with("debug_die:"):
			return i
	return 0
